import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../book/book.dart';
import '../../book/book_controller.dart';
import '../../commands/command_registry.dart';
import '../../commands/commands_view.dart';
import '../../document/document_controller.dart';
import '../../document/workspace.dart';
import '../../files/app_window.dart';
import '../../settings/settings.dart';
import '../organisms/document_view.dart';
import '../organisms/file_panel.dart';
import '../organisms/find_panel.dart';
import '../organisms/inspector.dart';
import '../organisms/comments_panel.dart';
import '../organisms/notes_panel.dart';
import '../organisms/preferences_view.dart';
import '../organisms/ribbon.dart';
import '../templates/editor_template.dart';
import '../tokens/tokens.dart';
import '../book_doc_labels.dart';
import 'editor/book_flows.dart';
import 'editor/editor_slots.dart';
import 'editor/panel_frame.dart';
import 'editor/slots_env.dart';
import 'editor/page_setup.dart';
import 'editor/view_flows.dart';
import 'editor/view_sync.dart';
import 'editor/document_flows.dart';
import 'editor/flow_delegates.dart';
import 'editor/flow_scope.dart';
import 'editor/layout_flows.dart';
import 'editor/page_keys.dart';
import 'editor/panels_controller.dart';
import 'editor/phone_flows.dart';
import 'editor/plan_flows.dart';
import 'editor/plugin_flows.dart';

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

class _EditorPageState extends State<EditorPage>
    with FlowDelegates
    implements PageActions {
  CommandRegistry? _commands;
  final _docFocus = FocusNode(debugLabel: 'documento');
  RibbonTab _tab = RibbonTab.home;
  final _findKey = GlobalKey<FindPanelState>();
  final _notesKey = GlobalKey<NotesPanelState>();
  final _commentsKey = GlobalKey<CommentsPanelState>();

  /// O estado dos painéis: o da esquerda, o localizar, o Arquivo e a cortiça.
  late final _panels = PanelsController(onLeftChanged: _onLeftChanged);
  InspectorPart _part = InspectorPart.text;
  DocumentController get doc => widget.workspace.doc;

  /// Um painel mudou: a página se refaz.
  void _rebuild() => setState(() {});

  @override
  void initState() {
    super.initState();
    widget.settings.addListener(_onSettings);
    _viewport.addListener(_sync.applyLayout);
    books.addListener(_onBook);
    _panels.addListener(_rebuild);
    // O Ctrl+clique num link (D-076): pergunta antes de abrir.
    doc.onLinkClicked = openLink;
    _phoneFlows.start();
  }

  // ------------------------- os fluxos de diálogo (a página só repassa) --

  late final _flowScope = FlowScope(
    context: () => context,
    mounted: () => mounted,
    focusDocument: _focusDocument,
  );

  void _focusDocument() => _docFocus.requestFocus();

  late final _documentFlows = DocumentFlows(
    workspace: widget.workspace,
    scope: _flowScope,
    documentName: _documentName,
    settings: widget.settings,
  );
  late final _layoutFlows = LayoutFlows(
    workspace: widget.workspace,
    scope: _flowScope,
    currentChapter: () => _currentChapter,
  );

  late final _viewFlows = ViewFlows(
    workspace: widget.workspace,
    settings: widget.settings,
    scope: _flowScope,
    panels: _panels,
    findKey: _findKey,
    commands: () => _commands!,
    backToDocument: _backToDocument,
  );

  /// O que as vagas leem da página (D-107): funções e controladores, nunca o
  /// `State`.
  late final _env = SlotsEnv(
    workspace: widget.workspace,
    settings: widget.settings,
    window: widget.window,
    scrollController: widget.scrollController,
    showMemory: widget.showMemory,
    panels: _panels,
    commands: () => _commands!,
    actions: this,
    bookFlows: _bookFlows,
    plan: _planFlows,
    docFocus: _docFocus,
    viewport: _viewport,
    findKey: _findKey,
    notesKey: _notesKey,
    commentsKey: _commentsKey,
    memoized: _memoized,
    afterCommand: _afterCommand,
    backToDocument: _backToDocument,
    closeFind: _viewFlows.closeFind,
    setLeft: _setLeft,
    openFromCork: _openFromCork,
    openFile: _openFile,
    tab: () => _tab,
    setTab: (tab) => setState(() => _tab = tab),
    part: () => _part,
    setPart: (p) => setState(() => _part = p),
    tabMenu: _viewFlows.tabMenu,
    windowTitle: _windowTitle,
  );
  late final _planFlows = PlanFlows(
    workspace: widget.workspace,
    scope: _flowScope,
    panels: _panels,
    backToDocument: _backToDocument,
  );
  late final _pluginFlows = PluginFlows(widget.workspace, _flowScope);
  late final _slots = EditorSlots(_env);
  late final _sync = ViewSync(
    doc: doc,
    settings: widget.settings,
    viewport: _viewport,
    scope: _flowScope,
  );

  @override
  bool get bookOpen => books.isOpen;

  @override
  DocumentFlows get documentFlows => _documentFlows;
  @override
  LayoutFlows get layoutFlows => _layoutFlows;

  BookController get books => widget.workspace.book;

  /// O livro abriu: o fichário aparece; fechou: some (D-071).
  String? _bookDir;
  void _onBook() {
    if (books.dir == _bookDir) return;
    _bookDir = books.dir;
    if (books.isOpen) {
      _panels.bookOpened();
    } else {
      _panels.bookClosed();
    }
  }

  @override
  bool get binderOpen => _panels.left == LeftPanel.binder;

  @override
  bool get corkboardOpen => _panels.corkboard && books.isOpen;

  @override
  void toggleCorkboard() {
    _panels.toggleCorkboard(bookOpen: books.isOpen);
    if (!_panels.corkboard) _backToDocument();
  }

  /// Abre o capítulo e volta da cortiça para a página.
  void _openFromCork(BookNode chapter) {
    widget.workspace.openChapter(chapter);
    _panels.closeCorkboard();
    WidgetsBinding.instance.addPostFrameCallback((_) => _backToDocument());
  }

  @override
  void toggleBinder() => _setLeft(binderOpen ? null : LeftPanel.binder);

  @override
  bool get notesOpen => _panels.left == LeftPanel.notes;

  @override
  void toggleNotes() => _setLeft(notesOpen ? null : LeftPanel.notes);

  @override
  bool get commentsOpen => _panels.left == LeftPanel.comments;

  @override
  void toggleComments() => _setLeft(commentsOpen ? null : LeftPanel.comments);

  /// Abre os comentários, se preciso, com o foco no campo do novo (D-088).
  @override
  void newComment() {
    if (!doc.canEdit) return;
    if (_panels.find != null) _viewFlows.closeFind();
    if (!commentsOpen) _setLeft(LeftPanel.comments);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _commentsKey.currentState?.focusNew(),
    );
  }

  @override
  bool get changesOpen => _panels.left == LeftPanel.changes;

  @override
  void toggleChanges() => _setLeft(changesOpen ? null : LeftPanel.changes);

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
      if (_panels.find != null) _viewFlows.closeFind();
      HardwareKeyboard.instance.addHandler(_readingEscape);
    } else {
      HardwareKeyboard.instance.removeHandler(_readingEscape);
    }
    doc.reading = reading;
    _backToDocument();
  }

  bool _readingEscape(KeyEvent e) {
    if (!isEscapePress(e) || !doc.reading) return false;
    HardwareKeyboard.instance.removeHandler(_readingEscape);
    doc.reading = false;
    _backToDocument();
    return true;
  }

  /// Abre as notas, se preciso, e cria uma nota nova nelas (D-082).
  @override
  void newNote() {
    if (!books.isOpen) return;
    if (_panels.find != null) _viewFlows.closeFind();
    if (!notesOpen) _setLeft(LeftPanel.notes);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _notesKey.currentState?.newNote(),
    );
  }

  /// O capítulo da tela, se é do livro.
  BookNode? get _currentChapter => _bookFlows.currentChapter;

  void _openBinder() {
    if (!binderOpen) _setLeft(LeftPanel.binder);
  }

  late final _phoneFlows = PhoneFlows(
    workspace: widget.workspace,
    scope: _flowScope,
  );

  late final _bookFlows = BookFlows(
    workspace: widget.workspace,
    scope: _flowScope,
    openBinder: _openBinder,
    backToDocument: _backToDocument,
  );

  @override
  void newBook() => unawaited(_bookFlows.newBook());
  @override
  void openBook() => unawaited(_bookFlows.openBook());
  @override
  void importManuscript() => unawaited(_bookFlows.importManuscript());
  @override
  void newChapter() => unawaited(_bookFlows.newChapter());
  @override
  void newPart() => _bookFlows.newPart();
  @override
  void newScene() => unawaited(_bookFlows.newScene());
  @override
  void convertScenes() => unawaited(_bookFlows.convertScenes());
  @override
  void splitChapter() => unawaited(_bookFlows.splitChapter());
  @override
  void joinChapter() => unawaited(_bookFlows.joinChapter());
  @override
  void takeSnapshot() => unawaited(_bookFlows.takeSnapshot());
  @override
  void showSnapshots() => unawaited(_bookFlows.showSnapshots());
  @override
  void showGoals() => _bookFlows.showGoals();
  @override
  void compileBook() => _bookFlows.compileBook();
  @override
  void takeToPhone() => _bookFlows.takeToPhone();

  /// Os atalhos escolhidos que o registro já recebeu (D-093).
  Map<String, String>? _appliedShortcuts;

  void _onSettings() {
    _commands?.scheme = widget.settings.shortcuts;
    if (!identical(_appliedShortcuts, widget.settings.customShortcuts)) {
      _appliedShortcuts = widget.settings.customShortcuts;
      _commands?.overrides = customShortcutsOf(widget.settings);
    }
    _sync.syncAccessibility();
    _sync.syncTypewriterSound();
    _sync.applyLayout();
    if (mounted) setState(() {});
  }

  // ------------------------------------------------- EditorViewActions --

  @override
  bool get inspectorOpen => widget.settings.inspector;

  @override
  bool get revealOpen => _panels.reveal && widget.settings.inspector;

  @override
  void openFind({required bool replace}) =>
      _viewFlows.openFind(replace: replace);

  @override
  void openPalette() => _viewFlows.openPalette();

  @override
  void toggleInspector() => widget.settings.inspector = !inspectorOpen;

  @override
  void showInspectorPart(String part) {
    setState(() => _part = InspectorPart.values.byName(part));
    widget.settings.inspector = true;
  }

  @override
  String get inspectorPart => shownInspectorPart(_part, doc).name;

  @override
  void toggleReveal() {
    _panels.toggleReveal();
    final s = widget.settings;
    if (_panels.reveal && !s.inspector) s.inspector = true;
  }

  @override
  void insertImage() => unawaited(_viewFlows.insertImage());

  @override
  void insertTable() => unawaited(_viewFlows.insertTable());

  @override
  void newStyle() => unawaited(_viewFlows.newStyle());

  @override
  void manageStyles() => unawaited(_viewFlows.manageStyles());

  @override
  void openFilePanel() => _openFile(null);

  @override
  void managePlugins() =>
      _openFile(FileSection.preferences, PreferencesSection.plugins);

  void _openFile(
    FileSection? section, [
    PreferencesSection preferences = PreferencesSection.general,
  ]) {
    _panels.openFile(section, preferences);
    // O onRan das barras vem logo depois do comando, antes do quadro: quem
    // abriu por um atalho não deixa a marca para o próximo clique.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _panels.settleFileOpen(),
    );
  }

  @override
  bool get outlineOpen => _panels.left == LeftPanel.outline;

  @override
  void toggleOutline() => _setLeft(outlineOpen ? null : LeftPanel.outline);

  /// Abre um painel da esquerda. A Estrutura aberta pede ao controlador que
  /// refaça a cópia nas pausas da digitação (D-047).
  void _setLeft(LeftPanel? p) => _panels.setLeft(p);

  void _onLeftChanged(LeftPanel? p) {
    // O fichário também: as cenas do capítulo da tela vêm da cópia (D-079).
    doc.liveOutline = p == LeftPanel.outline || p == LeftPanel.binder;
    // A lista das alterações só é pedida com o painel aberto (D-089).
    doc.liveChanges = p == LeftPanel.changes;
  }

  @override
  bool get stylesPanelOpen => _panels.left == LeftPanel.styles;

  @override
  void toggleStylesPanel() =>
      _setLeft(stylesPanelOpen ? null : LeftPanel.styles);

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
    if (!isEscapePress(e) || !widget.settings.zen) return false;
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
  void zoomToFit({required bool page}) => _sync.zoomToFit(page: page);

  /// Onde a página está na tela, para as réguas (D-046).
  final _viewport = ValueNotifier<DocViewport?>(null);

  @override
  bool get ribbonCollapsed => widget.settings.ribbonCollapsed;

  @override
  void toggleRibbon() =>
      widget.settings.ribbonCollapsed = !widget.settings.ribbonCollapsed;

  @override
  void about() => _viewFlows.about();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync.syncAccessibility();
    _sync.syncTypewriterSound();
    final l10n = AppLocalizations.of(context);
    // Os rótulos dos comandos vêm da l10n, que só existe com o contexto.
    if (_commands == null) {
      _appliedShortcuts = widget.settings.customShortcuts;
      _commands = buildCommandRegistry(
        workspace: widget.workspace,
        settings: widget.settings,
        view: this,
        plan: _planFlows,
        l10n: l10n,
      );
      _pluginFlows.attach(_commands!);
    }
    applyWorkspaceLabels(
      widget.workspace,
      l10n,
      context: () => context,
      documentName: _documentName,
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
    _phoneFlows.dispose();
    _sync.releaseSound();
    widget.settings.removeListener(_onSettings);
    books.removeListener(_onBook);
    if (widget.workspace.onUnsaved != null) widget.workspace.onUnsaved = null;
    widget.workspace.onForeignFormat = null;
    widget.workspace.onRenameUnsaved = null;
    _pluginFlows.dispose();
    _commands?.dispose();
    _docFocus.dispose();
    HardwareKeyboard.instance.removeHandler(_zenEscape);
    HardwareKeyboard.instance.removeHandler(_readingEscape);
    _viewport.removeListener(_sync.applyLayout);
    _viewport.dispose();
    _panels.dispose();
    super.dispose();
  }

  String _documentName(AppLocalizations l10n) {
    if (doc.recovered case final r?) {
      return l10n.recoveredName(r.name ?? l10n.untitled);
    }
    final p = doc.path;
    // Também um rascunho, uma referência ou uma nota (D-113, a classe 1).
    if (bookDocTitle(l10n, books.docAt(p)) case final title?) {
      return l10n.bookChapterName(books.book!.title, title);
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

  /// O que as barras e os menus fazem depois de rodar um comando: o foco volta
  /// ao documento e o painel Arquivo fecha, a não ser que o comando o tenha
  /// aberto agora.
  void _afterCommand() {
    // Um comando que abriu o painel Arquivo ("Recentes e preferências…") o
    // deixa aberto: o `onRan` das barras não o fecha logo depois.
    if (_panels.fileJustOpened) {
      _panels.settleFileOpen();
      return;
    }
    _backToDocument();
  }

  void _backToDocument() {
    _panels.closeFile();
    if (_docFocus.context != null) _docFocus.requestFocus();
  }

  /// Os atalhos valem com o foco em qualquer lugar da tela (na faixa, no
  /// painel Arquivo). Com o foco no documento, ele mesmo os trata antes.
  KeyEventResult _onPageKey(FocusNode node, KeyEvent event) {
    // Ocupado (D-066): as teclas param, também os atalhos.
    // Num trabalho quieto (D-145), o que se digita segue para quem tem o foco.
    if (doc.holdsInput) return KeyEventResult.ignored;
    if (doc.busy != null) return KeyEventResult.handled;
    if (_fieldKeeps(event)) return KeyEventResult.ignored;
    final command = _commands!.match(event, HardwareKeyboard.instance);
    if (command == null) return KeyEventResult.ignored;
    _commands!.run(command.id);
    return KeyEventResult.handled;
  }

  /// Com o foco num campo de texto, as teclas de editar são do campo (D-082).
  bool _fieldKeeps(KeyEvent event) {
    final k = HardwareKeyboard.instance;
    return fieldKeepsKey(
      event.logicalKey,
      inTextField:
          FocusManager.instance.primaryFocus?.context
              ?.findAncestorWidgetOfExactType<EditableText>() !=
          null,
      ctrlOrMeta: k.isControlPressed || k.isMetaPressed,
      alt: k.isAltPressed,
    );
  }

  @override
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final commands = _commands!;
    return Focus(
      onKeyEvent: _onPageKey,
      child: ListenableBuilder(
        listenable: Listenable.merge([doc, commands, books]),
        builder: (context, _) {
          widget.window?.setTitle(_windowTitle(l10n));
          if (widget.settings.zen && doc.isOpen && !doc.documentSize.isEmpty) {
            return _slots.screens.zenView(context, l10n);
          }
          if (doc.reading && doc.isOpen) {
            return _slots.screens.readingView(context, l10n);
          }
          final key = _memoKey(context);
          // A barra de status e a Estrutura leem também a página e as palavras.
          final statusKey = (key, doc.statusRevision);
          final frame = PanelFrame.of(context, _env);
          return EditorTemplate(
            busy: doc.busy != null,
            quiet: doc.holdsInput,
            top: _slots.top(context, l10n, frame, key),
            rail: _slots.rail(l10n, frame, key),
            leftPanel: frame.sized(
              _env,
              l10n,
              frame.leftId,
              _slots.left.panel(l10n, statusKey),
            ),
            sidePanel: frame.sized(
              _env,
              l10n,
              frame.rightId,
              _slots.side(l10n, frame, key),
            ),
            rightRail: _slots.rightRail(l10n, frame, key),
            banner: _slots.banner(l10n),
            body: _slots.body(context, l10n),
            statusBar: _slots.status.statusBar(context, statusKey),
          );
        },
      ),
    );
  }

  /// Tudo o que a faixa e o painel leem e não vem do motor (D-037). Um campo
  /// novo que eles leiam entra aqui, ou o widget fica velho.
  Object _memoKey(BuildContext context) => (
    doc.stateRevision,
    _commands!.revision, // os comandos dos plugins entram e saem
    books.revision, // o fichário e o título do capítulo
    widget.settings.shortcuts,
    QuillTokens.of(context).id, // o tema aplicado (as preferências mudam antes)
    // As marcas do menu Tema: a escolha muda sem mudar o aplicado.
    widget.settings.themeFamily,
    widget.settings.themeMode,
    _tab,
    _panels.viewKey,
    _part,
    widget.settings.inspector, // o trilho da direita marca a seção aberta
    widget.settings.ribbonCollapsed,
    widget.settings.recentFonts,
    widget.settings.pageLayout,
    widget.settings.ruler, // as caixas da aba Exibir
    widget.settings.statusBar,
    widget.settings.quickAccess,
    widget.settings.customShortcuts, // as dicas dos botões
  );
}
