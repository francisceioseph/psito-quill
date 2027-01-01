// O arquivo de uma aba que outro programa mudou (D-152). O Quill olha o disco
// ao salvar, quando a janela volta ao foco e quando a aba vem para a tela:
// nada fica vigiando no meio.
//
// A regra: nenhum dos dois textos some. O que não fica no arquivo vira um
// instantâneo do capítulo ou, fora de um livro, um arquivo ao lado.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../book/odt_zip.dart' show readOdtContent;
import 'document_controller.dart';
import 'workspace.dart';

/// A cara do arquivo no disco quando a aba o leu ou gravou. Só o tamanho e a
/// hora: ler o texto de novo a cada foco custaria mais do que vale.
class DiskStamp {
  const DiskStamp(this.size, this.modified);
  final int size;
  final DateTime modified;

  /// null: não há arquivo em [path].
  static DiskStamp? of(String? path) {
    if (path == null || path.isEmpty) return null;
    final s = FileStat.statSync(path);
    return s.type == FileSystemEntityType.file
        ? DiskStamp(s.size, s.modified)
        : null;
  }

  @override
  bool operator ==(Object other) =>
      other is DiskStamp && other.size == size && other.modified == modified;

  @override
  int get hashCode => Object.hash(size, modified);
}

/// A resposta a "este arquivo mudou fora do Quill": ficar com o texto da
/// tela, usar o do arquivo, ou decidir depois (nada muda).
enum OutsideChoice { mine, theirs, later }

/// Os textos que ficam no livro ou no nome do arquivo ao lado, e os avisos,
/// na língua da pessoa.
typedef OutsideNames = ({
  /// A versão com o que estava no arquivo.
  String theirs,

  /// A versão com o que estava na tela.
  String mine,

  /// O aviso de que a aba leu o arquivo de novo.
  String reloaded,

  /// O aviso de que não deu para guardar um dos textos: nada mudou.
  String failed,
});

class OutsideChanges {
  OutsideChanges(this.workspace);
  final Workspace workspace;

  OutsideNames names = const (
    theirs: 'Mudado por fora',
    mine: 'Antes da mudança de fora',
    reloaded: '',
    failed: '',
  );

  /// A UI pergunta. [inBook]: o outro texto vira um instantâneo; senão, um
  /// arquivo ao lado. Sem ninguém para perguntar, fica o da tela.
  Future<OutsideChoice> Function({required bool inBook})? ask;

  /// Quanto o arquivo tem de ficar parado para se ler: o outro programa pode
  /// estar no meio da gravação.
  @visibleForTesting
  Duration settle = const Duration(milliseconds: 400);

  bool _checking = false;

  /// A pergunta está na tela: a volta do foco não abre outra por cima.
  bool _asking = false;

  /// O estado do disco sobre o qual a pessoa disse "depois": a pergunta não
  /// volta a cada foco, só ao salvar ou se o arquivo mudar de novo.
  DiskStamp? _later;

  DocumentController get _doc => workspace.doc;

  /// Salvar agora apagaria o que outro programa gravou. Separado do
  /// [beforeSave]: sem isto, todo salvamento esperaria um instante, e uma
  /// tecla entraria no meio.
  bool get mustAsk => switch (_doc.currentTab) {
    final tab? => _doc.changedOutside(tab),
    null => false,
  };

  /// Antes de salvar a aba da tela. true: pode gravar por cima.
  Future<bool> beforeSave() async {
    final tab = _doc.currentTab;
    if (tab == null || !_doc.changedOutside(tab)) return true;
    return _resolve(tab);
  }

  /// A janela voltou, ou a aba veio para a tela. Sem nada por salvar, a aba
  /// lê o arquivo de novo; com algo por salvar, pergunta (se [mayAsk]).
  Future<void> check({bool mayAsk = true}) async {
    final tab = _doc.currentTab;
    if (_checking || tab == null || !_ready(tab)) return;
    _checking = true;
    try {
      final path = _doc.path!;
      final before = DiskStamp.of(path);
      await Future<void>.delayed(settle);
      if (!_ready(tab) || DiskStamp.of(path) != before || !_readable(path)) {
        return;
      }
      if (!_doc.modified && !_doc.justEdited) {
        await _reload(tab, path);
      } else if (_doc.modified && mayAsk && before != _later) {
        await _resolve(tab);
      }
    } finally {
      _checking = false;
    }
  }

  bool _ready(DocTab tab) =>
      _doc.currentTab == tab &&
      _doc.isOpen &&
      _doc.busy == null &&
      !_asking &&
      _doc.changedOutside(tab);

  /// Um ODT pela metade não se lê; dos outros formatos, vale o tempo parado.
  static bool _readable(String path) {
    if (!path.toLowerCase().endsWith('.odt')) return true;
    try {
      return readOdtContent(path) != null;
    } on Object {
      return false;
    }
  }

  Future<bool> _resolve(DocTab tab) async {
    if (_asking) return false;
    _asking = true;
    try {
      return await _askAndApply(tab);
    } finally {
      _asking = false;
    }
  }

  Future<bool> _askAndApply(DocTab tab) async {
    final path = _doc.path!;
    final inBook = workspace.book.snapshotNodeAt(path) != null;
    final choice =
        await (ask?.call(inBook: inBook) ?? Future.value(OutsideChoice.mine));
    if (_doc.currentTab != tab || !_doc.isOpen) return false;
    switch (choice) {
      case OutsideChoice.later:
        _later = DiskStamp.of(path);
        return false;
      case OutsideChoice.mine:
        final seen = DiskStamp.of(path);
        if (!await _keepFile(path)) return _fail();
        // O que se guardou é o que o salvar vai apagar.
        if (DiskStamp.of(path) != seen) return _fail();
        tab.disk = seen;
        return true;
      case OutsideChoice.theirs:
        if (!_readable(path) || !await _keepScreen(path)) return _fail();
        await _read(tab, path);
        // O texto da tela é outro: quem ia salvar, dividir ou sair para aqui.
        return false;
    }
  }

  bool _fail() {
    _doc.notice(names.failed, failed: true);
    return false;
  }

  /// Sem nada por salvar: num livro, o texto de antes vira uma versão, porque
  /// o arquivo já não o tem.
  Future<void> _reload(DocTab tab, String path) async {
    final node = workspace.book.snapshotNodeAt(path);
    if (node != null &&
        await workspace.takeSnapshot(node, name: names.mine) == null) {
      return;
    }
    // Começou a escrever enquanto a versão saía: a pergunta vem ao salvar.
    if (!_ready(tab) || _doc.modified || _doc.justEdited) return;
    await _read(tab, path);
  }

  Future<void> _read(DocTab tab, String path) async {
    await _doc.quietly(() => _doc.reloadTab(tab, path, hold: true));
    _doc.notice(names.reloaded);
    unawaited(workspace.book.refreshWords());
  }

  /// Guarda o que está no arquivo.
  Future<bool> _keepFile(String path) async {
    final node = workspace.book.snapshotNodeAt(path);
    if (node != null) {
      return await workspace.takeSnapshot(
            node,
            name: names.theirs,
            fromFile: true,
          ) !=
          null;
    }
    try {
      File(path).copySync(_beside(path, names.theirs));
      return true;
    } on FileSystemException {
      return false;
    }
  }

  /// Guarda o que está na tela.
  Future<bool> _keepScreen(String path) async {
    final node = workspace.book.snapshotNodeAt(path);
    if (node != null) {
      return await workspace.takeSnapshot(node, name: names.mine) != null;
    }
    final target = _beside(path, names.mine);
    final ok = await _doc.exportTo(
      target,
      target.substring(target.lastIndexOf('.') + 1).toLowerCase(),
    );
    Workspace.deleteLockOf(target);
    return ok && File(target).existsSync();
  }

  /// "livro.odt" vira "livro (nome).odt", ou "livro (nome 2).odt".
  static String _beside(String path, String name) {
    final slash = path.lastIndexOf('/'), dot = path.lastIndexOf('.');
    final cut = dot > slash ? dot : path.length;
    for (var i = 1; ; i++) {
      final n = i == 1 ? name : '$name $i';
      final p = '${path.substring(0, cut)} ($n)${path.substring(cut)}';
      if (!File(p).existsSync()) return p;
    }
  }
}
