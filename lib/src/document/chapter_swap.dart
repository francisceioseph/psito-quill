// Trocar o arquivo de um capítulo sem a pessoa ter pedido: o texto do telefone
// (D-133) e as sugestões da IA (D-157). A Unidade de Trabalho dos dois: a pausa
// da digitação, a aba salva antes, o instantâneo do começo da sessão e a troca
// atômica, com a aba junto e sem piscar.
import 'dart:io';

import 'package:psito_quill_book/paragraphs.dart';

import '../book/snapshots.dart';
import '../files/lo_lock.dart';
import 'workspace.dart';

/// Agora não dá: quem pediu tenta de novo.
class NotNow implements Exception {
  const NotNow();
}

class ChapterSwap {
  ChapterSwap(
    this.workspace,
    this.before, {
    required this.mark,
    this.quiet = pause,
  });
  final Workspace workspace;

  /// O nome do instantâneo do que havia antes, na língua da pessoa.
  final String Function() before;

  /// Quem trabalha, no nome do arquivo ao lado.
  final String mark;

  /// A pausa da digitação que se espera antes de mexer.
  final Duration quiet;
  static const pause = Duration(seconds: 3);

  /// Como cada capítulo ficou depois da última troca, e quando a sessão de
  /// escrita dele começou.
  final _left = <String, ({int size, DateTime at, DateTime since})>{};
  static const _session = Duration(minutes: 30);

  /// As trocas vêm aos poucos (D-137). O instantâneo "antes" é do começo da
  /// sessão: sai outro se alguém mexeu no capítulo no meio, ou depois de meia
  /// hora.
  void _snapshotBefore(String dir, String id, String path) {
    final s = File(path).statSync(), left = _left[path];
    if (left != null &&
        left.size == s.size &&
        left.at == s.modified &&
        DateTime.now().difference(left.since) < _session) {
      return;
    }
    _left.remove(path);
    snapshot(dir, id, path, before());
  }

  /// O arquivo como está já tem o instantâneo dele.
  void remember(String path) {
    final s = File(path).statSync();
    _left[path] = (
      size: s.size,
      at: s.modified,
      since: _left[path]?.since ?? DateTime.now(),
    );
  }

  /// A próxima troca guarda um instantâneo novo.
  void forget(String path) => _left.remove(path);

  /// O texto não muda debaixo de quem escreve.
  Future<void> rest() async {
    final doc = workspace.doc;
    for (var i = 0; doc.busy != null || doc.quietFor < quiet; i++) {
      if (i >= 300) throw const NotNow();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  }

  /// O arquivo em [path] está pronto para mudar: ninguém de fora o tem aberto,
  /// e o texto que só está na aba entra nele antes.
  Future<void> ready(String path) async {
    final doc = workspace.doc, tab = workspace.tabOf(path);
    // Aberto em outro programa: não é nosso para mudar.
    if (tab == null && workspace.locks.inspect(path) is LockedBy) {
      throw const NotNow();
    }
    if (tab == null || !doc.tabModified(tab)) return;
    final screen = doc.currentTab;
    if (tab != screen) doc.activateTab(tab);
    if (doc.readOnly) throw const NotNow();
    // Outro programa mudou o arquivo (D-152): só a pessoa decide qual texto
    // fica, e quem pediu tenta de novo depois.
    if (doc.changedOutside(doc.currentTab!)) {
      if (screen != null && doc.tabs.contains(screen)) doc.activateTab(screen);
      throw const NotNow();
    }
    // Numa aba de fundo, o que se digita não espera: entraria nela, e não na
    // da tela (D-145).
    if (!await (tab == screen
        ? doc.quietly(workspace.save)
        : workspace.save())) {
      throw const NotNow();
    }
    if (screen != null && doc.tabs.contains(screen)) doc.activateTab(screen);
    await rest();
  }

  /// Troca o documento [id] em [path] pelo arquivo conferido [tmp], com a aba
  /// dele junto.
  Future<void> swap(String dir, String id, String path, String tmp) {
    final doc = workspace.doc;
    // Ninguém pediu isto aqui: a tela não pisca (D-145).
    Future<void> work() => doc.whileWorking(() async {
      // O documento pode ter aberto enquanto o motor trabalhava.
      final tab = workspace.tabOf(path);
      if (tab != null && doc.tabModified(tab)) throw const NotNow();
      Future<bool> swap() async {
        _snapshotBefore(dir, id, path);
        File(tmp).renameSync(path);
        remember(path);
        return true;
      }

      final ok = tab == null
          ? await swap()
          : await doc.reloadTab(tab, path, between: swap, hold: true);
      if (!ok) throw const NotNow();
    });
    return doc.quietly(work);
  }

  static int _serial = 0;

  /// Um arquivo de trabalho ao lado de [path], na mesma partição.
  String beside(String path) {
    final slash = path.lastIndexOf('/');
    return '${path.substring(0, slash)}/'
        '.$mark-${_serial++}-${path.substring(slash + 1)}';
  }

  void snapshot(String dir, String id, String path, String name) {
    final to = newSnapshotPath(dir, id, DateTime.now());
    File(path).copySync(to);
    record(dir, id, to, name);
  }

  void record(String dir, String id, String path, String name) {
    recordSnapshot(
      dir,
      id,
      path,
      at: DateTime.now(),
      name: name,
      words: _wordsOf(path),
    );
    if (workspace.book.isOpen && workspace.book.dir == dir) {
      workspace.snapshotsChanged();
    }
  }

  static int _wordsOf(String path) {
    final d = readParagraphs(path);
    return d == null
        ? 0
        : d.paras.fold(
            0,
            (n, p) => n + RegExp(r'\S+').allMatches(p.text).length,
          );
  }

  static void delete(String path) {
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } on FileSystemException {
      // Já foi.
    }
  }
}
