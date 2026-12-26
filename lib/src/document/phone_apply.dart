// O que o telefone mudou entra no livro (D-132, D-133). Só o computador
// junta, e a regra é a do `merge.dart`; aqui fica o que toca no disco, no
// motor e nas abas.
//
// Unidade de Trabalho por capítulo, como no `BookReplacer`: o instantâneo
// "antes", as trocas feitas pelo motor num arquivo ao lado, a conferência
// dele, e só então a troca atômica. O que não couber vira um instantâneo com
// a versão do telefone: nenhum texto escrito some em silêncio.
//
// O livro pode estar fechado no Quill: aí as mudanças vão direto à pasta.
import 'dart:io';
import 'dart:isolate';

import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_sync/packet.dart';

import '../book/book.dart';
import '../book/book_io.dart';
import '../book/docx_import.dart' show KitConverter;
import '../book/snapshots.dart';
import '../diagnostics/diagnostic_log.dart';
import '../files/lo_lock.dart';
import '../kit/lok/quill_macros.dart';
import 'paragraph_ops.dart';
import 'workspace.dart';

/// Os textos que ficam no livro, na língua da pessoa.
typedef PhoneApplyNames = ({
  /// O instantâneo do que havia antes.
  String before,

  /// O instantâneo com a versão do telefone.
  String fromPhone,

  /// O título do rascunho com o texto de um capítulo apagado aqui.
  String Function(String title) rescued,
});

/// Agora não dá: o telefone guarda o pacote e tenta de novo.
class _NotNow implements Exception {
  const _NotNow();
}

class PhoneApply {
  PhoneApply(this.workspace, this.names, {this.quiet = _quiet});
  final Workspace workspace;
  final PhoneApplyNames Function() names;

  /// A pausa da digitação que se espera antes de mexer.
  final Duration quiet;
  static const _quiet = Duration(seconds: 3);

  /// Como cada capítulo ficou depois da última troca, e quando a sessão de
  /// escrita dele começou.
  final _left = <String, ({int size, DateTime at, DateTime since})>{};
  static const _session = Duration(minutes: 30);

  /// O telefone manda a cada pausa (D-137). O instantâneo "antes" é do começo
  /// da sessão: sai outro se alguém mexeu no capítulo no meio, ou depois de
  /// meia hora.
  void _snapshotBefore(String dir, String id, String path) {
    final s = File(path).statSync(), left = _left[path];
    if (left != null &&
        left.size == s.size &&
        left.at == s.modified &&
        DateTime.now().difference(left.since) < _session) {
      return;
    }
    _left.remove(path);
    _snapshot(dir, id, path, names().before);
  }

  void _remember(String path) {
    final s = File(path).statSync();
    _left[path] = (
      size: s.size,
      at: s.modified,
      since: _left[path]?.since ?? DateTime.now(),
    );
  }

  KitConverter get _convert => KitConverter(workspace.doc.kit);

  /// Aplica [packet] ao livro da pasta [dir]. null: agora não dá. Repetir um
  /// pacote já aplicado não muda nada.
  Future<PacketAnswer?> apply(String dir, ChangePacket packet) async {
    try {
      final out = <Conflict>[];
      if (packet.drafts.isNotEmpty || packet.texts.isNotEmpty) {
        await _pause();
      }
      for (final d in packet.drafts) {
        await _draft(dir, d);
      }
      for (final t in packet.texts) {
        await _text(dir, t, out);
      }
      if (packet.plans.isNotEmpty) _plans(dir, packet.plans, out);
      if (_isOpen(dir) && packet.texts.isNotEmpty) {
        await workspace.book.refreshWords();
      }
      return out;
    } on _NotNow {
      return null;
    } on FileSystemException catch (e, st) {
      diagnostics?.error(e, st);
      return null;
    } on FormatException catch (e, st) {
      // O livro.json não se lê.
      diagnostics?.error(e, st);
      return null;
    }
  }

  /// O texto não muda debaixo de quem escreve.
  Future<void> _pause() async {
    final doc = workspace.doc;
    for (var i = 0; doc.busy != null || doc.quietFor < quiet; i++) {
      if (i >= 300) throw const _NotNow();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  }

  // ------------------------------------------------------------ o livro --

  bool _isOpen(String dir) =>
      workspace.book.isOpen && workspace.book.dir == dir;

  /// O livro de agora: o aberto, ou o do disco.
  Book _book(String dir) => _isOpen(dir) ? workspace.book.book! : readBook(dir);

  /// Muda o `livro.json` sem esperar nada no meio: ninguém o abre, fecha ou
  /// grava entre ler e gravar. [change] diz se mudou.
  void _mutate(String dir, bool Function(Book book) change) {
    final book = _book(dir);
    if (!change(book)) return;
    if (_isOpen(dir)) {
      if (!workspace.book.commit()) throw const _NotNow();
    } else {
      writeBook(dir, book);
    }
  }

  void _plans(String dir, List<PlanChange> plans, List<Conflict> out) {
    final lost = <Conflict>[];
    _mutate(dir, (book) {
      var changed = false;
      for (final p in plans) {
        final node = book.findAny(p.id);
        if (node == null || node.isPart) {
          // Apagado aqui: o que era texto novo volta no aviso.
          final (:lost, plan: _) = mergePlan(
            p.base,
            p.now,
            const NodePlan(synopsis: '\u0000'),
          );
          out.addAll([
            for (final (_, text) in lost)
              Conflict(ConflictKind.deleted, '', text),
            for (final b in p.now.beats)
              if (!p.base.beats.any((x) => x.id == b.id))
                Conflict(ConflictKind.deleted, '', b.text),
          ]);
          continue;
        }
        final mine = NodePlan.of(node);
        final r = mergePlan(p.base, p.now, mine);
        lost.addAll([
          for (final (kind, text) in r.lost) Conflict(kind, node.title, text),
        ]);
        if (r.plan.sameAs(mine)) continue;
        r.plan.applyTo(node);
        changed = true;
      }
      return changed;
    });
    out.addAll(lost);
  }

  // -------------------------------------------------------- os rascunhos --

  Future<void> _draft(String dir, NewDraft d) async {
    final book = _book(dir);
    // Já entrou: o pacote veio outra vez.
    if (book.findAny(d.id) != null) return;
    Directory('$dir/$draftsDir').createSync(recursive: true);
    final title = d.title.isEmpty ? names().fromPhone : d.title;
    final file = newLooseFile(dir, draftsDir, title);
    final path = '$dir/$file';
    if (!await workspace.book.convertNewIn(dir, book, path)) {
      throw const _NotNow();
    }
    try {
      final blank = await _read(path);
      if (blank == null) throw const _NotNow();
      final paras = d.paras.isEmpty ? [Para('Text body', const [])] : d.paras;
      final merge = overwriteText(blank.paras, paras);
      if (!await _rewrite(path, path, blank, merge)) throw const _NotNow();
      _mutate(dir, (book) {
        if (book.findAny(d.id) != null) return false;
        book.drafts.add(
          BookNode(
            id: d.id,
            kind: BookNodeKind.chapter,
            title: title,
            file: file,
          ),
        );
        return true;
      });
    } on Object {
      _delete(path);
      rethrow;
    }
  }

  // ------------------------------------------------------------ o texto --

  /// O arquivo e o título do documento [id]; null se não está mais no livro.
  static ({String file, String title})? _docOf(Book book, String id) {
    final node = book.findAny(id);
    if (node != null) {
      final f = node.file;
      return f == null || node.isPart ? null : (file: f, title: node.title);
    }
    for (final n in book.notes) {
      if (n.id == id) return (file: n.file, title: n.name);
    }
    return null;
  }

  Future<void> _text(String dir, TextChange t, List<Conflict> out) async {
    final at = _docOf(_book(dir), t.id);
    if (at == null || !File('$dir/${at.file}').existsSync()) {
      return _rescue(dir, t, out);
    }
    final path = '$dir/${at.file}';
    final doc = workspace.doc;
    var tab = workspace.tabOf(path);
    // Aberto em outro programa: não é nosso para mudar.
    if (tab == null && workspace.locks.inspect(path) is LockedBy) {
      throw const _NotNow();
    }
    // O texto que só está na aba entra no arquivo antes.
    if (tab != null && doc.tabModified(tab)) {
      final screen = doc.currentTab;
      if (tab != screen) doc.activateTab(tab);
      if (doc.readOnly || !await workspace.save()) throw const _NotNow();
      if (screen != null && doc.tabs.contains(screen)) doc.activateTab(screen);
      await _pause();
    }
    final before = await _read(path);
    if (before == null) throw const _NotNow();
    final merge = mergeText(t.edit, before.paras);
    if (merge.ops.isEmpty && !merge.conflict) return;
    var lost = merge.conflict || before.tracked;
    if (merge.ops.isNotEmpty && !before.tracked) {
      final tmp = _beside(path);
      try {
        if (await _rewrite(path, tmp, before, merge)) {
          await doc.whileWorking(() async {
            // O capítulo pode ter aberto enquanto o motor trabalhava.
            tab = workspace.tabOf(path);
            if (tab != null && doc.tabModified(tab!)) throw const _NotNow();
            Future<bool> swap() async {
              _snapshotBefore(dir, t.id, path);
              File(tmp).renameSync(path);
              _remember(path);
              return true;
            }

            final ok = tab == null
                ? await swap()
                : await doc.reloadTab(tab!, path, between: swap);
            if (!ok) throw const _NotNow();
          });
        } else {
          lost = true;
        }
      } finally {
        _delete(tmp);
      }
    }
    if (lost) {
      await _keepPhoneVersion(dir, t, path);
      out.add(Conflict(ConflictKind.text, at.title, _newTextOf(t.edit)));
    }
  }

  /// O capítulo sumiu daqui: o texto do telefone vira um rascunho.
  Future<void> _rescue(String dir, TextChange t, List<Conflict> out) async {
    if (t.edit.isEmpty) return;
    final id = 'r${t.id}';
    final title = names().rescued(
      t.edit.paras
          .map((p) => p.text.trim())
          .firstWhere((s) => s.isNotEmpty, orElse: () => ''),
    );
    await _draft(dir, (
      id: isDocId(id) ? id : 'r${t.id.hashCode}',
      title: title.length > maxTitle ? title.substring(0, maxTitle) : title,
      paras: [
        for (final p in t.edit.paras)
          p.locked ? Para('Text body', [ParaRun(p.text)]) : p,
      ],
    ));
    out.add(Conflict(ConflictKind.deleted, title, ''));
  }

  /// A versão inteira do telefone vira um instantâneo do capítulo.
  Future<void> _keepPhoneVersion(String dir, TextChange t, String path) async {
    final target = newSnapshotPath(dir, t.id, DateTime.now());
    final now = await _read(path);
    if (now == null) throw const _NotNow();
    var ok = false;
    if (!now.tracked) {
      ok = await _rewrite(
        path,
        target,
        now,
        overwriteText(now.paras, t.edit.paras),
      );
    }
    if (!ok) {
      // Um documento novo, com os estilos do livro.
      final paras = [
        for (final p in t.edit.paras)
          p.locked ? Para('Text body', [ParaRun(p.text)]) : p,
      ];
      if (!await workspace.book.convertNewIn(dir, _book(dir), target)) {
        throw const _NotNow();
      }
      final blank = await _read(target);
      if (blank == null ||
          !await _rewrite(
            target,
            target,
            blank,
            overwriteText(blank.paras, paras),
          )) {
        _delete(target);
        throw const _NotNow();
      }
    }
    _record(dir, t.id, target, names().fromPhone);
  }

  /// O que o telefone escreveu de novo, para o aviso.
  static String _newTextOf(TextEdit e) => [
    for (final x in e.now)
      if (x.origin == null || x.para != e.base[x.origin!]) x.para.text,
  ].join('\n');

  // -------------------------------------------------- o motor e o disco --

  static Future<ParaDoc?> _read(String path) =>
      Isolate.run(() => readParagraphs(path));

  static int _serial = 0;

  /// O motor aplica [merge] em [source] e grava em [target] (que pode ser o
  /// mesmo). false: o resultado não é o esperado, e nada foi gravado.
  Future<bool> _rewrite(
    String source,
    String target,
    ParaDoc before,
    TextMerge merge,
  ) async {
    final tmp = _beside(target);
    try {
      final ran = await _convert.convertWith(
        source,
        tmp,
        'odt',
        command: quillMacro('AplicarParagrafos', [
          MacroOps(paragraphOps(merge.ops, before.paras)),
        ]),
        args: '',
      );
      if (!ran) return false;
      final got = await _read(tmp);
      if (got == null) return false;
      if (!cameOut(merge, before, got)) {
        // Um arquivo que não nasceu deste motor muda só de ser regravado:
        // compara-se com ele regravado, sem troca nenhuma.
        final plain = '$tmp.igual.odt';
        try {
          if (!await _convert.convert(source, plain, 'odt')) return false;
          final same = await _read(plain);
          if (same == null || !cameOut(merge, same, got)) return false;
        } finally {
          _delete(plain);
        }
      }
      File(tmp).renameSync(target);
      return true;
    } finally {
      _delete(tmp);
    }
  }

  static String _beside(String path) {
    final slash = path.lastIndexOf('/');
    return '${path.substring(0, slash)}/'
        '.telefone-${_serial++}-${path.substring(slash + 1)}';
  }

  void _snapshot(String dir, String id, String path, String name) {
    final to = newSnapshotPath(dir, id, DateTime.now());
    File(path).copySync(to);
    _record(dir, id, to, name);
  }

  void _record(String dir, String id, String path, String name) {
    recordSnapshot(
      dir,
      id,
      path,
      at: DateTime.now(),
      name: name,
      words: _wordsOf(path),
    );
    if (_isOpen(dir)) workspace.snapshotsChanged();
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

  static void _delete(String path) {
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } on FileSystemException {
      // Já foi.
    }
  }
}
