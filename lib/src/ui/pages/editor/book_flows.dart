import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../l10n/gen/app_localizations.dart';
import '../../../book/book.dart';
import '../../../book/book_controller.dart';
import '../../../book/book_search.dart';
import '../../../book/docx_import.dart';
import '../../../diagnostics/diagnostic_log.dart';
import '../../../document/book_replacer.dart';
import '../../../document/document_controller.dart';
import '../../../document/search.dart';
import '../../../document/workspace.dart';
import '../../molecules/w_dialog.dart';
import '../../organisms/book_dialogs.dart';
import '../../organisms/compile_dialog.dart';
import '../../organisms/goals_dialog.dart';
import '../../organisms/phone_pairing_dialog.dart';
import '../../organisms/snapshots_dialog.dart';
import 'flow_scope.dart';

/// Os fluxos do livro que pedem uma janela ou um aviso: livro novo e aberto,
/// importar, capítulo, cenas, instantâneos, metas e compilar (Extract Class:
/// saiu do estado da página).
class BookFlows {
  BookFlows({
    required this.workspace,
    required this.scope,
    required this.openBinder,
    required this.backToDocument,
  });

  final Workspace workspace;
  final FlowScope scope;

  /// Abre o fichário, se ainda não está aberto.
  final VoidCallback openBinder;

  /// Devolve a tela à página, com o foco no texto.
  final VoidCallback backToDocument;

  DocumentController get _doc => workspace.doc;
  BookController get _books => workspace.book;

  /// O capítulo da tela, se é do livro.
  BookNode? get currentChapter => _books.chapterAt(_doc.path);

  /// As palavras de hoje (D-083), com o capítulo da tela pelo motor; null
  /// sem livro ou antes da primeira contagem.
  int? get writtenToday {
    final current = currentChapter, w = _doc.wordCount;
    return _books.writtenToday(
      liveId: current?.id,
      liveWords: w == null || w.selection ? null : w.words,
    );
  }

  /// As palavras do livro, com o capítulo da tela pelo motor.
  int get bookWordsNow {
    final book = _books.book, current = currentChapter, w = _doc.wordCount;
    if (book == null) return 0;
    if (current == null || w == null || w.selection) return book.words;
    return book.words - current.words + w.words;
  }

  void _notice(String text, {bool failed = false}) =>
      _doc.notice(text, failed: failed);

  void _showError(String text) => scope.notices.post(text, problem: true);

  void _bookFailed(AppLocalizations l10n, BookError e) {
    diagnostics?.event(DiagEvent.bookFailed);
    _showError(_bookError(l10n, e));
  }

  String _bookError(AppLocalizations l10n, BookError e) => switch (e) {
    BookError.missing => l10n.bookErrorMissing,
    BookError.invalid || BookError.newerFormat => l10n.bookErrorInvalid,
    BookError.exists => l10n.bookErrorExists,
    BookError.writeFailed => l10n.bookErrorWrite,
  };

  /// "Substituir no livro" (D-120): pergunta, troca e diz o que mudou.
  Future<bool> replaceInBook(
    SearchQuery q,
    String replacement,
    BookSearchResult found, {
    required bool extras,
  }) async {
    final l10n = AppLocalizations.of(scope.context());
    final ok = await showWDialog<bool>(
      scope.context(),
      builder: (context) => WDialog(
        title: l10n.replaceBook,
        width: 420,
        content: Text(
          replacement.isEmpty
              ? l10n.replaceBookErase(
                  l10n.bookHitsCount(found.total, found.chapters.length),
                  q.text,
                )
              : l10n.replaceBookAsk(
                  l10n.bookHitsCount(found.total, found.chapters.length),
                  q.text,
                  replacement,
                ),
        ),
        actions: [
          WDialogAction(l10n.dialogCancel, () => Navigator.pop(context, false)),
          WDialogAction(
            l10n.replaceBook,
            () => Navigator.pop(context, true),
            kind: WDialogActionKind.danger,
          ),
        ],
      ),
    );
    if (ok != true || !scope.mounted()) return false;
    final r = await BookReplacer(workspace).run(
      q,
      replacement,
      snapshotName: l10n.replaceBookSnapshot,
      includeExtras: extras,
    );
    if (!scope.mounted()) return false;
    if (r == null) {
      _showError(l10n.replaceBookFailed);
      return false;
    }
    final done = l10n.replaceBookDone(l10n.bookHitsCount(r.count, r.chapters));
    if (r.failed.isEmpty) {
      _notice(done);
    } else {
      _showError('$done ${l10n.replaceBookLeft(r.failed.join(', '))}');
    }
    return true;
  }

  Future<void> newBook() async {
    final l10n = AppLocalizations.of(scope.context());
    final answer = await showNewBookDialog(scope.context(), workspace.dialogs);
    if (answer == null || !scope.mounted()) return;
    if (!await workspace.closeBook()) return;
    try {
      final book = await _books.create(
        answer.$2,
        answer.$1,
        firstChapter: l10n.firstChapterTitle,
      );
      workspace.adoptBook(answer.$2, book);
    } on BookException catch (e) {
      _bookFailed(l10n, e.error);
    }
  }

  Future<void> openBook() async {
    final l10n = AppLocalizations.of(scope.context());
    final dir = await workspace.dialogs.pickDirectory(
      label: l10n.commandOpenBook,
    );
    if (dir == null || !scope.mounted()) return;
    final error = await workspace.openBook(dir);
    if (error != null) _bookFailed(l10n, error);
  }

  Future<void> importManuscript() async {
    final l10n = AppLocalizations.of(scope.context());
    final path = await workspace.dialogs.pickManuscript(
      label: l10n.fileTypeManuscripts,
    );
    if (path == null || !scope.mounted()) return;
    final result = await showImportDialog(
      scope.context(),
      manuscript: path,
      importer: DocxImporter(_doc.kit),
      dialogs: workspace.dialogs,
    );
    if (result == null) return;
    if (!await workspace.closeBook()) return;
    workspace.adoptBook(result.$1, result.$2);
  }

  Future<void> newChapter() async {
    final l10n = AppLocalizations.of(scope.context());
    try {
      final node = await _books.addChapter(
        l10n.newChapterTitle,
        afterId: currentChapter?.id,
      );
      workspace.openChapter(node);
      openBinder();
    } on BookException catch (e) {
      _bookFailed(l10n, e.error);
    }
  }

  void newPart() {
    _books.addPart(
      AppLocalizations.of(scope.context()).newPartTitle,
      afterId: currentChapter?.id,
    );
    openBinder();
  }

  // ----------------------------------------------- as cenas (D-079) --

  Future<void> newScene() async {
    final l10n = AppLocalizations.of(scope.context());
    if (!await _doc.insertScene()) {
      // Com o estilo no documento, o que faltou foi o lugar: o cursor está
      // numa tabela, nota, cabeçalho ou quadro (a macro não entra lá).
      if (scope.mounted() && _doc.isOpen) {
        _notice(
          _doc.hasSceneStyle ? l10n.scenesOutsideText : l10n.scenesFailed,
          failed: !_doc.hasSceneStyle,
        );
      }
      return;
    }
    backToDocument();
  }

  Future<void> convertScenes() async {
    final l10n = AppLocalizations.of(scope.context());
    final n = await _doc.convertSceneSeparators();
    if (!scope.mounted()) return;
    _notice(switch (n) {
      < 0 => l10n.scenesFailed,
      0 => l10n.scenesNone,
      _ => l10n.scenesConverted(n),
    }, failed: n < 0);
  }

  Future<void> splitChapter() async {
    final l10n = AppLocalizations.of(scope.context());
    final current = currentChapter;
    if (current == null) return;
    final r = await workspace.splitChapterHere(
      fallbackTitle: l10n.splitContinuationTitle(current.title),
    );
    if (!scope.mounted()) return;
    _notice(switch (r.error) {
      null => l10n.splitDone(r.created!.title),
      ChapterEditError.nothingToSplit => l10n.splitNothing,
      _ => l10n.splitFailed,
    }, failed: r.error != null && r.error != ChapterEditError.nothingToSplit);
    if (r.created != null) openBinder();
  }

  Future<void> joinChapter() async {
    final l10n = AppLocalizations.of(scope.context());
    final current = currentChapter;
    final next = workspace.nextChapter;
    if (current == null) return;
    if (next == null) {
      _notice(l10n.joinNoNext);
      return;
    }
    final ok = await showWDialog<bool>(
      scope.context(),
      builder: (context) => WDialog(
        title: l10n.joinConfirmTitle,
        content: Text(l10n.joinConfirmBody(next.title, current.title)),
        actions: [
          WDialogAction(l10n.dialogCancel, () => Navigator.pop(context, false)),
          WDialogAction(
            l10n.joinConfirm,
            () => Navigator.pop(context, true),
            kind: WDialogActionKind.danger,
          ),
        ],
      ),
    );
    if (ok != true || !scope.mounted()) return;
    final error = await workspace.joinWithNext();
    if (!scope.mounted()) return;
    _notice(switch (error) {
      null => l10n.joinDone(next.title),
      ChapterEditError.noNext => l10n.joinNoNext,
      ChapterEditError.nextModified => l10n.joinNextModified(next.title),
      _ => l10n.joinFailed,
    }, failed: error != null && error != ChapterEditError.noNext);
  }

  // ------------------------------------- os instantâneos (D-081) --

  /// O que pode ter instantâneo na tela: um capítulo, um rascunho ou uma
  /// referência (D-113, a classe 1 dos instantâneos).
  BookNode? get _snapshotNode => _books.snapshotNodeAt(_doc.path);

  Future<void> takeSnapshot() async {
    final l10n = AppLocalizations.of(scope.context());
    final current = _snapshotNode;
    if (current == null) return;
    final s = await workspace.takeSnapshot(current);
    if (!scope.mounted()) return;
    _notice(
      s == null ? l10n.snapshotFailed : l10n.snapshotTaken(current.title),
      failed: s == null,
    );
  }

  /// Os instantâneos do capítulo da tela.
  Future<void> showSnapshots() async {
    final chapter = _snapshotNode;
    if (chapter != null) await showSnapshotsOf(chapter);
  }

  /// Os instantâneos de um capítulo (o fichário pede o de qualquer um).
  /// Com [all] (as "Versões antigas", D-113), a janela troca entre todos os
  /// documentos do livro com arquivo.
  Future<void> showSnapshotsOf(BookNode first, {bool all = false}) async {
    final book = _books.book;
    final request = await showSnapshotsDialog(
      scope.context(),
      workspace: workspace,
      chapter: first,
      onNotice: _notice,
      choices: all && book != null
          ? [...book.chapters, ...book.drafts, ...book.references]
          : const [],
    );
    if (request == null || !scope.mounted()) return;
    final chapter = request.chapter;
    final l10n = AppLocalizations.of(scope.context());
    if (!workspace.viewSnapshot(
      chapter,
      request.snapshot,
      label: l10n.snapshotLabel(chapter.title, request.when),
    )) {
      _notice(l10n.snapshotCompareFailed);
      return;
    }
    backToDocument();
  }

  // ------------------------------------------ as metas e o compilar --

  void showGoals() {
    if (!_books.isOpen) return;
    unawaited(
      showGoalsDialog(
        scope.context(),
        books: _books,
        bookWords: bookWordsNow,
        today: writtenToday ?? 0,
      ),
    );
  }

  /// "Levar para o telefone…" (D-130): o livro aberto, sem passar pelas
  /// Preferências.
  void takeToPhone() {
    final phone = workspace.phone, dir = _books.dir;
    if (phone == null || dir == null) return;
    unawaited(showTakeToPhone(scope.context(), phone, dir));
  }

  void compileBook() {
    if (!_books.isOpen) return;
    unawaited(
      showCompileDialog(
        scope.context(),
        workspace: workspace,
        onNotice: _notice,
      ),
    );
  }
}
