import 'dart:async';

import '../../../book/book.dart';
import '../../../book/book_controller.dart';
import '../../../book/book_io.dart' show chapterBookmarks;
import '../../../document/document_controller.dart';
import '../../../document/workspace.dart';
import '../../organisms/layout_dialogs.dart';
import '../../organisms/paragraph_dialog.dart';
import '../../organisms/reference_dialogs.dart';
import '../../organisms/watermark_dialog.dart';
import 'flow_scope.dart';

/// Os fluxos da página, do parágrafo e das referências que pedem uma janela:
/// marca d'água, tamanho, margens, cor, imagem, parágrafo, marcadores e
/// referência cruzada (Extract Class: saiu do estado da página).
class LayoutFlows {
  LayoutFlows({
    required this.workspace,
    required this.scope,
    required this.currentChapter,
  });

  final Workspace workspace;
  final FlowScope scope;

  /// O capítulo da tela, para a referência cruzada pular o dele.
  final BookNode? Function() currentChapter;

  DocumentController get _doc => workspace.doc;
  BookController get _books => workspace.book;

  Future<void> watermark() async {
    if (!_doc.canEdit) return;
    final w = await showWatermarkDialog(
      scope.context(),
      current: _doc.snapshot.page.watermark,
    );
    if (!scope.mounted()) return;
    if (w != null) _doc.setWatermark(w);
    scope.focusDocument();
  }

  Future<void> pageSize() => _dialog(() async {
    final size = await showPageSizeDialog(scope.context());
    if (size != null) _doc.setPageSize(size);
  });

  Future<void> pageMargins() => _dialog(() async {
    final margins = await showMarginsDialog(scope.context());
    if (margins != null) _doc.setPageMargins(margins);
  });

  Future<void> pageColor() => _dialog(() async {
    final choice = await showPageColorDialog(
      scope.context(),
      current: _doc.snapshot.page.pageColor,
    );
    if (choice != null) _doc.setPageColor(choice.rgb);
  });

  Future<void> imageSize() =>
      _dialog(() => showImageSizeDialog(scope.context(), doc: _doc));

  /// Uma janela da página ou da imagem (D-106); depois, o foco volta ao texto.
  Future<void> _dialog(Future<void> Function() open) async {
    if (!_doc.canEdit) return;
    await open();
    if (scope.mounted()) scope.focusDocument();
  }

  Future<void> paragraphDialog() async {
    if (!_doc.canEdit) return;
    final changes = await showParagraphDialog(
      scope.context(),
      noSpaceSameStyle: _doc.noSpaceSameStyleOfStyle,
      borderSides: _doc.paragraphBorderSides,
      tabs: _doc.paragraphTabs,
    );
    if (!scope.mounted()) return;
    if (changes != null) _doc.applyParagraph(changes);
    scope.focusDocument();
  }

  /// Pede uma cópia nova e espera ela chegar (até 3 s): as listas dos
  /// marcadores, dos títulos e das legendas vêm dela.
  Future<void> _freshSnapshot() async {
    final before = _doc.snapshot;
    final arrived = Completer<void>();
    void listener() {
      if (!identical(_doc.snapshot, before) && !arrived.isCompleted) {
        arrived.complete();
      }
    }

    _doc.addListener(listener);
    _doc.refreshSnapshot();
    try {
      await arrived.future.timeout(
        const Duration(seconds: 3),
        onTimeout: () {},
      );
    } finally {
      _doc.removeListener(listener);
    }
  }

  Future<void> bookmarks() async {
    await _freshSnapshot();
    if (!scope.mounted() || !_doc.isOpen) return;
    final answer = await showBookmarkDialog(
      scope.context(),
      bookmarks: _doc.snapshot.bookmarks,
      canEdit: _doc.canEdit,
      onDelete: _doc.deleteBookmark,
    );
    if (answer == null || !scope.mounted()) return;
    switch (answer) {
      case (BookmarkVerb.insert, final name):
        _doc.insertBookmark(name);
      case (BookmarkVerb.go, final name):
        _doc.goToBookmark(name);
    }
    scope.focusDocument();
  }

  Future<void> crossReference() async {
    await _freshSnapshot();
    if (!scope.mounted() || !_doc.isOpen) return;
    // Num livro, os marcadores dos outros capítulos (o compilar junta tudo).
    final book = _books.book, current = currentChapter();
    Future<List<(String, String)>>? others;
    if (book != null) {
      final files = <String, String>{
        for (final c in book.chapters)
          if (c.id != current?.id) ?_books.pathOf(c): c.title,
      };
      others = chapterBookmarks(files);
    }
    final snap = _doc.snapshot;
    final answer = await showCrossRefDialog(
      scope.context(),
      headings: snap.outline,
      bookmarks: snap.bookmarks,
      captions: snap.captions,
      otherBookmarks: others,
    );
    if (answer == null || !scope.mounted()) return;
    final (target, format) = answer;
    switch (target) {
      case HeadingTarget(:final index):
        _doc.insertHeadingRef(index, format);
      case BookmarkTarget(:final name):
        _doc.insertBookmarkRef(name, format);
      case CaptionTarget(:final caption):
        _doc.insertCaptionRef(caption, format);
    }
    scope.focusDocument();
  }
}
