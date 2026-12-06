import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../book/book.dart';
import '../../book/book_controller.dart';
import '../../book/book_io.dart' show chapterBookmarks;
import '../../book/docx_import.dart';
import '../../commands/command_registry.dart';
import '../../commands/commands_book.dart';
import '../../commands/commands_layout.dart';
import '../../commands/commands_references.dart';
import '../../commands/commands_document.dart';
import '../../commands/commands_page.dart';
import '../../commands/commands_view.dart';
import '../../document/comments.dart' show commentThreads;
import '../../document/document_controller.dart';
import '../../document/search.dart' show findSeedFrom;
import '../../document/templates.dart';
import '../../document/workspace.dart';
import '../../files/app_window.dart';
import '../../files/file_dialogs.dart';
import '../../files/save_target.dart';
import '../../settings/settings.dart';
import '../atoms/w_button.dart';
import '../atoms/w_label.dart';
import '../molecules/command_button.dart';
import '../molecules/command_menu.dart';
import '../molecules/info_banner.dart';
import '../organisms/binder_panel.dart';
import '../organisms/book_dialogs.dart';
import '../organisms/snapshots_dialog.dart';
import '../organisms/classic_bars.dart';
import '../organisms/command_palette.dart';
import '../organisms/corkboard.dart';
import '../organisms/doc_tabs.dart';
import '../organisms/document_view.dart';
import '../organisms/file_panel.dart';
import '../organisms/find_panel.dart';
import '../organisms/compile_dialog.dart';
import '../organisms/goals_dialog.dart';
import '../molecules/resizable_side.dart';
import '../organisms/inspector.dart';
import '../organisms/nav_rail.dart';
import '../organisms/changes_panel.dart';
import '../organisms/comments_panel.dart';
import '../organisms/reading_view.dart';
import '../organisms/notes_panel.dart';
import '../../document/outline.dart';
import '../atoms/w_segmented.dart';
import '../organisms/outline_panel.dart';
import '../organisms/page_dialogs.dart';
import '../organisms/paragraph_dialog.dart';
import '../organisms/templates_dialog.dart';
import '../organisms/layout_dialogs.dart';
import '../organisms/watermark_dialog.dart';
import '../organisms/reference_dialogs.dart';
import '../organisms/ruler.dart';
import '../organisms/start_screen.dart';
import '../organisms/ribbon.dart';
import '../organisms/styles_dialog.dart';
import '../organisms/styles_panel.dart';
import '../organisms/table_size_dialog.dart';
import '../organisms/status_bar.dart';
import '../organisms/unsaved_dialog.dart';
import '../organisms/zen_view.dart';
import '../style_labels.dart';
import '../theme_labels.dart';
import '../tokens/themes/families.dart';
import '../templates/editor_template.dart';
import '../templates/ui_zoom.dart';
import '../panel_widths.dart';
import '../tokens/tokens.dart';
import '../molecules/w_dialog.dart';

/// A tela do editor: a faixa (ou os menus do tema 97), a barra de
/// localizar, a página, o painel Formatar e a barra de status.
class EditorPage extends StatefulWidget {
  const EditorPage({
    super.key,
    required this.workspace,
    required this.settings,
    this.window,
    this.scrollController,
    this.showMemory = true,
  });

  final Workspace workspace;
  final Settings settings;
  final AppWindow? window;
  final ScrollController? scrollController;

  /// Mostra o RSS na barra de status (útil enquanto as metas de memória são
  /// medidas).
  final bool showMemory;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

/// Os painéis do trilho, à esquerda. Localizar abre a barra de localizar,
/// não um painel.
enum _LeftPanel { binder, notes, outline, find, styles, comments, changes }

/// Os temas como comandos (a paleta e o menu Exibir do tema 97 os mostram).
const themeFamilyPrefix = 'tema.familia.';
const themeModePrefix = 'tema.modo.';

class _EditorPageState extends State<EditorPage>
    implements
        EditorViewActions,
        BookViewActions,
        PageViewActions,
        ReferenceViewActions,
        LayoutViewActions {
  CommandRegistry? _commands;
  final _docFocus = FocusNode(debugLabel: 'documento');
  bool _fileOpen = false;
  RibbonTab _tab = RibbonTab.home;

  /// A barra de localizar: null fechada; true com a linha de substituir.
  bool? _find;
  final _findKey = GlobalKey<FindPanelState>();
  final _notesKey = GlobalKey<NotesPanelState>();
  final _commentsKey = GlobalKey<CommentsPanelState>();
  bool _reveal = false;

  /// O painel da esquerda, aberto pelo trilho.
  _LeftPanel? _left;

  /// A cortiça no lugar da página (D-084).
  bool _cork = false;
  InspectorPart _part = InspectorPart.text;

  DocumentController get doc => widget.workspace.doc;

  @override
  void initState() {
    super.initState();
    widget.settings.addListener(_onSettings);
    _viewport.addListener(_applyLayout);
    books.addListener(_onBook);
    // O Ctrl+clique num link (D-076): pergunta antes de abrir.
    doc.onLinkClicked = openLink;
  }

  // ------------------------------------------ a Etapa 4 (D-076) --

  @override
  void exportPdf() => unawaited(_exportPdf());
  Future<void> _exportPdf() async {
    final l10n = AppLocalizations.of(context);
    final current = doc.path;
    final name = current == null
        ? l10n.untitled
        : File(current).uri.pathSegments.last
              .replaceFirst(RegExp(r'\.[^.]*$'), '');
    final target = await widget.workspace.dialogs.pickExportPdf(
      suggestedName: '$name.pdf',
      initialDirectory: current == null ? null : File(current).parent.path,
      label: l10n.exportPdfFilter,
    );
    if (target == null || !mounted) return;
    final ok = await doc.exportPdf(target);
    if (!mounted) return;
    doc.notice(ok ? l10n.noticeExported(target) : l10n.noticeExportFailed);
  }

  @override
  void printDocument() => unawaited(_print());
  Future<void> _print() async {
    final l10n = AppLocalizations.of(context);
    final result = await doc.printDocument(_documentName(l10n));
    if (!mounted) return;
    switch (result.outcome) {
      case PrintOutcome.sent:
        doc.notice(l10n.noticePrinted);
      case PrintOutcome.cancelled:
        break;
      case PrintOutcome.failed:
        doc.notice(
          result.error == 'sem-pdf'
              ? l10n.noticePrintNoPdf
              : l10n.noticePrintFailed(result.error),
        );
    }
  }

  @override
  void editLink() => unawaited(_editLink());
  Future<void> _editLink() async {
    final current = doc.link;
    final answer = await showLinkDialog(
      context,
      text: current?.text ?? '',
      url: current?.url ?? '',
    );
    if (answer == null || !mounted) return;
    doc.insertLink(answer.$1, answer.$2);
    _docFocus.requestFocus();
  }

  @override
  void openLink(DocLink link) => unawaited(_openLink(link));
  Future<void> _openLink(DocLink link) async {
    // Só a web e o e-mail: um `file:` levaria o xdg-open a rodar um script
    // ou um .desktop do disco.
    final scheme = Uri.tryParse(link.url.trim())?.scheme.toLowerCase();
    if (!const {'http', 'https', 'mailto'}.contains(scheme)) {
      doc.notice(AppLocalizations.of(context).noticeLinkScheme);
      return;
    }
    if (!mounted || !await confirmOpenLink(context, link.url)) return;
    // O sistema abre (o navegador, o leitor de e-mail): só depois do "Abrir".
    try {
      await Process.start('xdg-open', [
        link.url,
      ], mode: ProcessStartMode.detached);
    } on ProcessException {
      // Sem o xdg-open: nada a fazer.
    }
  }

  // ------------------------------------ as referências (D-090) --

  /// Pede uma cópia nova e espera ela chegar (até 3 s): as listas dos
  /// marcadores, dos títulos e das legendas vêm dela.
  Future<void> _freshSnapshot() async {
    final before = doc.snapshot;
    final arrived = Completer<void>();
    void listener() {
      if (!identical(doc.snapshot, before) && !arrived.isCompleted) {
        arrived.complete();
      }
    }

    doc.addListener(listener);
    doc.refreshSnapshot();
    try {
      await arrived.future.timeout(
        const Duration(seconds: 3),
        onTimeout: () {},
      );
    } finally {
      doc.removeListener(listener);
    }
  }

  @override
  void bookmarks() => unawaited(_bookmarks());
  Future<void> _bookmarks() async {
    await _freshSnapshot();
    if (!mounted || !doc.isOpen) return;
    final answer = await showBookmarkDialog(
      context,
      bookmarks: doc.snapshot.bookmarks,
      canEdit: doc.canEdit,
      onDelete: doc.deleteBookmark,
    );
    if (answer == null || !mounted) return;
    switch (answer) {
      case (BookmarkVerb.insert, final name):
        doc.insertBookmark(name);
      case (BookmarkVerb.go, final name):
        doc.goToBookmark(name);
    }
    _docFocus.requestFocus();
  }

  @override
  void crossReference() => unawaited(_crossReference());
  Future<void> _crossReference() async {
    await _freshSnapshot();
    if (!mounted || !doc.isOpen) return;
    // Num livro, os marcadores dos outros capítulos (o compilar junta tudo).
    final book = books.book, current = _currentChapter;
    Future<List<(String, String)>>? others;
    if (book != null) {
      final files = <String, String>{
        for (final c in book.chapters)
          if (c.id != current?.id) ?books.pathOf(c): c.title,
      };
      others = chapterBookmarks(files);
    }
    final snap = doc.snapshot;
    final answer = await showCrossRefDialog(
      context,
      headings: snap.outline,
      bookmarks: snap.bookmarks,
      captions: snap.captions,
      otherBookmarks: others,
    );
    if (answer == null || !mounted) return;
    final (target, format) = answer;
    switch (target) {
      case HeadingTarget(:final index):
        doc.insertHeadingRef(index, format);
      case BookmarkTarget(:final name):
        doc.insertBookmarkRef(name, format);
      case CaptionTarget(:final caption):
        doc.insertCaptionRef(caption, format);
    }
    _docFocus.requestFocus();
  }

  // ------------------------------------------------- os modelos (D-093) --

  @override
  bool get bookOpen => books.isOpen;

  @override
  void newFromTemplate() => unawaited(_newFromTemplate());
  Future<void> _newFromTemplate() async {
    final l10n = AppLocalizations.of(context);
    final path = await showNewFromTemplateDialog(
      context,
      templates: widget.workspace.templates(),
      folder: templatesDir(),
    );
    if (path == null || !mounted) return;
    if (!await widget.workspace.newFromTemplate(path)) {
      doc.notice(l10n.templatesOpenFailed);
    }
  }

  @override
  void saveAsTemplate() => unawaited(_saveAsTemplate());
  Future<void> _saveAsTemplate() async {
    final l10n = AppLocalizations.of(context);
    final folder = templatesDir();
    final file = await showSaveTemplateDialog(context, folder: folder);
    if (file == null || !mounted) return;
    final ok = await widget.workspace.saveStylesAsTemplate(
      '${folder.path}/$file',
    );
    doc.notice(
      ok
          ? l10n.templatesSaved(file.substring(0, file.length - 4))
          : l10n.templatesSaveFailed,
    );
  }

  @override
  void saveBookTemplate() => unawaited(_saveBookTemplate());
  Future<void> _saveBookTemplate() async {
    final l10n = AppLocalizations.of(context);
    final ok = await widget.workspace.saveBookTemplate();
    if (mounted) {
      doc.notice(ok ? l10n.templatesBookSaved : l10n.templatesSaveFailed);
    }
  }

  @override
  void watermark() => unawaited(_watermark());
  Future<void> _watermark() async {
    if (!doc.canEdit) return;
    final w = await showWatermarkDialog(
      context,
      current: doc.snapshot.page.watermark,
    );
    if (!mounted) return;
    if (w != null) doc.setWatermark(w);
    _docFocus.requestFocus();
  }

  @override
  void pageSize() => unawaited(
    _layoutDialog(() async {
      final size = await showPageSizeDialog(context);
      if (size != null) doc.setPageSize(size);
    }),
  );

  @override
  void pageMargins() => unawaited(
    _layoutDialog(() async {
      final margins = await showMarginsDialog(context);
      if (margins != null) doc.setPageMargins(margins);
    }),
  );

  @override
  void pageColor() => unawaited(
    _layoutDialog(() async {
      final choice = await showPageColorDialog(
        context,
        current: doc.snapshot.page.pageColor,
      );
      if (choice != null) doc.setPageColor(choice.rgb);
    }),
  );

  @override
  void imageSize() =>
      unawaited(_layoutDialog(() => showImageSizeDialog(context, doc: doc)));

  /// Uma janela da página ou da imagem (D-106); depois, o foco volta ao texto.
  Future<void> _layoutDialog(Future<void> Function() open) async {
    if (!doc.canEdit) return;
    await open();
    if (mounted) _docFocus.requestFocus();
  }

  @override
  void paragraphDialog() => unawaited(_paragraphDialog());
  Future<void> _paragraphDialog() async {
    if (!doc.canEdit) return;
    final changes = await showParagraphDialog(
      context,
      noSpaceSameStyle: doc.noSpaceSameStyleOfStyle,
      borderSides: doc.paragraphBorderSides,
      tabs: doc.paragraphTabs,
    );
    if (!mounted) return;
    if (changes != null) doc.applyParagraph(changes);
    _docFocus.requestFocus();
  }

  @override
  void specialCharacter() => unawaited(_specialCharacter());
  Future<void> _specialCharacter() async {
    final char = await showSpecialCharacters(context);
    if (char == null || !mounted) return;
    doc.insertText(char);
    _docFocus.requestFocus();
  }

  BookController get books => widget.workspace.book;

  /// O livro abriu: o fichário aparece; fechou: some (D-071).
  String? _bookDir;
  void _onBook() {
    if (books.dir == _bookDir) return;
    _bookDir = books.dir;
    if (!books.isOpen && _cork) setState(() => _cork = false);
    if (books.isOpen) {
      _setLeft(_LeftPanel.binder);
    } else if (_left == _LeftPanel.binder || _left == _LeftPanel.notes) {
      _setLeft(null);
    }
  }

  void _showError(String text) => ScaffoldMessenger.maybeOf(context)
      ?.showSnackBar(
        SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
      );

  String _bookError(AppLocalizations l10n, BookError e) => switch (e) {
    BookError.missing => l10n.bookErrorMissing,
    BookError.invalid || BookError.newerFormat => l10n.bookErrorInvalid,
    BookError.exists => l10n.bookErrorExists,
    BookError.writeFailed => l10n.bookErrorWrite,
  };

  @override
  bool get binderOpen => _left == _LeftPanel.binder;

  @override
  bool get corkboardOpen => _cork && books.isOpen;

  @override
  void toggleCorkboard() {
    if (!books.isOpen && !_cork) return;
    if (_fileOpen) _fileOpen = false;
    setState(() => _cork = !_cork);
    if (!_cork) _backToDocument();
  }

  /// Abre o capítulo e volta da cortiça para a página.
  void _openFromCork(BookNode chapter) {
    widget.workspace.openChapter(chapter);
    setState(() => _cork = false);
    WidgetsBinding.instance.addPostFrameCallback((_) => _backToDocument());
  }

  @override
  void toggleBinder() => _setLeft(binderOpen ? null : _LeftPanel.binder);

  @override
  bool get notesOpen => _left == _LeftPanel.notes;

  @override
  void toggleNotes() => _setLeft(notesOpen ? null : _LeftPanel.notes);

  @override
  bool get commentsOpen => _left == _LeftPanel.comments;

  @override
  void toggleComments() => _setLeft(commentsOpen ? null : _LeftPanel.comments);

  /// Abre os comentários, se preciso, com o foco no campo do novo (D-088).
  @override
  void newComment() {
    if (!doc.canEdit) return;
    if (_find != null) _closeFind();
    if (!commentsOpen) _setLeft(_LeftPanel.comments);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _commentsKey.currentState?.focusNew(),
    );
  }

  @override
  bool get changesOpen => _left == _LeftPanel.changes;

  @override
  void toggleChanges() => _setLeft(changesOpen ? null : _LeftPanel.changes);

  @override
  EditMode get editMode => doc.reading
      ? EditMode.reading
      : doc.tracking
      ? EditMode.review
      : EditMode.editing;

  /// Os modos (D-089). A Leitura não mexe na Revisão: o Esc volta ao modo de
  /// antes. O Esc sai por um tratador do teclado, como no zen.
  @override
  void setEditMode(EditMode mode) {
    if (!doc.isOpen) return;
    final reading = mode == EditMode.reading;
    if (mode != EditMode.reading) doc.setTracking(mode == EditMode.review);
    if (reading == doc.reading) {
      _backToDocument();
      return;
    }
    if (reading) {
      if (_find != null) _closeFind();
      HardwareKeyboard.instance.addHandler(_readingEscape);
    } else {
      HardwareKeyboard.instance.removeHandler(_readingEscape);
    }
    doc.reading = reading;
    _backToDocument();
  }

  bool _readingEscape(KeyEvent e) {
    if (e is! KeyDownEvent ||
        e.logicalKey != LogicalKeyboardKey.escape ||
        !doc.reading) {
      return false;
    }
    HardwareKeyboard.instance.removeHandler(_readingEscape);
    doc.reading = false;
    _backToDocument();
    return true;
  }

  /// Abre as notas, se preciso, e cria uma nota nova nelas (D-082).
  @override
  void newNote() {
    if (!books.isOpen) return;
    if (_find != null) _closeFind();
    if (!notesOpen) _setLeft(_LeftPanel.notes);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _notesKey.currentState?.newNote(),
    );
  }

  @override
  void newBook() => unawaited(_newBook());
  Future<void> _newBook() async {
    final l10n = AppLocalizations.of(context);
    final answer = await showNewBookDialog(context, widget.workspace.dialogs);
    if (answer == null || !mounted) return;
    if (!await widget.workspace.closeBook()) return;
    try {
      final book = await books.create(
        answer.$2,
        answer.$1,
        firstChapter: l10n.firstChapterTitle,
      );
      widget.workspace.adoptBook(answer.$2, book);
    } on BookException catch (e) {
      _showError(_bookError(l10n, e.error));
    }
  }

  @override
  void openBook() => unawaited(_openBook());
  Future<void> _openBook() async {
    final l10n = AppLocalizations.of(context);
    final dir = await widget.workspace.dialogs.pickDirectory(
      label: l10n.commandOpenBook,
    );
    if (dir == null || !mounted) return;
    final error = await widget.workspace.openBook(dir);
    if (error != null) _showError(_bookError(l10n, error));
  }

  @override
  void importManuscript() => unawaited(_importManuscript());
  Future<void> _importManuscript() async {
    final l10n = AppLocalizations.of(context);
    final path = await widget.workspace.dialogs.pickManuscript(
      label: l10n.fileTypeManuscripts,
    );
    if (path == null || !mounted) return;
    final result = await showImportDialog(
      context,
      manuscript: path,
      importer: DocxImporter(doc.kit),
      dialogs: widget.workspace.dialogs,
    );
    if (result == null) return;
    if (!await widget.workspace.closeBook()) return;
    widget.workspace.adoptBook(result.$1, result.$2);
  }

  /// O capítulo da tela, se é do livro.
  BookNode? get _currentChapter => books.chapterAt(doc.path);

  @override
  void newChapter() => unawaited(_newChapter());
  Future<void> _newChapter() async {
    final l10n = AppLocalizations.of(context);
    try {
      final node = await books.addChapter(
        l10n.newChapterTitle,
        afterId: _currentChapter?.id,
      );
      widget.workspace.openChapter(node);
      if (!binderOpen) _setLeft(_LeftPanel.binder);
    } on BookException catch (e) {
      _showError(_bookError(l10n, e.error));
    }
  }

  // ----------------------------------------------- as cenas (D-079) --

  void _notice(String text) => doc.notice(text);

  @override
  void newScene() => unawaited(_newScene());
  Future<void> _newScene() async {
    final l10n = AppLocalizations.of(context);
    if (!await doc.insertScene()) {
      // Com o estilo no documento, o que faltou foi o lugar: o cursor está
      // numa tabela, nota, cabeçalho ou quadro (a macro não entra lá).
      if (mounted && doc.isOpen) {
        _notice(doc.hasSceneStyle ? l10n.scenesOutsideText : l10n.scenesFailed);
      }
      return;
    }
    _backToDocument();
  }

  @override
  void convertScenes() => unawaited(_convertScenes());
  Future<void> _convertScenes() async {
    final l10n = AppLocalizations.of(context);
    final n = await doc.convertSceneSeparators();
    if (!mounted) return;
    _notice(switch (n) {
      < 0 => l10n.scenesFailed,
      0 => l10n.scenesNone,
      _ => l10n.scenesConverted(n),
    });
  }

  @override
  void splitChapter() => unawaited(_splitChapter());
  Future<void> _splitChapter() async {
    final l10n = AppLocalizations.of(context);
    final current = _currentChapter;
    if (current == null) return;
    final r = await widget.workspace.splitChapterHere(
      fallbackTitle: l10n.splitContinuationTitle(current.title),
    );
    if (!mounted) return;
    _notice(switch (r.error) {
      null => l10n.splitDone(r.created!.title),
      ChapterEditError.nothingToSplit => l10n.splitNothing,
      _ => l10n.splitFailed,
    });
    if (r.created != null && !binderOpen) _setLeft(_LeftPanel.binder);
  }

  @override
  void joinChapter() => unawaited(_joinChapter());
  Future<void> _joinChapter() async {
    final l10n = AppLocalizations.of(context);
    final current = _currentChapter;
    final next = widget.workspace.nextChapter;
    if (current == null) return;
    if (next == null) {
      _notice(l10n.joinNoNext);
      return;
    }
    final ok = await showWDialog<bool>(
      context,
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
    if (ok != true || !mounted) return;
    final error = await widget.workspace.joinWithNext();
    if (!mounted) return;
    _notice(switch (error) {
      null => l10n.joinDone(next.title),
      ChapterEditError.noNext => l10n.joinNoNext,
      ChapterEditError.nextModified => l10n.joinNextModified(next.title),
      _ => l10n.joinFailed,
    });
  }

  // ------------------------------------- os instantâneos (D-081) --

  @override
  void takeSnapshot() => unawaited(_takeSnapshot());
  Future<void> _takeSnapshot() async {
    final l10n = AppLocalizations.of(context);
    final current = _currentChapter;
    if (current == null) return;
    final s = await widget.workspace.takeSnapshot(current);
    if (!mounted) return;
    _notice(
      s == null ? l10n.snapshotFailed : l10n.snapshotTaken(current.title),
    );
  }

  /// As palavras de hoje (D-083), com o capítulo da tela pelo motor; null
  /// sem livro ou antes da primeira contagem.
  int? get _writtenToday {
    final current = _currentChapter, w = doc.wordCount;
    return books.writtenToday(
      liveId: current?.id,
      liveWords: w == null || w.selection ? null : w.words,
    );
  }

  /// As palavras do livro, com o capítulo da tela pelo motor.
  int get _bookWordsNow {
    final book = books.book, current = _currentChapter, w = doc.wordCount;
    if (book == null) return 0;
    if (current == null || w == null || w.selection) return book.words;
    return book.words - current.words + w.words;
  }

  @override
  void showGoals() {
    if (!books.isOpen) return;
    unawaited(
      showGoalsDialog(
        context,
        books: books,
        bookWords: _bookWordsNow,
        today: _writtenToday ?? 0,
      ),
    );
  }

  @override
  void compileBook() {
    if (!books.isOpen) return;
    unawaited(
      showCompileDialog(
        context,
        workspace: widget.workspace,
        onNotice: _notice,
      ),
    );
  }

  @override
  void showSnapshots() {
    final current = _currentChapter;
    if (current != null) unawaited(_showSnapshots(current));
  }

  Future<void> _showSnapshots(BookNode chapter) async {
    final request = await showSnapshotsDialog(
      context,
      workspace: widget.workspace,
      chapter: chapter,
      onNotice: _notice,
    );
    if (request == null || !mounted) return;
    final l10n = AppLocalizations.of(context);
    if (!widget.workspace.viewSnapshot(
      chapter,
      request.snapshot,
      label: l10n.snapshotLabel(chapter.title, request.when),
    )) {
      _notice(l10n.snapshotCompareFailed);
      return;
    }
    _backToDocument();
  }

  @override
  void newPart() {
    books.addPart(
      AppLocalizations.of(context).newPartTitle,
      afterId: _currentChapter?.id,
    );
    if (!binderOpen) _setLeft(_LeftPanel.binder);
  }

  /// Aplica a disposição das páginas (D-047). Em "Várias", as colunas saem
  /// do zoom e da largura da área; o motor só recebe quando o número muda.
  void _applyLayout() {
    if (!doc.isOpen) return;
    _applyOpenZoom();
    switch (widget.settings.pageLayout) {
      case 'livro':
        doc.setViewLayout(columns: 2, book: true);
      case 'varias':
        final v = _viewport.value;
        if (v == null) return;
        // A largura de uma página: a da régua do motor, ou a A4.
        final pageTwips = (doc.ruler?.pageWidth ?? 21000) * 1440 / 2540;
        final per = (pageTwips + pageGapTwips) * v.pxPerTwip;
        final columns = per <= 0
            ? 1
            : ((v.viewSize.width - 48) / per).floor().clamp(1, 12);
        doc.setViewLayout(columns: columns);
      default:
        doc.setViewLayout(columns: 1);
    }
  }

  /// O documento no leitor de tela (D-067): com a preferência, ou com um
  /// leitor de tela ativo (o `accessibleNavigation` do sistema).
  void _syncAccessibility() {
    final on =
        widget.settings.screenReaderDoc ||
        (mounted && MediaQuery.accessibleNavigationOf(context));
    if (on == doc.accessibility) return;
    // Fora do build: o controlador avisa os ouvintes.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) doc.setAccessibility(on);
    });
  }

  /// O zoom ao abrir (Acessibilidade, D-067): uma vez por aba, quando a área
  /// do documento já tem tamanho.
  final _zoomed = Expando<bool>('zoom ao abrir');
  void _applyOpenZoom() {
    final tab = doc.currentTab;
    if (!doc.isOpen ||
        tab == null ||
        _zoomed[tab] == true ||
        _viewport.value == null) {
      return;
    }
    _zoomed[tab] = true;
    switch (widget.settings.zoomOnOpen) {
      case 'largura':
        zoomToFit(page: false);
      case 'pagina':
        zoomToFit(page: true);
    }
  }

  /// Os atalhos escolhidos nas preferências (D-093).
  Map<String, SingleActivator?> _customShortcuts() => {
    for (final MapEntry(:key, :value)
        in widget.settings.customShortcuts.entries)
      key: decodeActivator(value),
  };
  Map<String, String>? _appliedShortcuts;

  void _onSettings() {
    _commands?.scheme = widget.settings.shortcuts;
    if (!identical(_appliedShortcuts, widget.settings.customShortcuts)) {
      _appliedShortcuts = widget.settings.customShortcuts;
      _commands?.overrides = _customShortcuts();
    }
    _syncAccessibility();
    _syncTypewriterSound();
    _applyLayout();
    if (mounted) setState(() {});
  }

  /// O que o motor tem dos sons da máquina de escrever (D-095): ligado e o
  /// volume. null: nunca ligado (nada a desligar).
  (bool, double)? _soundApplied;

  /// Os sons só ficam ligados no plugin (com os sons na memória) no zen com
  /// a máquina de escrever e a preferência; fora disso, desliga e solta.
  void _syncTypewriterSound() {
    final s = widget.settings;
    final on = s.zen && s.zenTypewriter && s.typewriterSound;
    final want = (on, s.typewriterVolume);
    if (want == _soundApplied || (_soundApplied == null && !on)) return;
    _soundApplied = want;
    doc.kit.setTypewriterSound(enabled: on, volume: s.typewriterVolume);
  }

  // ------------------------------------------------- EditorViewActions --

  @override
  bool get inspectorOpen => widget.settings.inspector;

  @override
  bool get revealOpen => _reveal && widget.settings.inspector;

  @override
  void openFind({required bool replace}) => _openFind(replace: replace);

  /// Abre o painel Localizar (ou lhe devolve o foco). [text] é o que a busca
  /// única manda ("Com opções", com o escopo [inBook]); sem ele, a seleção
  /// do documento semeia o campo quando chegar (M4).
  void _openFind({required bool replace, String? text, bool? inBook}) {
    final panel = _findKey.currentState;
    if (_find != null && panel != null) {
      // Já aberto: o texto da busca única troca o campo; a seleção, quando
      // chegar.
      if (_find != replace) setState(() => _find = replace);
      if (text != null) {
        panel.seed(text, inBook: inBook);
      } else {
        panel.focusField();
      }
    } else {
      _findSeed = text;
      _findSeedInBook = inBook;
      setState(() {
        _find = replace;
        _fileOpen = false;
      });
    }
    if (text == null) _seedFindFromSelection();
  }

  /// A seleção do documento vai ao campo do painel, se é uma linha curta e
  /// se a pessoa não digitou nada enquanto o motor respondia.
  void _seedFindFromSelection() {
    if (!doc.hasSelection) return;
    Future<void> ask() async {
      final before = _findKey.currentState?.text;
      if (before == null) return;
      final seed = findSeedFrom(await doc.selectedText());
      if (seed != null) _findKey.currentState?.seed(seed, ifStill: before);
    }

    // O painel que acabou de abrir existe depois do quadro (o setState já
    // pediu um); o que já estava aberto, agora.
    if (_findKey.currentState != null) {
      unawaited(ask());
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(ask()));
    }
  }

  void _closeFind() {
    _findSeed = null;
    _findSeedInBook = null;
    setState(() => _find = null);
    _backToDocument();
  }

  /// A busca única (D-050): o texto e os comandos. "Com opções" abre o
  /// painel Localizar e substituir com o que foi digitado.
  ///
  /// Com um livro aberto, ela procura também nos outros capítulos (A4); a
  /// seleção do documento semeia o campo (M4).
  @override
  void openPalette() {
    final books = widget.workspace;
    final seed = doc.hasSelection
        ? doc.selectedText().then(findSeedFrom)
        : null;
    unawaited(
      showCommandPalette(
        context,
        _commands!,
        doc: doc,
        searchBook: books.book.isOpen
            ? (q) => books.searchBook(q, skipCurrent: true)
            : null,
        seed: seed,
        recentSearches: widget.settings.recentSearches,
        recentCommands: widget.settings.recentCommands,
        onRecent: _rememberChoice,
        onClearRecents: widget.settings.clearPaletteRecents,
      ).then((choice) {
        switch (choice) {
          case null:
            _backToDocument();
          case OpenFindOptions(:final query, :final inBook):
            _openFind(replace: true, text: query, inBook: inBook);
          case GoToHit():
            _backToDocument();
          case GoToBookHit(:final chapterId, :final hit):
            books.openBookHit(chapterId, hit);
            _backToDocument();
          case RunCommand() || UseSearch() || ClearRecents():
            break;
        }
      }),
    );
  }

  /// O que o menu da aba escolheu (B4): tudo vai ao Workspace.
  void _tabMenu(DocTab tab, TabMenuChoice choice) {
    final w = widget.workspace;
    unawaited(switch (choice) {
      TabMenuChoice.close => w.closeTab(tab),
      TabMenuChoice.closeOthers => w.closeOthers(tab),
      TabMenuChoice.closeToTheRight => w.closeToTheRight(tab),
      TabMenuChoice.closeAll => w.closeAll(),
      TabMenuChoice.reopen => w.reopenClosed(),
      TabMenuChoice.copyPath => w.copyTabPath(tab),
      TabMenuChoice.showInFolder => w.showTabInFolder(tab),
    });
  }

  /// O que a busca única guarda como recente (B6): a ocorrência, o "Com
  /// opções" e o comando; nunca cada tecla.
  void _rememberChoice(SearchChoice choice, String query) {
    switch (choice) {
      case RunCommand(:final id):
        widget.settings.addRecentCommand(id);
      case GoToHit() || GoToBookHit() || OpenFindOptions():
        widget.settings.addRecentSearch(query);
      case UseSearch() || ClearRecents():
        break;
    }
  }

  /// O texto e o escopo que a busca única passa ao painel Localizar.
  String? _findSeed;
  bool? _findSeedInBook;

  @override
  void toggleInspector() {
    widget.settings.inspector = !widget.settings.inspector;
  }

  @override
  void toggleReveal() {
    setState(() => _reveal = !revealOpen);
    if (_reveal && !widget.settings.inspector) widget.settings.inspector = true;
  }

  @override
  void insertImage() => unawaited(() async {
    final path = await widget.workspace.dialogs.pickImage(
      label: AppLocalizations.of(context).fileTypeImages,
    );
    if (path != null) doc.insertImage(path);
    _backToDocument();
  }());

  @override
  void insertTable() => unawaited(() async {
    final size = await showTableSizeDialog(context);
    if (size != null) doc.insertTable(size.$1, size.$2);
    _backToDocument();
  }());

  @override
  void newStyle() => unawaited(() async {
    final name = await showNewStyleDialog(context, doc);
    if (name != null) doc.newStyleFromSelection(name);
    _backToDocument();
  }());

  @override
  void manageStyles() => unawaited(
    showStylesDialog(
      context,
      doc,
      commands: _commands,
    ).then((_) => _backToDocument()),
  );

  @override
  void openFilePanel() => _openFile(null);

  /// A seção dos bastidores ao abrir (null: a escolha do painel).
  FileSection? _fileSection;

  void _openFile(FileSection? section) => setState(() {
    _fileSection = section;
    _fileOpen = true;
    _fileJustOpened = true;
    // O onRan das barras vem logo depois do comando, antes do quadro: quem
    // abriu por um atalho não deixa a marca para o próximo clique.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _fileJustOpened = false,
    );
  });

  @override
  bool get outlineOpen => _left == _LeftPanel.outline;

  @override
  void toggleOutline() => _setLeft(outlineOpen ? null : _LeftPanel.outline);

  /// Abre um painel da esquerda. A Estrutura aberta pede ao controlador que
  /// refaça a cópia nas pausas da digitação (D-047).
  void _setLeft(_LeftPanel? p) {
    setState(() => _left = p);
    // O fichário também: as cenas do capítulo da tela vêm da cópia (D-079).
    doc.liveOutline = p == _LeftPanel.outline || p == _LeftPanel.binder;
    // A lista das alterações só é pedida com o painel aberto (D-089).
    doc.liveChanges = p == _LeftPanel.changes;
  }

  @override
  bool get stylesPanelOpen => _left == _LeftPanel.styles;

  @override
  void toggleStylesPanel() =>
      _setLeft(stylesPanelOpen ? null : _LeftPanel.styles);

  @override
  bool get zenOpen => widget.settings.zen;

  /// O modo zen (D-048): tela cheia de verdade, só a página. O Esc sai por um
  /// tratador do teclado, que só existe enquanto o zen está aberto (no
  /// documento, o Esc iria para o motor).
  @override
  void toggleZen() {
    final on = !widget.settings.zen;
    widget.settings.zen = on;
    widget.window?.setFullscreen(on);
    if (on) {
      HardwareKeyboard.instance.addHandler(_zenEscape);
    } else {
      HardwareKeyboard.instance.removeHandler(_zenEscape);
    }
    _backToDocument();
  }

  bool _zenEscape(KeyEvent e) {
    if (e is! KeyDownEvent ||
        e.logicalKey != LogicalKeyboardKey.escape ||
        !widget.settings.zen) {
      return false;
    }
    toggleZen();
    return true;
  }

  @override
  bool get rulerShown => widget.settings.ruler;

  @override
  void toggleRuler() => widget.settings.ruler = !widget.settings.ruler;

  @override
  void toggleStatusBar() =>
      widget.settings.statusBar = !widget.settings.statusBar;

  @override
  bool get statusBarShown => widget.settings.statusBar;

  @override
  String get pageLayout => widget.settings.pageLayout;

  @override
  set pageLayout(String value) => widget.settings.pageLayout = value;

  @override
  void zoomToFit({required bool page}) {
    final v = _viewport.value;
    if (v == null || doc.documentSize.isEmpty) return;
    final h = switch (doc.pageSizeMm100) {
      (_, final h) => h * 1440 / 2540 + pageGapTwips,
      null => 0.0,
    };
    // O ajuste é medido nos pixels da vista; o zoom da página é na tela (D-070).
    final fit = fitZoom(
      v.viewSize,
      rowTwips: doc.documentSize.width,
      pageHeightTwips: h,
      whole: page,
    );
    doc.setZoom(fit * UiZoom.of(context));
  }

  /// Onde a página está na tela, para as réguas (D-046).
  final _viewport = ValueNotifier<DocViewport?>(null);

  @override
  bool get ribbonCollapsed => widget.settings.ribbonCollapsed;

  @override
  void toggleRibbon() =>
      widget.settings.ribbonCollapsed = !widget.settings.ribbonCollapsed;

  @override
  void about() {
    final l10n = AppLocalizations.of(context);
    final version =
        RegExp(r'"ProductVersion":\s*"([^"]*)"')
            .firstMatch(doc.engineVersion)
            ?.group(1) ??
        '';
    unawaited(
      showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WLabel(l10n.appTitle, heading: true),
                const SizedBox(height: 12),
                WLabel(l10n.aboutText(version), maxLines: 3),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: WTextButton(
                    label: l10n.dialogClose,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ).then((_) => _backToDocument()),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAccessibility();
    _syncTypewriterSound();
    final l10n = AppLocalizations.of(context);
    // Os rótulos dos comandos vêm da l10n, que só existe com o contexto.
    if (_commands == null) {
      final registry = CommandRegistry(scheme: widget.settings.shortcuts)
        ..overrides = _customShortcuts();
      _appliedShortcuts = widget.settings.customShortcuts;
      registerEditorCommands(
        registry,
        doc: doc,
        workspace: widget.workspace,
        l10n: l10n,
      );
      registerViewCommands(
        registry,
        doc: doc,
        view: this,
        l10n: l10n,
        settings: widget.settings,
      );
      registerBookCommands(
        registry,
        doc: doc,
        workspace: widget.workspace,
        view: this,
        l10n: l10n,
      );
      registerPageCommands(registry, doc: doc, view: this, l10n: l10n);
      registerReferenceCommands(registry, doc: doc, view: this, l10n: l10n);
      registerLayoutCommands(registry, doc: doc, view: this, l10n: l10n);
      _registerThemeCommands(registry, l10n);
      _commands = registry;
    }
    widget.workspace
      ..labels = FileDialogLabels(
        documents: l10n.fileTypeDocuments,
        untitled: l10n.untitled,
        formats: {
          DocFormat.odt: l10n.formatOdt,
          DocFormat.docx: l10n.formatDocx,
        },
        save: SaveDialogText(
          title: l10n.saveDialogTitle,
          accept: l10n.saveDialogAccept,
          cancel: l10n.dialogCancel,
        ),
      )
      ..onUnsaved = (() => showUnsavedDialog(context, _documentName(l10n)))
      ..onRenameUnsaved = ((title) => showRenameUnsavedDialog(context, title))
      ..onForeignFormat = (path) => showForeignFormatDialog(
        context,
        name: _documentName(l10n),
        format: formatNameOf(path),
      );
  }

  /// O painel que ocupa a esquerda agora (o Localizar fica por cima do que
  /// estiver aberto, com a largura dele).
  PanelId? get _leftPanelId {
    if (_find != null && doc.isOpen) return PanelId.localizar;
    return switch (_left) {
      null => null,
      _LeftPanel.binder => PanelId.fichario,
      _LeftPanel.notes => PanelId.notas,
      _LeftPanel.outline => PanelId.estrutura,
      _LeftPanel.find => PanelId.localizar,
      _LeftPanel.styles => PanelId.estilos,
      _LeftPanel.comments => PanelId.comentarios,
      _LeftPanel.changes => PanelId.alteracoes,
    };
  }

  String _panelName(AppLocalizations l10n, PanelId id) => switch (id) {
    PanelId.fichario => l10n.railBinder,
    PanelId.notas => l10n.railNotes,
    PanelId.estrutura => l10n.outlineTitle,
    PanelId.localizar => l10n.railFind,
    PanelId.estilos => l10n.ribbonStyles,
    PanelId.comentarios => l10n.railComments,
    PanelId.alteracoes => l10n.railChanges,
    PanelId.formatar => l10n.inspectorTitle,
  };

  /// Os temas na paleta e nos atalhos: uma família ou um modo por comando
  /// (D-105).
  void _registerThemeCommands(CommandRegistry registry, AppLocalizations l10n) {
    final s = widget.settings;
    void add(
      String id,
      String label, {
      required VoidCallback run,
      required bool Function() isActive,
    }) => registry.register(
      Command(
        id: id,
        label: label,
        icon: Symbols.palette_rounded,
        run: run,
        isActive: isActive,
      ),
    );
    for (final (id, label) in themeFamilyChoices(l10n)) {
      add(
        '$themeFamilyPrefix$id',
        label,
        run: () => s.themeFamily = id,
        isActive: () => s.themeFamily == id,
      );
    }
    for (final (mode, label) in [
      (QuillThemeMode.claro, l10n.commandLightMode),
      (QuillThemeMode.escuro, l10n.commandDarkMode),
      (QuillThemeMode.sistema, l10n.themeSystem),
    ]) {
      add(
        '$themeModePrefix${mode.name}',
        label,
        run: () => s.themeMode = mode,
        isActive: () => s.themeMode == mode,
      );
    }
  }

  /// O Exibir › Tema do Clássico: as famílias e, abaixo, os modos, com os
  /// nomes curtos (o submenu já diz que são do tema).
  Widget _themeMenu(CommandRegistry commands, AppLocalizations l10n) {
    MenuItemButton item(String id, String label) {
      final c = commands.all.firstWhere((c) => c.id == id);
      return MenuItemButton(
        leadingIcon: Icon(c.active ? Symbols.check_rounded : null, size: 16),
        onPressed: c.run,
        child: Text(label),
      );
    }

    return SubmenuButton(
      menuChildren: [
        for (final (id, label) in themeFamilyChoices(l10n))
          item('$themeFamilyPrefix$id', label),
        const Divider(),
        for (final (mode, label) in themeModeChoices(l10n))
          item('$themeModePrefix${mode.name}', label),
      ],
      child: Text(l10n.menuTheme),
    );
  }

  /// Memoização: a faixa e o painel Formatar só se refazem quando muda o
  /// que eles mostram, e não a cada ladrilho novo ao rolar (D-037).
  final _memo = <String, (Object, Widget)>{};

  Widget _memoized(String slot, Object key, Widget Function() build) {
    if (_memo[slot] case (final k, final w) when k == key) return w;
    final w = build();
    _memo[slot] = (key, w);
    return w;
  }

  @override
  void dispose() {
    if (doc.onLinkClicked == openLink) doc.onLinkClicked = null;
    if (_soundApplied?.$1 ?? false) {
      doc.kit.setTypewriterSound(enabled: false, volume: 0);
    }
    widget.settings.removeListener(_onSettings);
    books.removeListener(_onBook);
    if (widget.workspace.onUnsaved != null) widget.workspace.onUnsaved = null;
    widget.workspace.onForeignFormat = null;
    widget.workspace.onRenameUnsaved = null;
    _commands?.dispose();
    _docFocus.dispose();
    HardwareKeyboard.instance.removeHandler(_zenEscape);
    HardwareKeyboard.instance.removeHandler(_readingEscape);
    _viewport.removeListener(_applyLayout);
    _viewport.dispose();
    super.dispose();
  }

  String _documentName(AppLocalizations l10n) {
    if (doc.recovered case final r?) {
      return l10n.recoveredName(r.name ?? l10n.untitled);
    }
    final p = doc.path;
    final chapter = books.chapterAt(p);
    if (chapter != null) {
      return l10n.bookChapterName(books.book!.title, chapter.title);
    }
    return p == null ? l10n.untitled : File(p).uri.pathSegments.last;
  }

  String _windowTitle(AppLocalizations l10n) {
    final name = _documentName(l10n);
    if (!doc.isOpen) return l10n.appTitle;
    if (doc.readOnly) return l10n.windowTitleReadOnly(name);
    return doc.modified
        ? l10n.windowTitleModified(name)
        : l10n.windowTitle(name);
  }

  /// Um comando que abriu o painel Arquivo ("Recentes e preferências…") o
  /// deixa aberto: o `onRan` das barras não o fecha logo depois.
  bool _fileJustOpened = false;

  /// O que as barras e os menus fazem depois de rodar um comando: o foco volta
  /// ao documento e o painel Arquivo fecha, a não ser que o comando o tenha
  /// aberto agora.
  void _afterCommand() {
    if (_fileJustOpened) {
      _fileJustOpened = false;
      return;
    }
    _backToDocument();
  }

  void _backToDocument() {
    if (_fileOpen) setState(() => _fileOpen = false);
    if (_docFocus.context != null) _docFocus.requestFocus();
  }

  /// Os atalhos valem com o foco em qualquer lugar da tela (na faixa, no
  /// painel Arquivo). Com o foco no documento, ele mesmo os trata antes.
  KeyEventResult _onPageKey(FocusNode node, KeyEvent event) {
    // Ocupado (D-066): as teclas param, também os atalhos.
    if (doc.busy != null) return KeyEventResult.handled;
    if (_fieldKeeps(event)) return KeyEventResult.ignored;
    final command = _commands!.match(event, HardwareKeyboard.instance);
    if (command == null) return KeyEventResult.ignored;
    _commands!.run(command.id);
    return KeyEventResult.handled;
  }

  static final _fieldKeys = {
    LogicalKeyboardKey.keyA,
    LogicalKeyboardKey.keyC,
    LogicalKeyboardKey.keyV,
    LogicalKeyboardKey.keyX, //
    LogicalKeyboardKey.keyZ,
    LogicalKeyboardKey.keyY,
    LogicalKeyboardKey.backspace,
    LogicalKeyboardKey.delete,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.home, LogicalKeyboardKey.end,
  };

  /// Com o foco num campo de texto (uma nota, a busca, a sinopse), as teclas
  /// de editar texto são do campo: Ctrl+Z desfaz a nota, não o capítulo
  /// (D-082). Os outros atalhos (salvar, os painéis, as F-teclas) valem.
  bool _fieldKeeps(KeyEvent event) {
    final focus = FocusManager.instance.primaryFocus?.context;
    if (focus == null ||
        focus.findAncestorWidgetOfExactType<EditableText>() == null) {
      return false;
    }
    final k = HardwareKeyboard.instance;
    if (k.isAltPressed) return false;
    if (!k.isControlPressed && !k.isMetaPressed) {
      // Sem Ctrl, só as F-teclas e o Esc saem do campo.
      final key = event.logicalKey;
      return key != LogicalKeyboardKey.escape &&
          !(key.keyId >= LogicalKeyboardKey.f1.keyId &&
              key.keyId <= LogicalKeyboardKey.f24.keyId);
    }
    return _fieldKeys.contains(event.logicalKey);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final commands = _commands!;
    return Focus(
      onKeyEvent: _onPageKey,
      child: ListenableBuilder(
        listenable: Listenable.merge([doc, commands, books]),
        builder: (context, _) {
          widget.window?.setTitle(_windowTitle(l10n));
          if (widget.settings.zen && doc.isOpen && !doc.documentSize.isEmpty) {
            return _zenView(l10n);
          }
          if (doc.reading && doc.isOpen) return _readingView(l10n);
          final classic = t.component == ComponentStyle.bevel;
          // Tudo o que a faixa e o painel leem e não vem do motor.
          final key = (
            doc.stateRevision,
            books.revision, // o fichário e o título do capítulo
            widget.settings.shortcuts,
            t.id, // o tema aplicado (as preferências mudam antes)
            // As marcas do menu Tema: a escolha muda sem mudar o aplicado.
            widget.settings.themeFamily,
            widget.settings.themeMode,
            _tab,
            _fileOpen,
            _cork,
            _reveal,
            _find != null,
            _left,
            _part,
            widget
                .settings
                .inspector, // o trilho da direita marca a seção aberta
            widget.settings.ribbonCollapsed,
            widget.settings.recentFonts,
            widget.settings.pageLayout,
            widget.settings.ruler, // as caixas da aba Exibir
            widget.settings.statusBar,
            widget.settings.quickAccess,
            widget.settings.customShortcuts, // as dicas dos botões
          );
          // A barra de status e a Estrutura leem também a página e as palavras.
          final statusKey = (key, doc.statusRevision);
          // As larguras dos painéis (B1, D-104). Não entram nas chaves do
          // memo: o painel é o mesmo widget, e quem muda é a moldura.
          final hasRail =
              !(classic || _fileOpen || !(doc.isOpen || books.isOpen));
          final hasRightRail = !(classic || _fileOpen || !doc.isOpen);
          final rails =
              (hasRail ? NavRail.width : 0.0) +
              (hasRightRail ? NavRail.width : 0.0);
          final window = MediaQuery.sizeOf(context).width;
          final leftId = _fileOpen ? null : _leftPanelId;
          final rightId = widget.settings.inspector && doc.isOpen && !_fileOpen
              ? PanelId.formatar
              : null;
          // O da esquerda primeiro, guardando o mínimo para o da direita; o
          // da direita fica com o que sobrar.
          final leftWidth = leftId == null
              ? 0.0
              : fitPanelWidth(
                  widget.settings.panelWidth(leftId),
                  window: window,
                  others: rails + (rightId == null ? 0 : panelMin),
                );
          final rightWidth = rightId == null
              ? 0.0
              : fitPanelWidth(
                  widget.settings.panelWidth(rightId),
                  window: window,
                  others: rails + leftWidth,
                );
          Widget? sized(PanelId? id, Widget? panel) =>
              id == null || panel == null
              ? panel
              : ResizableSide(
                  key: ValueKey(id),
                  panel: id,
                  name: _panelName(l10n, id),
                  width: id == rightId ? rightWidth : leftWidth,
                  window: window,
                  others: rails + (id == rightId ? leftWidth : rightWidth),
                  onRight: id == rightId,
                  onCommit: (w) => widget.settings.setPanelWidth(id, w),
                  child: panel,
                );
          return EditorTemplate(
            busy: doc.busy != null,
            top: _memoized(
              'top',
              key,
              () => _withTabs(
                classic
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ClassicMenuBar(
                            commands: commands,
                            onRan: _afterCommand,
                            extraMenus: [_themeMenu(commands, l10n)],
                          ),
                          ClassicToolbars(
                            commands: commands,
                            doc: doc,
                            onRan: _afterCommand,
                            recentFonts: widget.settings.recentFonts,
                            onFontUsed: widget.settings.useFont,
                          ),
                        ],
                      )
                    : Ribbon(
                        commands: commands,
                        quickAccess: widget.settings.quickAccess,
                        doc: doc,
                        fileOpen: _fileOpen,
                        tab: _tab,
                        onFile: () => setState(() {
                          _fileSection = null;
                          _fileOpen = !_fileOpen;
                        }),
                        onTab: (tab) {
                          setState(() {
                            _tab = tab;
                            _fileOpen = false;
                          });
                          // Com a faixa recolhida, a aba a mostra de novo.
                          if (widget.settings.ribbonCollapsed) {
                            widget.settings.ribbonCollapsed = false;
                          }
                          _backToDocument();
                        },
                        onRan: _afterCommand,
                        collapsed: widget.settings.ribbonCollapsed,
                        onToggleCollapsed: toggleRibbon,
                        onSearch: openPalette,
                        onStylesPanel: toggleStylesPanel,
                        recentFonts: widget.settings.recentFonts,
                        onFontUsed: widget.settings.useFont,
                        trailing: [
                          WToggle(
                            icon: Symbols.dark_mode_rounded,
                            label: l10n.commandDarkMode,
                            value: t.brightness == Brightness.dark,
                            // Sai do "sistema": quem aperta, escolhe.
                            onPressed: () => widget.settings.themeMode =
                                t.brightness == Brightness.dark
                                ? QuillThemeMode.claro
                                : QuillThemeMode.escuro,
                          ),
                        ],
                      ),
              ),
            ),
            rail: classic || _fileOpen || !(doc.isOpen || books.isOpen)
                ? null
                : _memoized(
                    'rail',
                    key,
                    () => NavRail<_LeftPanel?>(
                      label: l10n.railLabel,
                      items: [
                        if (books.isOpen) ...[
                          NavRailItem(
                            _LeftPanel.binder,
                            Symbols.account_tree_rounded,
                            l10n.railBinder,
                          ),
                          NavRailItem(
                            _LeftPanel.notes,
                            Symbols.sticky_note_2_rounded,
                            l10n.railNotes,
                          ),
                        ],
                        if (doc.isOpen) ...[
                          NavRailItem(
                            _LeftPanel.outline,
                            Symbols.toc_rounded,
                            l10n.outlineTitle,
                          ),
                          NavRailItem(
                            _LeftPanel.find,
                            Symbols.find_replace_rounded,
                            l10n.railFind,
                            tooltip: commands.tooltipOf(ViewCommandIds.replace),
                          ),
                          NavRailItem(
                            _LeftPanel.styles,
                            Symbols.style_rounded,
                            l10n.ribbonStyles,
                          ),
                          NavRailItem(
                            _LeftPanel.comments,
                            Symbols.comment_rounded,
                            l10n.railComments,
                            tooltip: commands.tooltipOf(
                              ViewCommandIds.comments,
                            ),
                          ),
                          NavRailItem(
                            _LeftPanel.changes,
                            Symbols.difference_rounded,
                            l10n.railChanges,
                            tooltip: commands.tooltipOf(ViewCommandIds.changes),
                          ),
                        ],
                      ],
                      selected: _find != null ? _LeftPanel.find : _left,
                      onSelected: (p) {
                        if (p == _LeftPanel.find ||
                            (p == null && _find != null)) {
                          _find == null
                              ? openFind(replace: true)
                              : _closeFind();
                          return;
                        }
                        _setLeft(p);
                      },
                    ),
                  ),
            leftPanel: sized(
              leftId,
              _fileOpen ||
                      !(doc.isOpen ||
                          (books.isOpen &&
                              (_left == _LeftPanel.binder ||
                                  _left == _LeftPanel.notes)))
                  ? null
                  // Localizar e substituir (D-062): por cima do painel da
                  // esquerda que estiver aberto, que volta ao fechar.
                  : _find != null && doc.isOpen
                  ? FindPanel(
                      key: _findKey,
                      doc: doc,
                      closeLabel: l10n.findClose,
                      initialText: _findSeed ?? doc.search.query?.text ?? '',
                      initialInBook:
                          _findSeedInBook ?? widget.settings.findInBook,
                      onInBookChanged: (v) => widget.settings.findInBook = v,
                      onClose: _closeFind,
                      searchBook: books.book != null
                          ? widget.workspace.searchBook
                          : null,
                      onOpenBookHit: widget.workspace.openBookHit,
                    )
                  : _left == null
                  ? null
                  : _memoized(
                      'left',
                      // Os comentários mudam sem o estado do motor (D-088).
                      (
                        statusKey,
                        _left == _LeftPanel.comments ||
                                _left == _LeftPanel.binder
                            ? (doc.commentRevision, doc.canEdit)
                            : null,
                        _left == _LeftPanel.changes
                            ? doc.changesRevision
                            : null,
                      ),
                      () => switch (_left!) {
                        _LeftPanel.binder => BinderPanel(
                          books: books,
                          currentPath: doc.path,
                          onOpen: (chapter) => _cork
                              ? _openFromCork(chapter)
                              : widget.workspace.openChapter(chapter),
                          scenes: doc.snapshot.scenes,
                          currentComments: commentThreads(doc.comments)
                              .where((th) => !th.resolved)
                              .length,
                          onOpenScene: (chapter, scene) {
                            widget.workspace.openChapter(chapter, scene: scene);
                            _backToDocument();
                          },
                          onNewChapter: newChapter,
                          onNewPart: newPart,
                          onRename: (id, title) => unawaited(
                            widget.workspace.renameChapter(id, title),
                          ),
                          onRemove: widget.workspace.removeChapter,
                          onSnapshots: (chapter) =>
                              unawaited(_showSnapshots(chapter)),
                          onCorkboard: toggleCorkboard,
                          onClose: toggleBinder,
                          closeLabel: l10n.binderClose,
                        ),
                        _LeftPanel.notes => NotesPanel(
                          key: _notesKey,
                          bookDir: books.dir!,
                          chapters: () =>
                              books.book?.chapters.toList() ?? const [],
                          onOpenChapter: widget.workspace.openChapter,
                          onClose: toggleNotes,
                          closeLabel: l10n.notesClose,
                        ),
                        _LeftPanel.outline => OutlinePanel(
                          entries: doc.snapshot.outline,
                          current: currentHeading(
                            doc.snapshot.outline,
                            doc.page?.$1,
                          ),
                          onJump: (i) {
                            doc.goToHeading(doc.snapshot.outline[i]);
                            _backToDocument();
                          },
                          onStart: () {
                            doc.goToStart();
                            _backToDocument();
                          },
                          onClose: toggleOutline,
                        ),
                        _LeftPanel.comments => CommentsPanel(
                          key: _commentsKey,
                          doc: doc,
                          onClose: toggleComments,
                          closeLabel: l10n.commentsClose,
                          onRan: _afterCommand,
                        ),
                        _LeftPanel.changes => ChangesPanel(
                          doc: doc,
                          onClose: toggleChanges,
                          closeLabel: l10n.changesClose,
                          onRan: _afterCommand,
                        ),
                        _LeftPanel.styles || _LeftPanel.find => StylesPanel(
                          doc: doc,
                          commands: commands,
                          onClose: toggleStylesPanel,
                          onRan: _afterCommand,
                        ),
                      },
                    ),
            ),
            sidePanel: sized(
              rightId,
              widget.settings.inspector && doc.isOpen && !_fileOpen
                  ? _memoized(
                      'inspector',
                      key,
                      () => Inspector(
                        doc: doc,
                        commands: commands,
                        reveal: _reveal,
                        part: _part,
                        onPart: (p) => setState(() => _part = p),
                        onClose: toggleInspector,
                        onRan: _afterCommand,
                        sectionsInRail: !classic,
                      ),
                    )
                  : null,
            ),
            // As seções do Formatar num trilho, como as do OnlyOffice
            // (D-062): escolher abre o painel nela; a aberta fecha.
            rightRail: classic || _fileOpen || !doc.isOpen
                ? null
                : _memoized(
                    'rightRail',
                    key,
                    () => NavRail<InspectorPart>(
                      label: l10n.inspectorSections,
                      items: [
                        for (final p in InspectorPart.values)
                          if ((p != InspectorPart.image ||
                                  doc.graphic != null) &&
                              (p != InspectorPart.table || doc.inTable))
                            NavRailItem(
                              p,
                              inspectorPartIcon(p),
                              inspectorPartLabel(l10n, p),
                              tooltip: p == InspectorPart.text
                                  ? commands.tooltipOf(ViewCommandIds.inspector)
                                  : null,
                            ),
                      ],
                      selected: widget.settings.inspector
                          ? shownInspectorPart(_part, doc)
                          : null,
                      onSelected: (p) {
                        if (p == null) {
                          toggleInspector();
                          return;
                        }
                        setState(() => _part = p);
                        if (!widget.settings.inspector) {
                          widget.settings.inspector = true;
                        }
                      },
                    ),
                  ),
            banner: _fileOpen
                ? null
                : doc.readOnly && doc.viewing == null
                ? InfoBanner(
                    icon: Symbols.lock_outline_rounded,
                    text: l10n.readOnlyBanner(doc.lockOwner ?? ''),
                    actionLabel: l10n.readOnlySaveCopy,
                    onAction: () => unawaited(widget.workspace.saveAs()),
                  )
                : doc.viewing != null
                ? InfoBanner(
                    icon: Symbols.history_rounded,
                    text: l10n.snapshotViewingBanner(doc.viewing!),
                    actionLabel: l10n.snapshotCloseView,
                    onAction: () => unawaited(widget.workspace.closeTab()),
                  )
                : null,
            body: _fileOpen
                ? FilePanel(
                    commands: commands,
                    workspace: widget.workspace,
                    recents: widget.workspace.recents,
                    settings: widget.settings,
                    onClose: _backToDocument,
                    section: _fileSection,
                  )
                : corkboardOpen
                ? Corkboard(
                    books: books,
                    currentId: _currentChapter?.id,
                    onOpen: _openFromCork,
                    onClose: toggleCorkboard,
                  )
                : doc.tabs.isEmpty && doc.docStatus != DocStatus.opening
                ? StartScreen(
                    workspace: widget.workspace,
                    onNewBook: newBook,
                    onImport: importManuscript,
                  )
                : doc.busy == BusyKind.opening
                ? const SizedBox.expand() // o progresso fica no rodapé (D-066)
                : !doc.isOpen || doc.documentSize.isEmpty
                ? Center(
                    child: WLabel(_statusText(l10n), tone: WLabelTone.muted),
                  )
                : _withRulers(
                    DocumentView(
                      doc: doc,
                      commands: commands,
                      focusNode: _docFocus,
                      semanticLabel: l10n.documentArea,
                      scrollController: widget.scrollController,
                      viewport: _viewport,
                      caretWidth: widget.settings.caretWidth.toDouble(),
                      caretBlink: widget.settings.caretBlink,
                    ),
                  ),
            statusBar: !widget.settings.statusBar
                ? null
                : _memoized(
                    'status',
                    statusKey,
                    () => StatusBar(
                      progress: _progress(l10n),
                      fields: [
                        StatusField(
                          _statusText(l10n),
                          tone: _statusTone(),
                          flex: true,
                        ),
                        if (doc.isOpen) ...[
                          if (doc.page case (final page, final pages))
                            StatusField(
                              l10n.statusPage(page, pages),
                              tooltip: l10n.outlineTitle,
                              onTap: toggleOutline,
                              priority: 1,
                            ),
                          if (doc.wordCount case final w?)
                            StatusField(
                              w.selection
                                  ? l10n.statusWordsSelected(w.words)
                                  : l10n.statusWords(w.words),
                              tooltip: l10n.statusWordsTip,
                              menu: _wordsMenu,
                              priority: 1,
                            ),
                          // O livro inteiro (D-071): o que está no livro.json, com o
                          // capítulo da tela pelo que o motor conta agora.
                          if (books.isOpen && _currentChapter != null)
                            StatusField(
                              l10n.statusBookWords(
                                MaterialLocalizations.of(context)
                                    .formatDecimal(_bookWordsNow),
                              ),
                              tooltip: l10n.statusBookWordsTip,
                              onTap: toggleBinder,
                              priority: 2,
                            ),
                          ..._goalFields(l10n),
                          if (doc.language case final lang?)
                            StatusField(
                              lang.tag == '-' ? l10n.languageNone : lang.name,
                              icon: Symbols.spellcheck_rounded,
                              tooltip: l10n.statusLanguageTip,
                              menu: doc.canEdit ? _languageMenu : null,
                              priority: 2,
                            ),
                          if (doc.readOnly)
                            StatusField(
                              l10n.statusReadOnly,
                              tone: WLabelTone.normal,
                              priority: 2,
                            ),
                          if (doc.modified)
                            StatusField(
                              l10n.statusModified,
                              tooltip: commands.tooltipOf(CommandIds.save),
                              onTap: () => commands.run(CommandIds.save),
                              priority: 2,
                            ),
                          if (doc.paragraphStyleId case final s?)
                            StatusField(
                              styleLabel(l10n, s),
                              tooltip: l10n.ribbonStyles,
                              onTap: toggleStylesPanel,
                              priority: 3,
                            ),
                        ],
                      ],
                      trailing: [
                        if (widget.showMemory) ...[
                          MemoryLabel(format: l10n.statusMemory),
                          SizedBox(width: t.space.md),
                        ],
                        if (doc.isOpen) ...[
                          WSegmented<EditMode>(
                            label: l10n.modeLabel,
                            segments: [
                              WSegment(
                                EditMode.editing,
                                l10n.modeEditing,
                                icon: Symbols.edit_rounded,
                                iconOnly: true,
                              ),
                              WSegment(
                                EditMode.review,
                                l10n.modeReview,
                                icon: Symbols.rate_review_rounded,
                                iconOnly: true,
                              ),
                              WSegment(
                                EditMode.reading,
                                l10n.modeReading,
                                icon: Symbols.chrome_reader_mode_rounded,
                                iconOnly: true,
                              ),
                            ],
                            selected: editMode,
                            onChanged: setEditMode,
                            compact: true,
                          ),
                          SizedBox(width: t.space.md),
                          WSegmented<String>(
                            label: l10n.layoutLabel,
                            segments: [
                              WSegment(
                                'uma',
                                l10n.layoutSingle,
                                icon: Symbols.description_rounded,
                                iconOnly: true,
                              ),
                              WSegment(
                                'varias',
                                l10n.layoutMulti,
                                icon: Symbols.view_module_rounded,
                                iconOnly: true,
                              ),
                              WSegment(
                                'livro',
                                l10n.layoutBook,
                                icon: Symbols.menu_book_rounded,
                                iconOnly: true,
                              ),
                            ],
                            selected: widget.settings.pageLayout,
                            onChanged: (v) => widget.settings.pageLayout = v,
                            compact: true,
                          ),
                          SizedBox(width: t.space.md),
                        ],
                        if (doc.isOpen)
                          ZoomControl(
                            zoom: doc.zoom,
                            percentLabel: l10n.zoomPercent,
                            zoomOut: CommandButton(
                              commands: commands,
                              id: CommandIds.zoomOut,
                            ),
                            zoomIn: CommandButton(
                              commands: commands,
                              id: CommandIds.zoomIn,
                            ),
                            menu: _zoomMenu,
                            menuTooltip: l10n.statusZoomTip,
                          ),
                      ],
                    ),
                  ),
          );
        },
      ),
    );
  }

  /// O progresso do motor no rodapé (D-066): abrir (com os números que o
  /// motor manda), salvar (sem número) ou um trabalho de fundo.
  Widget? _progress(AppLocalizations l10n) {
    final label = switch (doc.busy) {
      BusyKind.opening => l10n.busyOpening,
      BusyKind.saving => l10n.busySaving,
      BusyKind.working => l10n.busyWorkingChapters,
      // O nome que o motor dá ("Carregando: "), sem os dois-pontos.
      null => switch (doc.backgroundTask?.replaceAll(RegExp(r'[:\s]+$'), '')) {
        null => null,
        '' => l10n.busyWorking,
        final task => task,
      },
    };
    if (label == null) return null;
    return StatusProgress(
      label: label,
      percent: doc.progress,
      percentLabel: l10n.zoomPercent,
    );
  }

  /// A meta do dia e a da sessão na barra de status (D-083); o clique abre
  /// as metas.
  List<StatusField> _goalFields(AppLocalizations l10n) {
    final book = books.book;
    if (book == null) return const [];
    final today = _writtenToday;
    if (today == null) return const [];
    final m = MaterialLocalizations.of(context);
    final session = books.sessionGoal;
    return [
      if (book.goals.daily case final goal?)
        StatusField(
          l10n.statusGoalToday(m.formatDecimal(today), m.formatDecimal(goal)),
          tone: today >= goal ? WLabelTone.normal : WLabelTone.muted,
          tooltip: l10n.statusGoalTodayTip,
          onTap: showGoals,
          priority: 2,
        ),
      if (session != null)
        StatusField(
          l10n.statusGoalSession(
            m.formatDecimal(books.sessionWritten(today) ?? 0),
            m.formatDecimal(session),
          ),
          tooltip: l10n.goalsSession,
          onTap: showGoals,
          priority: 3,
        ),
    ];
  }

  // ------------------------------------- os menus da barra de status --

  /// As estatísticas: páginas, palavras, caracteres.
  List<Widget> _wordsMenu(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final w = doc.wordCount;
    return [
      if (doc.page case (_, final pages))
        StatusInfoRow(l10n.statusInfoPages, '$pages'),
      if (w != null) ...[
        StatusInfoRow(
          w.selection ? l10n.statusInfoSelected : l10n.statusInfoWords,
          '${w.words}',
        ),
        StatusInfoRow(l10n.statusInfoCharacters, '${w.characters}'),
      ],
      const Divider(),
      plainMenuItem(
        context,
        l10n.statusMoreInfo,
        icon: Symbols.info_rounded,
        onPressed: () => _openFile(FileSection.info),
      ),
    ];
  }

  /// O idioma da seleção (ou do parágrafo): os que têm ortografia
  /// instalada, sem verificação, o do estilo, e a ortografia ao digitar.
  List<Widget> _languageMenu(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final current = doc.language?.tag;
    return [
      StatusInfoRow(
        doc.hasSelection
            ? l10n.languageForSelection
            : l10n.languageForParagraph,
        '',
      ),
      for (final l in doc.languages)
        plainMenuItem(
          context,
          l.name,
          checked: l.tag == current,
          onPressed: () => doc.setLanguage(l.name),
        ),
      plainMenuItem(
        context,
        l10n.languageNone,
        icon: Symbols.block_rounded,
        checked: current == '-',
        onPressed: () => doc.setLanguage(null),
      ),
      plainMenuItem(
        context,
        l10n.languageReset,
        icon: Symbols.restart_alt_rounded,
        onPressed: () => doc.setLanguage(null, reset: true),
      ),
      const Divider(),
      ...commandMenuItems(context, _commands!, [CommandIds.spellOnline]),
    ];
  }

  /// O zoom: as medidas comuns e os ajustes.
  List<Widget> _zoomMenu(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = (doc.zoom * 100).round();
    return [
      for (final p in const [50, 75, 100, 125, 150, 200])
        plainMenuItem(
          context,
          l10n.zoomPercent(p),
          checked: p == now,
          onPressed: () => doc.setZoom(p / 100),
        ),
      const Divider(),
      ...commandMenuItems(context, _commands!, [
        ViewCommandIds.fitWidth,
        ViewCommandIds.fitPage,
      ]),
    ];
  }

  /// A fileira das abas em cima da faixa, só com duas abas ou mais (D-054).
  Widget _withTabs(Widget bars) {
    if (doc.tabs.length < 2) return bars;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DocTabStrip(
          doc: doc,
          onClose: (tab) => unawaited(widget.workspace.closeTab(tab)),
          onMenu: _tabMenu,
          canReopen: widget.workspace.canReopenClosed,
          chapterTitle: (path) => books.chapterAt(path)?.title,
        ),
        bars,
      ],
    );
  }

  /// O modo zen: só a página, com a máquina de escrever e o foco.
  Widget _zenView(AppLocalizations l10n) {
    final s = widget.settings;
    final w = doc.wordCount;
    return ZenView(
      words: switch ([
        if (w != null) l10n.statusWords(w.words),
        if ((books.book?.goals.daily, _writtenToday) case (
          final goal?,
          final today?,
        ))
          l10n.zenGoal(
            MaterialLocalizations.of(context).formatDecimal(today),
            MaterialLocalizations.of(context).formatDecimal(goal),
          ),
      ]) {
        [] => null,
        final parts => parts.join(' · '),
      },
      focus: s.zenFocus,
      typewriter: s.zenTypewriter,
      onFocus: () => s.zenFocus = !s.zenFocus,
      onTypewriter: () => s.zenTypewriter = !s.zenTypewriter,
      sound: s.typewriterSound,
      onSound: () => s.typewriterSound = !s.typewriterSound,
      onPaper: () => s.zenFamily = nextZenFamily(s.zenFamily),
      child: DocumentView(
        doc: doc,
        commands: _commands!,
        focusNode: _docFocus,
        semanticLabel: l10n.documentArea,
        scrollController: widget.scrollController,
        viewport: _viewport,
        typewriter: s.zenTypewriter,
        sounds: s.zenTypewriter && s.typewriterSound,
        focusLines: s.zenFocus ? 2 : 0,
        caretWidth: s.caretWidth.toDouble(),
        caretBlink: s.caretBlink,
      ),
    );
  }

  /// O modo Leitura (D-089): só a página, com uma barrinha em cima (o
  /// título, a página e o sair). Sem faixa, painéis, trilho nem réguas.
  Widget _readingView(AppLocalizations l10n) => ReadingView(
    title: _windowTitle(l10n),
    page: switch (doc.page) {
      (final page, final pages) => l10n.statusPage(page, pages),
      null => null,
    },
    onExit: () =>
        setEditMode(doc.tracking ? EditMode.review : EditMode.editing),
    child: DocumentView(
      doc: doc,
      commands: _commands!,
      focusNode: _docFocus,
      semanticLabel: l10n.documentArea,
      scrollController: widget.scrollController,
      viewport: _viewport,
      caretWidth: widget.settings.caretWidth.toDouble(),
      caretBlink: widget.settings.caretBlink,
    ),
  );

  /// A página com as réguas, se estiverem ligadas (Exibir › Régua).
  Widget _withRulers(Widget view) {
    if (!widget.settings.ruler) return view;
    final r = doc.ruler;
    final indents = doc.paragraphIndents;
    final pages = doc.page?.$2;
    final size = doc.documentSize;
    final margins = doc.snapshot.pageMargins;
    return RulerFrame(
      viewport: _viewport,
      unit:
          RulerUnit.values.asNameMap()[widget.settings.rulerUnit] ??
          RulerUnit.cm,
      data: r == null
          ? null
          : RulerData(
              info: r,
              leftCm: indents['left'] ?? r.indent / 1000,
              firstLineCm: indents['firstline'] ?? 0,
              rightCm: indents['right'] ?? 0,
            ),
      // A pilha do motor: (altura − espaço) / fileiras − espaço (D-036).
      // Com páginas lado a lado, a régua vertical mede uma fileira por vez.
      pages: switch (pages == null || size.isEmpty
          ? 0
          : pageRows(pages, columns: doc.viewColumns, book: doc.bookMode)) {
        <= 0 => null,
        final rows => (
          page: Size(
            size.width - 2 * pageGapTwips,
            (size.height - pageGapTwips) / rows - pageGapTwips,
          ),
          count: rows,
        ),
      },
      margins: margins == null
          ? null
          : (top: margins.top, bottom: margins.bottom),
      onIndents: doc.canEdit
          ? ({double? left, double? firstLine, double? right}) {
              doc.setIndents(left: left, firstLine: firstLine, right: right);
            }
          : null,
      // As tabulações, por diferença (D-102).
      onPutTab: doc.canEdit ? doc.putTabStop : null,
      onRemoveTab: doc.canEdit ? doc.removeTabStop : null,
      onMoveTab: doc.canEdit ? doc.moveTabStop : null,
      // Duplo clique: o painel Formatar, na seção Parágrafo.
      onDoubleTap: () {
        setState(() => _part = InspectorPart.paragraph);
        if (!widget.settings.inspector) widget.settings.inspector = true;
      },
      child: view,
    );
  }

  WLabelTone _statusTone() =>
      doc.message is ErrorMessage ||
          doc.message is OpenFailedMessage ||
          doc.kitStatus == KitStatus.failed
      ? WLabelTone.danger
      : WLabelTone.muted;

  String _statusText(AppLocalizations l10n) {
    if (doc.kitStatus == KitStatus.starting) return l10n.statusStarting;
    if (doc.kitStatus == KitStatus.failed) {
      final m = doc.message;
      return l10n.statusEngineFailed(m is ErrorMessage ? m.detail : '');
    }
    return switch (doc.message) {
      SavedMessage(:final path) => l10n.statusSaved(path),
      ErrorMessage(:final detail) => l10n.statusError(detail),
      OpenFailedMessage(:final path, :final detail) => l10n.statusOpenFailed(
        path.isEmpty ? l10n.untitled : File(path).uri.pathSegments.last,
        detail,
      ),
      PluginMessage(:final text) => l10n.statusPlugin(text),
      NoticeMessage(:final text) => text,
      null => switch (doc.docStatus) {
        DocStatus.opening => l10n.statusOpening,
        DocStatus.none || DocStatus.failed => l10n.statusNoDocument,
        DocStatus.open => doc.path ?? l10n.untitled,
      },
    };
  }
}
