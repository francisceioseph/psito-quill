// O fichário (Fase 3, Etapa 1, D-071): a árvore do livro, à esquerda.
//
// Partes e capítulos numa lista só, recuada pela parte, que monta só as
// linhas visíveis (um livro tem dezenas de capítulos). O clique abre o
// capítulo numa aba; arrastar reordena; pelo teclado, as setas andam,
// Alt+setas movem, Enter abre, F2 renomeia e Delete manda para a lixeira.
// Embaixo, o item escolhido: o status, o rótulo e a sinopse.
//
// As cenas (D-079) aparecem embaixo do capítulo: as do capítulo da tela vêm
// da cópia dele (ao vivo, abertas), e as dos outros, do `livro.json`
// (fechadas; a seta ou a tecla → abre). O clique leva à cena.
//
// Uma parte se recolhe (D-156): a seta, Enter, → e ←. Fechada, ela mostra as
// palavras dela; ir a um capítulo de dentro a abre.
//
// O painel é memoizado pela `revision` do livro (D-037): ele só se refaz
// quando o livro muda, nunca a cada tecla no capítulo.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../book/beats.dart';
import '../../book/book.dart';
import '../../book/book_controller.dart';
import '../../document/outline.dart';
import '../atoms/w_button.dart';
import '../atoms/w_color_swatch.dart';
import '../atoms/w_label.dart';
import '../atoms/w_segmented.dart';
import '../atoms/w_text_field.dart';
import '../molecules/side_panel.dart';
import 'binder_section.dart';
import '../tokens/tokens.dart';
import '../molecules/w_dialog.dart';

/// Os nomes dos rótulos, na ordem dos `labels` do tema.
List<String> labelNames(AppLocalizations l10n) => [
  l10n.labelRed,
  l10n.labelOrange,
  l10n.labelGreen,
  l10n.labelBlue,
  l10n.labelPurple,
];

String chapterStatusLabel(AppLocalizations l10n, ChapterStatus s) =>
    switch (s) {
      ChapterStatus.draft => l10n.chapterStatusDraft,
      ChapterStatus.revision => l10n.chapterStatusRevision,
      ChapterStatus.done => l10n.chapterStatusDone,
    };

/// Uma linha do fichário: o nó, a parte em que está e, numa linha de cena,
/// o número dela (de 0) no capítulo [node].
typedef BinderRow = ({BookNode node, BookNode? part, int? scene});

/// A árvore como lista, na ordem do livro. [scenesOf] diz quantas cenas
/// mostrar embaixo de cada capítulo (0: fechado); [closed], se uma parte está
/// recolhida (os capítulos dela não viram linha).
List<BinderRow> binderRows(
  Book book, {
  int Function(BookNode chapter)? scenesOf,
  bool Function(BookNode part)? closed,
}) {
  final rows = <BinderRow>[];
  void chapter(BookNode c, BookNode? part) {
    rows.add((node: c, part: part, scene: null));
    final n = scenesOf?.call(c) ?? 0;
    for (var i = 0; i < n; i++) {
      rows.add((node: c, part: part, scene: i));
    }
  }

  for (final n in book.nodes) {
    if (n.isPart) {
      rows.add((node: n, part: null, scene: null));
      if (closed?.call(n) ?? false) continue;
      for (final c in n.children) {
        chapter(c, n);
      }
    } else {
      chapter(n, null);
    }
  }
  return rows;
}

/// Onde cai o item [from] solto na posição [to] da lista (a do
/// `ReorderableListView`, contada antes de tirar o item): a parte (null, o
/// primeiro nível) e o índice nela, também contado antes de tirar o item
/// (como o `BookController.move`). Um capítulo solto logo abaixo de uma
/// parte entra nela (no fim, se ela está recolhida, por [closed]); uma parte
/// vai sempre para o primeiro nível.
({String? partId, int index}) binderDrop(
  Book book,
  List<BinderRow> rows,
  int from,
  int to, {
  bool Function(BookNode part)? closed,
}) {
  final moving = rows[from].node;
  // As cenas do capítulo que se move vão com ele; as de outro contam como
  // o capítulo delas.
  bool skip(int i) =>
      i == from ||
      rows[i].node == moving ||
      (moving.isPart && rows[i].part == moving);
  // A linha logo acima de onde o item cai, sem ele (nem os filhos dele).
  BinderRow? above;
  for (var i = to - 1; i >= 0; i--) {
    if (i < rows.length && !skip(i)) {
      above = rows[i];
      break;
    }
  }
  if (above == null) return (partId: null, index: 0);
  if (moving.isPart) {
    return (
      partId: null,
      index: book.nodes.indexOf(above.part ?? above.node) + 1,
    );
  }
  if (above.node.isPart) {
    final folded = closed?.call(above.node) ?? false;
    return (
      partId: above.node.id,
      index: folded ? above.node.children.length : 0,
    );
  }
  if (above.part != null) {
    return (
      partId: above.part!.id,
      index: above.part!.children.indexOf(above.node) + 1,
    );
  }
  return (partId: null, index: book.nodes.indexOf(above.node) + 1);
}

class BinderPanel extends StatefulWidget {
  const BinderPanel({
    super.key,
    required this.books,
    required this.currentPath,
    required this.onOpen,
    required this.onOpenScene,
    this.scenes = const [],
    this.currentComments = 0,
    required this.onNewChapter,
    required this.onNewPart,
    required this.onRename,
    required this.onRemove,
    this.onSnapshots,
    this.onCorkboard,
    this.onDemote,
    this.sections = const [],
    this.closed,
    this.onClosedChanged,
    required this.onClose,
    required this.closeLabel,
  });

  /// "Mover para rascunhos" (D-113), pelo menu do capítulo.
  final ValueChanged<BookNode>? onDemote;

  /// As seções embaixo do manuscrito (D-113, D-116): os rascunhos, a
  /// referência, as notas e as versões antigas (`BinderSections`).
  final List<BinderSection> sections;

  /// O que está fechado ao montar, do `Settings`: as seções (os ids de
  /// `BinderSectionIds`) e as partes recolhidas (os ids delas, D-156). Depois, o painel guarda as dele e avisa cada troca.
  /// Uma pergunta, não o valor: a página memoiza este widget, e o painel que
  /// fecha e reabre leria o de antes.
  final Set<String> Function()? closed;
  final ValueChanged<Set<String>>? onClosedChanged;

  final BookController books;

  /// Renomear e apagar passam pelo Workspace (D-100), nunca pelo [books]
  /// direto: o capítulo pode estar aberto numa aba, e o arquivo dele muda.
  /// O [onRemove] devolve false se a pessoa cancelou a pergunta da aba.
  final void Function(String id, String title) onRename;
  final Future<bool> Function(String id) onRemove;

  /// O arquivo do documento da tela (o capítulo marcado).
  final String? currentPath;
  final ValueChanged<BookNode> onOpen;

  /// O clique numa cena: o capítulo e o número dela.
  final void Function(BookNode chapter, int scene) onOpenScene;

  /// As cenas do capítulo da tela, da cópia dele (ao vivo).
  final List<SceneEntry> scenes;

  /// Os comentários abertos do capítulo da tela, pelo motor (D-088); os
  /// outros vêm do `livro.json`.
  final int currentComments;
  final VoidCallback onNewChapter, onNewPart, onClose;

  /// Os instantâneos do capítulo (D-081), pelo menu do item.
  final ValueChanged<BookNode>? onSnapshots;

  /// Abre a cortiça (D-084).
  final VoidCallback? onCorkboard;
  final String closeLabel;

  @override
  State<BinderPanel> createState() => _BinderPanelState();
}

class _BinderPanelState extends State<BinderPanel> {
  String? _selected;
  String? _renaming;
  final _renameText = TextEditingController();
  final _synopsis = TextEditingController();
  late final _synopsisFocus = FocusNode(debugLabel: 'sinopse')
    ..addListener(() => setState(() {}));
  String? _synopsisFor;
  Timer? _synopsisSave;

  BookController get books => widget.books;

  /// As seções fechadas da sanfona (D-116) e as partes recolhidas: do painel, para abrir e fechar
  /// sem passar pelo memo da página.
  late final Set<String> _closed = {...?widget.closed?.call()};

  bool _open(String id) => !_closed.contains(id);

  void _toggleSection(String id) {
    setState(() => _closed.contains(id) ? _closed.remove(id) : _closed.add(id));
    id == BinderSectionIds.manuscript
        ? _revealCurrent()
        : _keepSelectedInView();
    widget.onClosedChanged?.call({..._closed});
  }

  /// A árvore ficou mais baixa: o item escolhido segue à vista, inteiro.
  void _keepSelectedInView() =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final n = _selected == null ? null : books.book?.find(_selected!)?.$1;
        if (mounted && n != null) _reveal(n);
      });

  bool _folded(BookNode n) => n.isPart && _closed.contains(n.id);

  void _foldParts(Iterable<BookNode> parts, {required bool fold}) {
    final ids = [for (final p in parts) p.id];
    // O item escolhido não fica escondido: a escolha passa para a parte.
    final part = _selected == null ? null : books.book?.parentOf(_selected!);
    if (fold && part != null && ids.contains(part.id)) _select(part);
    setState(() => fold ? _closed.addAll(ids) : _closed.removeAll(ids));
    widget.onClosedChanged?.call({..._closed});
  }

  void _togglePart(BookNode part) => _foldParts([part], fold: !_folded(part));

  /// Abre a parte em que está o capítulo [id], se ela está recolhida.
  void _unfoldAround(String id) {
    final part = books.book?.parentOf(id);
    if (part != null && _folded(part)) _foldParts([part], fold: false);
  }

  /// Os capítulos com as cenas trocadas (abertas ou fechadas) por quem usa:
  /// o da tela começa aberto, os outros fechados.
  final _toggled = <String>{};

  bool _isCurrent(BookNode c) =>
      !c.isPart && books.pathOf(c) == widget.currentPath;

  /// Os rótulos das cenas de [c]: as da cópia, no capítulo da tela.
  List<String> _sceneLabels(BookNode c) =>
      _isCurrent(c) ? [for (final s in widget.scenes) s.label] : c.scenes;

  bool _expanded(BookNode c) => _toggled.contains(c.id) != _isCurrent(c);

  void _toggle(BookNode c) => setState(
    () => _toggled.contains(c.id) ? _toggled.remove(c.id) : _toggled.add(c.id),
  );

  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _revealCurrent();
  }

  @override
  void didUpdateWidget(BinderPanel old) {
    super.didUpdateWidget(old);
    if (old.currentPath != widget.currentPath) _revealCurrent(unfold: true);
  }

  /// Rola a árvore até o capítulo da tela, se ele não está à vista (D-119).
  /// Só quando a tela muda de documento: a rolagem de quem procura outro
  /// capítulo não é desfeita.
  /// Com [unfold], a parte recolhida em que ele está se abre (depois do
  /// quadro: gravar a preferência avisa a página).
  void _revealCurrent({bool unfold = false}) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final book = books.book;
        if (!mounted || book == null) return;
        final current = book.chapters.where(_isCurrent).firstOrNull;
        if (current == null) return;
        final part = book.parentOf(current.id);
        if (unfold && part != null && _folded(part)) {
          _unfoldAround(current.id);
          // A lista só cresce no próximo quadro.
          return _revealCurrent();
        }
        _reveal(current);
      });

  void _reveal(BookNode node) {
    final book = books.book;
    if (book == null || !_scroll.hasClients) return;
    final i = _rowsOf(book)
        .indexWhere((r) => r.scene == null && r.node.id == node.id);
    if (i < 0) return;
    final row = binderRowExtent(QuillTokens.of(context));
    final p = _scroll.position;
    final top = i * row;
    if (top >= p.pixels && top + row <= p.pixels + p.viewportDimension) {
      return;
    }
    // No meio: os vizinhos também aparecem.
    _scroll.jumpTo(
      (top + row / 2 - p.viewportDimension / 2).clamp(
        p.minScrollExtent,
        p.maxScrollExtent,
      ),
    );
  }

  /// Leva o foco à linha de [n], que pode estar fora da vista.
  void _focusRow(BookNode n) {
    _reveal(n);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _focusOf(n.id)?.requestFocus(),
    );
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  List<BinderRow> _rowsOf(Book book) => binderRows(
    book,
    scenesOf: (c) => _expanded(c) ? _sceneLabels(c).length : 0,
    closed: _folded,
  );

  @override
  void dispose() {
    _scroll.dispose();
    _flushSynopsis();
    for (final f in _focusNodes.values) {
      f.dispose();
    }
    _renameText.dispose();
    _synopsis.dispose();
    _synopsisFocus.dispose();
    super.dispose();
  }

  void _flushSynopsis() {
    _synopsisSave?.cancel();
    _synopsisSave = null;
    final id = _synopsisFor;
    if (id != null) books.setSynopsis(id, _synopsis.text);
  }

  void _select(BookNode n) {
    if (_selected == n.id) return;
    _flushSynopsis();
    // A primeira escolha traz os detalhes, que tiram altura da árvore.
    if (_selected == null) _keepSelectedInView();
    setState(() => _selected = n.id);
  }

  void _activate(BookNode n) {
    _select(n);
    if (!n.isPart) widget.onOpen(n);
  }

  void _startRename(BookNode n) {
    _renameText.text = n.title;
    _renameText.selection = TextSelection(
      baseOffset: 0,
      extentOffset: n.title.length,
    );
    setState(() {
      _selected = n.id;
      _renaming = n.id;
    });
  }

  void _endRename({required bool keep}) {
    final id = _renaming;
    if (id == null) return;
    if (keep) widget.onRename(id, _renameText.text);
    setState(() => _renaming = null);
  }

  Future<void> _remove(BookNode n) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showWDialog<bool>(
      context,
      builder: (context) => WDialog(
        title: l10n.binderDeleteTitle,
        content: Text(
          n.isPart
              ? l10n.binderDeletePart(n.title)
              : l10n.binderDeleteChapter(n.title),
        ),
        actions: [
          WDialogAction(l10n.dialogCancel, () => Navigator.pop(context, false)),
          WDialogAction(
            l10n.binderDelete,
            () => Navigator.pop(context, true),
            kind: WDialogActionKind.danger,
          ),
        ],
      ),
    );
    if (ok != true || !await widget.onRemove(n.id)) return;
    if (_selected == n.id) _selected = null;
    // A parte que saiu do livro não fica na preferência.
    if (_closed.remove(n.id)) widget.onClosedChanged?.call({..._closed});
  }

  Future<void> _menu(BookNode n, Offset at) async {
    final l10n = AppLocalizations.of(context);
    _select(n);
    final box = Overlay.of(context).context.findRenderObject() as RenderBox;
    final choice = await showMenu<String>(
      context: context,
      popUpAnimationStyle: QuillTokens.of(context).popupAnimation,
      position: RelativeRect.fromRect(
        at & const Size(1, 1),
        Offset.zero & box.size,
      ),
      items: [
        if (!n.isPart)
          PopupMenuItem(value: 'open', child: Text(l10n.binderOpen)),
        if (n.isPart) ...[
          PopupMenuItem(value: 'fold', child: Text(l10n.binderFoldAll)),
          PopupMenuItem(value: 'unfold', child: Text(l10n.binderUnfoldAll)),
        ],
        PopupMenuItem(value: 'rename', child: Text(l10n.binderRename)),
        if (!n.isPart && widget.onSnapshots != null)
          PopupMenuItem(value: 'snapshots', child: Text(l10n.binderSnapshots)),
        if (!n.isPart && widget.onDemote != null)
          PopupMenuItem(value: 'demote', child: Text(l10n.binderDemote)),
        PopupMenuItem(value: 'delete', child: Text(l10n.binderDelete)),
      ],
    );
    switch (choice) {
      case 'open':
        widget.onOpen(n);
      case 'fold' || 'unfold':
        _foldParts(
          books.book!.nodes.where((p) => p.isPart),
          fold: choice == 'fold',
        );
      case 'rename':
        _startRename(n);
      case 'snapshots':
        widget.onSnapshots?.call(n);
      case 'demote':
        widget.onDemote?.call(n);
      case 'delete':
        await _remove(n);
    }
  }

  KeyEventResult _onSceneKey(
    BookNode n,
    int scene,
    FocusNode node,
    KeyEvent e,
  ) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = e.logicalKey;
    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown) {
      node.focusInDirection(
        key == LogicalKeyboardKey.arrowUp
            ? TraversalDirection.up
            : TraversalDirection.down,
      );
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      widget.onOpenScene(n, scene);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      // Volta ao capítulo, e fecha as cenas.
      _toggle(n);
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _focusOf(n.id)?.requestFocus(),
      );
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult _onRowKey(BookNode n, FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (_renaming == n.id) return KeyEventResult.ignored;
    final alt = HardwareKeyboard.instance.isAltPressed;
    final key = e.logicalKey;
    if (!alt &&
        (key == LogicalKeyboardKey.arrowRight ||
            key == LogicalKeyboardKey.arrowLeft)) {
      final open = key == LogicalKeyboardKey.arrowRight;
      if (n.isPart) {
        if (_folded(n) == open) _togglePart(n);
      } else if (_sceneLabels(n).isNotEmpty && _expanded(n) != open) {
        _toggle(n);
      } else if (!open) {
        // Sem o que fechar, ← sobe para a parte, como em toda árvore.
        final part = books.book?.parentOf(n.id);
        if (part != null) _focusRow(part);
      }
      return KeyEventResult.handled;
    }
    if (alt &&
        (key == LogicalKeyboardKey.arrowUp ||
            key == LogicalKeyboardKey.arrowDown)) {
      books.nudge(n.id, up: key == LogicalKeyboardKey.arrowUp);
      // Caiu numa parte recolhida: ela abre, ou a linha sumiria da mão.
      _unfoldAround(n.id);
      // A linha muda de lugar: o foco vai com ela no próximo quadro.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _focusOf(n.id)?.requestFocus(),
      );
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown) {
      node.focusInDirection(
        key == LogicalKeyboardKey.arrowUp
            ? TraversalDirection.up
            : TraversalDirection.down,
      );
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      n.isPart ? _togglePart(n) : _activate(n);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.f2) {
      _startRename(n);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.delete) {
      unawaited(_remove(n));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.contextMenu ||
        (key == LogicalKeyboardKey.f10 &&
            HardwareKeyboard.instance.isShiftPressed)) {
      final box = node.context?.findRenderObject() as RenderBox?;
      unawaited(
        _menu(
          n,
          box == null
              ? Offset.zero
              : box.localToGlobal(box.size.centerLeft(Offset.zero)),
        ),
      );
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  final _focusNodes = <String, FocusNode>{};
  static String _rowId(BinderRow r) =>
      r.scene == null ? r.node.id : '${r.node.id}#${r.scene}';
  FocusNode? _focusOf(String id) => _focusNodes[id];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final book = books.book;
    if (book == null) return const SizedBox.shrink();
    final rows = _rowsOf(book);
    // Os nós de foco só das linhas que existem.
    final ids = {for (final r in rows) _rowId(r)};
    _focusNodes.removeWhere((id, f) {
      if (ids.contains(id)) return false;
      f.dispose();
      return true;
    });
    final selected = _selected == null ? null : book.find(_selected!)?.$1;
    if (selected?.id != _synopsisFor) {
      _synopsisFor = selected?.id;
      _synopsis.text = selected?.synopsis ?? '';
    }
    return SidePanel(
      title: book.title.isEmpty ? l10n.binderTitle : book.title,
      closeLabel: widget.closeLabel,
      onClose: widget.onClose,
      side: AxisDirection.left,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WLabel(l10n.binderWords(book.words), role: WLabelRole.meta),
          _manuscriptHeader(l10n, _open(BinderSectionIds.manuscript)),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => _accordion(l10n, book, rows, box),
            ),
          ),
          if (selected != null) ...[
            BinderSectionHeader(
              title: l10n.binderDetails,
              open: _open(BinderSectionIds.details),
              onToggle: () => _toggleSection(BinderSectionIds.details),
            ),
            if (_open(BinderSectionIds.details)) _details(context, selected),
          ],
        ],
      ),
    );
  }

  /// O manuscrito e as seções de baixo, na altura [box] (D-116). Com o
  /// manuscrito aberto, as seções de baixo juntas pedem a altura delas e
  /// levam o que o manuscrito não usa, ou ao menos 40 %; o resto é do
  /// manuscrito, que rola sozinho, e as de baixo rolam juntas se faltar
  /// lugar. Fechado, as seções sobem e rolam juntas.
  Widget _accordion(
    AppLocalizations l10n,
    Book book,
    List<BinderRow> rows,
    BoxConstraints box,
  ) {
    final t = QuillTokens.of(context);
    final h = box.maxHeight;
    final row = binderRowExtent(t);
    final manuscript = _open(BinderSectionIds.manuscript);
    final open = [
      for (final s in widget.sections)
        if (_open(s.id)) s,
    ];
    final headers = widget.sections.length * binderHeaderExtent(t);
    final tree = math.max(rows.length, 1) * row;
    final room = math.max(h * 0.4, h - tree);
    final bodies = manuscript
        ? binderSectionHeights(
            [for (final s in open) s.rows * row],
            room - headers,
            least: 2 * row,
          )
        : null;
    final natural = manuscript
        ? headers + bodies!.fold(0.0, (a, b) => a + b)
        : 0.0;
    final lower = _scrolling(
      manuscript ? math.min(natural, room) : h,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final s in widget.sections) ...[
            BinderSectionHeader(
              title: s.title,
              hint: s.hint,
              count: s.count,
              open: _open(s.id),
              onToggle: () => _toggleSection(s.id),
              actions: s.actions,
            ),
            if (_open(s.id))
              bodies == null
                  ? s.body
                  : SizedBox(
                      height: bodies[open.indexOf(s)],
                      child: _scrolling(bodies[open.indexOf(s)], s.body),
                    ),
          ],
        ],
      ),
    );
    if (!manuscript) return lower;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _tree(l10n, book, rows),
        SizedBox(height: math.min(natural, room), child: lower),
      ],
    );
  }

  /// Uma rolagem que ocupa ao menos [height]: o `WScrollbar` põe o que rola
  /// numa `Row`, que centra o filho mais baixo que o espaço (o buraco no
  /// meio do painel com o Manuscrito fechado).
  Widget _scrolling(double height, Widget child) => SingleChildScrollView(
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: child,
    ),
  );

  Widget _manuscriptHeader(AppLocalizations l10n, bool open) =>
      BinderSectionHeader(
        title: l10n.binderManuscript,
        first: true,
        open: open,
        onToggle: () => _toggleSection(BinderSectionIds.manuscript),
        actions: [
          WButton(
            icon: Symbols.note_add_rounded,
            label: l10n.commandNewChapter,
            onPressed: widget.onNewChapter,
          ),
          WButton(
            icon: Symbols.create_new_folder_rounded,
            label: l10n.commandNewPart,
            onPressed: widget.onNewPart,
          ),
          if (widget.onCorkboard != null)
            WButton(
              icon: Symbols.dashboard_rounded,
              label: l10n.commandCorkboard,
              onPressed: widget.onCorkboard,
            ),
        ],
      );

  /// A árvore do manuscrito, com a altura que sobra.
  Widget _tree(AppLocalizations l10n, Book book, List<BinderRow> rows) {
    final t = QuillTokens.of(context);
    return Expanded(
      child: rows.isEmpty
          ? WLabel(l10n.binderEmpty, tone: WLabelTone.muted, maxLines: 3)
          : Semantics(
              container: true,
              label: l10n.binderTitle,
              child: ReorderableListView.builder(
                scrollController: _scroll,
                buildDefaultDragHandles: false,
                itemCount: rows.length,
                itemExtent: t.density.control + t.space.xs,
                // O índice novo já desconta o item tirado; o binderDrop
                // conta antes de tirar.
                onReorderItem: (from, after) {
                  if (rows[from].scene != null) return;
                  final drop = binderDrop(
                    book,
                    rows,
                    from,
                    after >= from ? after + 1 : after,
                    closed: _folded,
                  );
                  books.move(
                    rows[from].node.id,
                    partId: drop.partId,
                    index: drop.index,
                  );
                },
                itemBuilder: (context, i) {
                  final r = rows[i];
                  final n = r.node;
                  if (r.scene case final scene?) {
                    final labels = _sceneLabels(n);
                    return _SceneRowView(
                      key: ValueKey(_rowId(r)),
                      number: scene + 1,
                      label: scene < labels.length ? labels[scene] : '',
                      inPart: r.part != null,
                      focusNode: _focusNodes.putIfAbsent(
                        _rowId(r),
                        () => FocusNode(debugLabel: 'cena ${_rowId(r)}'),
                      ),
                      onTap: () => widget.onOpenScene(n, scene),
                      onKey: (node, e) => _onSceneKey(n, scene, node, e),
                    );
                  }
                  final sceneCount = n.isPart ? 0 : _sceneLabels(n).length;
                  return ReorderableDragStartListener(
                    key: ValueKey(n.id),
                    index: i,
                    child: _BinderRowView(
                      node: n,
                      inPart: r.part != null,
                      // A parte recolhida marca o capítulo da tela por ele.
                      open: _folded(n)
                          ? n.children.any(_isCurrent)
                          : _isCurrent(n),
                      folded: _folded(n),
                      selected: n.id == _selected,
                      focusNode: _focusNodes.putIfAbsent(
                        n.id,
                        () => FocusNode(debugLabel: 'fichário ${n.id}'),
                      ),
                      renaming: n.id == _renaming ? _renameText : null,
                      onTap: () => _activate(n),
                      onFocus: () => _select(n),
                      onMenu: (at) => unawaited(_menu(n, at)),
                      onKey: (node, e) => _onRowKey(n, node, e),
                      onRenamed: (keep) => _endRename(keep: keep),
                      scenes: sceneCount,
                      comments: n.isPart
                          ? 0
                          : (_isCurrent(n)
                                ? widget.currentComments
                                : n.comments),
                      expanded: sceneCount > 0 && _expanded(n),
                      onToggle: () => n.isPart ? _togglePart(n) : _toggle(n),
                    ),
                  );
                },
              ),
            ),
    );
  }

  /// O status, o rótulo e a sinopse, sem um título para cada um: a altura é
  /// da árvore (D-167). A sinopse só cresce enquanto se escreve nela.
  Widget _details(BuildContext context, BookNode n) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final names = labelNames(l10n);
    final labels = t.colors.labels;
    return Padding(
      padding: EdgeInsets.only(top: t.space.xs, bottom: t.space.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!n.isPart) ...[
            WSegmented<ChapterStatus>(
              label: l10n.binderStatus,
              expanded: true,
              segments: [
                for (final s in ChapterStatus.values)
                  WSegment(s, chapterStatusLabel(l10n, s)),
              ],
              selected: n.status,
              onChanged: (s) => books.setStatus(n.id, s),
            ),
            SizedBox(height: t.space.sm),
          ],
          Wrap(
            spacing: t.space.xs,
            runSpacing: t.space.xs,
            children: [
              WColorSwatch(
                rgb: null,
                label: l10n.labelNone,
                selected: n.label == null,
                onPressed: () => books.setLabel(n.id, null),
              ),
              for (var i = 0; i < labels.length && i < names.length; i++)
                WColorSwatch(
                  rgb: labels[i].toARGB32() & 0xFFFFFF,
                  label: names[i],
                  selected: n.label == i,
                  onPressed: () => books.setLabel(n.id, i),
                ),
            ],
          ),
          SizedBox(height: t.space.sm),
          WTextField(
            label: l10n.binderSynopsis,
            hint: l10n.binderSynopsisHint,
            controller: _synopsis,
            focusNode: _synopsisFocus,
            lines: 2,
            maxLines: _synopsisFocus.hasFocus ? 7 : 3,
            onChanged: (_) {
              _synopsisSave?.cancel();
              _synopsisSave = Timer(
                const Duration(milliseconds: 600),
                _flushSynopsis,
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BinderRowView extends StatefulWidget {
  const _BinderRowView({
    required this.node,
    required this.inPart,
    required this.open,
    required this.selected,
    required this.focusNode,
    required this.renaming,
    required this.onTap,
    required this.onFocus,
    required this.onMenu,
    required this.onKey,
    required this.onRenamed,
    this.scenes = 0,
    this.comments = 0,
    this.expanded = false,
    this.folded = false,
    this.onToggle,
  });

  /// A parte recolhida (D-156).
  final bool folded;

  /// Quantas cenas o capítulo tem, e se elas estão à mostra.
  final int scenes;
  final bool expanded;

  /// Os comentários abertos do capítulo.
  final int comments;
  final VoidCallback? onToggle;

  final BookNode node;
  final bool inPart, open, selected;
  final FocusNode focusNode;

  /// O campo do nome, enquanto renomeia; null fora disso.
  final TextEditingController? renaming;
  final VoidCallback onTap, onFocus;
  final ValueChanged<Offset> onMenu;
  final FocusOnKeyEventCallback onKey;
  final ValueChanged<bool> onRenamed;

  @override
  State<_BinderRowView> createState() => _BinderRowViewState();
}

class _BinderRowViewState extends State<_BinderRowView> {
  /// As batidas cabem numa linha de [width] sem espremer o título: sai o que
  /// o rótulo e os comentários ocupam (o painel na largura padrão as mostra).
  bool _beatsFit(double width, bool labeled) =>
      width - (labeled ? 14 : 0) - (widget.comments > 0 ? 38 : 0) >= 184;

  bool _hover = false, _focused = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final c = t.colors;
    final n = widget.node;
    final modern = t.component == ComponentStyle.modern;
    final label = n.label == null || n.label! >= c.labels.length
        ? null
        : c.labels[n.label!];
    final beats = beatCountLabel(n);
    final partWords = n.children.fold(0, (s, c) => s + c.words);
    final hasArrow = n.isPart ? n.children.isNotEmpty : widget.scenes > 0;
    final arrowOpen = n.isPart ? !widget.folded : widget.expanded;
    // O que a parte recolhida esconde.
    final inside = l10n.binderPartInside(
      n.children.length,
      l10n.binderWords(partWords),
    );
    final status = n.isPart
        ? ', $inside'
        : ', ${chapterStatusLabel(l10n, n.status)}, ${l10n.binderWords(n.words)}'
              '${beats == null ? '' : ', ${l10n.statusBeats(beats)}'}'
              '${widget.scenes > 0 ? ', ${l10n.binderScenes(widget.scenes)}' : ''}'
              '${widget.comments > 0 ? ', ${l10n.commentsOpenCount(widget.comments)}' : ''}';
    final text = t.font.body.copyWith(
      color: widget.open ? c.onSecondaryContainer : c.onSurface,
      fontWeight: n.isPart || widget.open ? FontWeight.w600 : FontWeight.w400,
      fontFamily: t.font.family,
    );
    final renaming = widget.renaming;
    Widget row = Container(
      margin: EdgeInsets.only(bottom: t.space.xs),
      padding: EdgeInsets.only(
        left: binderItemInset(t) + (widget.inPart ? binderGutter : 0),
        right: t.space.sm,
      ),
      decoration: BoxDecoration(
        color: widget.open
            ? c.secondaryContainer
            : widget.selected || _hover
            ? c.surfaceHigh
            : null,
        borderRadius: BorderRadius.circular(modern ? 16 : 0),
        border: _focused ? Border.all(color: c.focusRing, width: 2) : null,
      ),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            // A seta das cenas ou da parte: só o mouse a usa; pelo teclado,
            // → e ←. Na parte, a pasta também clica: a seta sozinha é pequena.
            ExcludeSemantics(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: hasArrow && n.isPart ? widget.onToggle : null,
                child: Row(
                  // A altura toda da linha clica.
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 18,
                      child: !hasArrow
                          ? null
                          : GestureDetector(
                              onTap: n.isPart ? null : widget.onToggle,
                              child: Icon(
                                arrowOpen
                                    ? Symbols.expand_more_rounded
                                    : Symbols.chevron_right_rounded,
                                size: 18,
                                color: widget.open
                                    ? c.onSecondaryContainer
                                    : c.onSurfaceVariant,
                              ),
                            ),
                    ),
                    Icon(
                      n.isPart
                          ? Symbols.folder_rounded
                          : Symbols.description_rounded,
                      size: 18,
                      color: widget.open
                          ? c.onSecondaryContainer
                          : c.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(width: t.space.sm),
            Expanded(
              child: renaming != null
                  ? _RenameField(
                      controller: renaming,
                      label: l10n.binderRename,
                      onDone: widget.onRenamed,
                    )
                  : Text(
                      n.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text,
                    ),
            ),
            if (label != null) ...[
              SizedBox(width: t.space.xs),
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: label, shape: BoxShape.circle),
              ),
            ],
            if (widget.comments > 0 && renaming == null) ...[
              SizedBox(width: t.space.sm),
              Icon(
                Symbols.comment_rounded,
                size: 14,
                color: widget.open ? c.onSecondaryContainer : c.tertiary,
              ),
              const SizedBox(width: 2),
              Text(
                '${widget.comments}',
                style: text.copyWith(
                  color: widget.open ? c.onSecondaryContainer : c.tertiary,
                  fontWeight: FontWeight.w600,
                  fontSize: t.font.bodySmall.fontSize,
                ),
              ),
            ],
            // As batidas (D-112): "3/5", antes das palavras.
            // Num fichário estreito, o lugar é do título (D-119).
            if (beats != null &&
                renaming == null &&
                _beatsFit(box.maxWidth, label != null)) ...[
              SizedBox(width: t.space.sm),
              // O ícone separa as batidas das palavras: "2/5 24" não se lia.
              Icon(
                Symbols.checklist_rounded,
                size: 14,
                color: widget.open
                    ? c.onSecondaryContainer
                    : c.onSurfaceVariant,
              ),
              const SizedBox(width: 2),
              Text(
                beats,
                style: text.copyWith(
                  color: widget.open
                      ? c.onSecondaryContainer
                      : c.onSurfaceVariant,
                  fontWeight: FontWeight.w400,
                  fontSize: t.font.bodySmall.fontSize,
                ),
              ),
            ],
            if ((!n.isPart || widget.folded) && renaming == null) ...[
              SizedBox(width: t.space.sm),
              Text(
                MaterialLocalizations.of(context)
                    .formatDecimal(n.isPart ? partWords : n.words),
                style: text.copyWith(
                  color: widget.open
                      ? c.onSecondaryContainer
                      : c.onSurfaceVariant,
                  fontWeight: FontWeight.w400,
                  fontSize: t.font.bodySmall.fontSize,
                ),
              ),
            ],
          ],
        ),
      ),
    );
    if (widget.folded) {
      row = Tooltip(message: inside, excludeFromSemantics: true, child: row);
    }
    return Semantics(
      container: true,
      button: true,
      selected: widget.open && !n.isPart,
      expanded: hasArrow ? arrowOpen : null,
      label: '${n.title}$status',
      hint: l10n.binderKeysHint,
      child: Focus(
        focusNode: widget.focusNode,
        onKeyEvent: widget.onKey,
        onFocusChange: (v) {
          setState(() => _focused = v);
          if (v) widget.onFocus();
        },
        child: MouseRegion(
          cursor: cursorFor(enabled: true),
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            onTap: () {
              widget.focusNode.requestFocus();
              widget.onTap();
            },
            onSecondaryTapDown: (d) => widget.onMenu(d.globalPosition),
            child: ExcludeSemantics(excluding: renaming == null, child: row),
          ),
        ),
      ),
    );
  }
}

/// O nome em edição: Enter grava, Esc desiste, e sair do campo grava.
class _RenameField extends StatefulWidget {
  const _RenameField({
    required this.controller,
    required this.label,
    required this.onDone,
  });
  final TextEditingController controller;
  final String label;
  final ValueChanged<bool> onDone;

  @override
  State<_RenameField> createState() => _RenameFieldState();
}

class _RenameFieldState extends State<_RenameField> {
  final _focus = FocusNode();
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _finish(true);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _finish(bool keep) {
    if (_done) return;
    _done = true;
    widget.onDone(keep);
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    onKeyEvent: (node, e) {
      if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.escape) {
        _finish(false);
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    },
    child: WTextField(
      label: widget.label,
      controller: widget.controller,
      focusNode: _focus,
      onSubmitted: (_) => _finish(true),
    ),
  );
}

/// Uma cena embaixo do capítulo: o número e o começo do texto dela.
class _SceneRowView extends StatefulWidget {
  const _SceneRowView({
    super.key,
    required this.number,
    required this.label,
    required this.inPart,
    required this.focusNode,
    required this.onTap,
    required this.onKey,
  });

  final int number;
  final String label;
  final bool inPart;
  final FocusNode focusNode;
  final VoidCallback onTap;
  final FocusOnKeyEventCallback onKey;

  @override
  State<_SceneRowView> createState() => _SceneRowViewState();
}

class _SceneRowViewState extends State<_SceneRowView> {
  bool _hover = false, _focused = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final c = t.colors;
    final modern = t.component == ComponentStyle.modern;
    final style = t.font.body.copyWith(
      color: c.onSurfaceVariant,
      fontFamily: t.font.family,
    );
    final name = l10n.binderScene(widget.number);
    return Semantics(
      container: true,
      button: true,
      label: widget.label.isEmpty ? name : '$name, ${widget.label}',
      hint: l10n.binderSceneHint,
      child: Focus(
        focusNode: widget.focusNode,
        onKeyEvent: widget.onKey,
        onFocusChange: (v) => setState(() => _focused = v),
        child: MouseRegion(
          cursor: cursorFor(enabled: true),
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            onTap: () {
              widget.focusNode.requestFocus();
              widget.onTap();
            },
            child: ExcludeSemantics(
              child: Container(
                margin: EdgeInsets.only(bottom: t.space.xs),
                padding: EdgeInsets.only(
                  left:
                      binderItemInset(t) +
                      binderGutter +
                      26 +
                      (widget.inPart ? binderGutter : 0),
                  right: t.space.sm,
                ),
                decoration: BoxDecoration(
                  color: _hover ? c.surfaceHigh : null,
                  borderRadius: BorderRadius.circular(modern ? 16 : 0),
                  border: _focused
                      ? Border.all(color: c.focusRing, width: 2)
                      : null,
                ),
                child: Row(
                  children: [
                    Text(
                      '${widget.number}',
                      style: style.copyWith(fontWeight: FontWeight.w600),
                    ),
                    SizedBox(width: t.space.sm),
                    Expanded(
                      child: Text(
                        widget.label.isEmpty ? name : widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
