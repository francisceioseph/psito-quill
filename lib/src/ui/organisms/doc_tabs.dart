// A fileira das abas de documentos (D-054), acima da faixa. Aparece só com
// duas abas ou mais (quem chama decide).
//
// Cada aba: o título do capítulo (num livro, D-100) ou o nome do arquivo, um
// ponto se há alterações e o X para fechar.
// O clique troca, o clique do meio fecha, e a dica mostra o caminho inteiro.
// Pelo teclado: Tab chega a cada aba e Enter troca (e Ctrl+Tab de qualquer
// lugar). A aba da tela fica com a cor da faixa, que parece continuar dela.
//
// Etapa 7: o clique direito (a tecla Menu e o Shift+F10, com o foco na aba)
// abre o menu de contexto (B4), e a aba se arrasta para mudar a ordem (B5).
// A fileira não decide nada do que fecha: chama o `onMenu`. A ordem é só do
// DocumentController (`moveTab`); as ações do leitor de tela movem uma casa.
import 'dart:async';

import 'package:flutter/gestures.dart' show kMiddleMouseButton;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../document/document_controller.dart';
import '../atoms/bevel_decoration.dart';
import '../atoms/w_button.dart';
import '../tokens/tokens.dart';

/// O que o menu da aba pede (B4).
enum TabMenuChoice {
  close,
  closeOthers,
  closeToTheRight,
  closeAll,
  reopen,
  copyPath,
  showInFolder,
}

class DocTabStrip extends StatelessWidget {
  const DocTabStrip({
    super.key,
    required this.doc,
    required this.onClose,
    required this.onMenu,
    this.canReopen = false,
    this.chapterTitle,
    this.italic,
    this.iconOf,
  });

  /// O ícone do tipo do documento do livro (D-113, D-114); null: o comum.
  final IconData? Function(String path)? iconOf;

  /// A aba em itálico: um rascunho do livro (D-113).
  final bool Function(String path)? italic;

  /// Uma escolha do menu da aba (quem liga ao Workspace é a página).
  final void Function(DocTab tab, TabMenuChoice choice) onMenu;

  /// Há uma aba fechada para reabrir (liga o item do menu).
  final bool canReopen;

  final DocumentController doc;

  /// O título do capítulo do livro cujo arquivo é o caminho dado; null fora
  /// do livro.
  final String? Function(String path)? chapterTitle;

  /// Fechar uma aba passa pelo Workspace (que pergunta se há alterações).
  final void Function(DocTab tab) onClose;

  /// O nome que a aba mostra: o título do capítulo, num livro ([chapter]);
  /// fora dele, o do arquivo, sem a pasta. O arquivo segue o título (D-100),
  /// mas quem lê a aba lê o livro. O caminho fica na dica.
  static String titleOf(
    DocumentController doc,
    DocTab t,
    AppLocalizations l10n, {
    String? Function(String path)? chapter,
  }) {
    if (t.viewing case final name?) return l10n.snapshotTab(name);
    final rec = t == doc.currentTab ? doc.recovered : t.recovered;
    if (rec != null) return l10n.recoveredName(rec.name ?? l10n.untitled);
    final p = doc.tabPath(t);
    if (p == null || p.isEmpty) return l10n.untitled;
    if (chapter?.call(p) case final title?) return title;
    final slash = p.lastIndexOf('/');
    return slash < 0 ? p : p.substring(slash + 1);
  }

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.tabsLabel,
      child: Container(
        height: t.density.control + t.space.xs * 2,
        color: t.colors.surface,
        padding: EdgeInsets.symmetric(
          horizontal: t.space.sm,
          vertical: t.space.xs,
        ),
        // Sem a alça própria do ReorderableListView (ela sobraria ao lado do
        // X): a aba toda é a alça, pelo ReorderableDragStartListener.
        child: ReorderableListView(
          scrollDirection: Axis.horizontal,
          buildDefaultDragHandles: false,
          // O onReorderItem já dá o índice de depois de tirar a aba (no
          // fichário, o onReorder pede a conta à mão).
          onReorderItem: (from, to) => doc.moveTab(doc.tabs[from], to),
          proxyDecorator: (child, _, _) =>
              Material(type: MaterialType.transparency, child: child),
          children: [
            for (final (i, tab) in doc.tabs.indexed)
              ReorderableDragStartListener(
                key: ValueKey(tab.serial),
                index: i,
                child: Padding(
                  padding: EdgeInsets.only(right: t.space.xs),
                  child: _Tab(
                    title: titleOf(doc, tab, l10n, chapter: chapterTitle),
                    italic: italic?.call(doc.tabPath(tab) ?? '') ?? false,
                    icon: iconOf?.call(doc.tabPath(tab) ?? ''),
                    path: doc.tabPath(tab),
                    modified: doc.tabModified(tab),
                    current: tab == doc.currentTab,
                    first: i == 0,
                    last: i == doc.tabs.length - 1,
                    canReopen: canReopen,
                    many: doc.tabs.length > 1,
                    onSelect: () => doc.activateTab(tab),
                    onClose: () => onClose(tab),
                    onMenu: (choice) => onMenu(tab, choice),
                    onMove: (delta) => doc.moveTab(tab, i + delta),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Tab extends StatefulWidget {
  const _Tab({
    required this.title,
    this.italic = false,
    this.icon,
    required this.path,
    required this.modified,
    required this.current,
    required this.first,
    required this.last,
    required this.canReopen,
    required this.many,
    required this.onSelect,
    required this.onClose,
    required this.onMenu,
    required this.onMove,
  });

  final String title;
  final bool italic;
  final IconData? icon;
  final String? path;
  final bool modified, current, first, last, canReopen, many;
  final VoidCallback onSelect, onClose;
  final void Function(TabMenuChoice choice) onMenu;

  /// Move a aba [delta] casas (-1 ou 1).
  final void Function(int delta) onMove;

  /// A aba mais larga; o nome corta com reticências.
  static const maxWidth = 240.0;

  @override
  State<_Tab> createState() => _TabState();
}

class _TabState extends State<_Tab> {
  bool _hover = false;

  /// O menu de contexto, onde o ponteiro está (ou na aba, pelo teclado).
  Future<void> _menu(Offset at) async {
    final l10n = AppLocalizations.of(context);
    final w = widget;
    final box = Overlay.of(context).context.findRenderObject() as RenderBox;
    final choice = await showMenu<TabMenuChoice>(
      context: context,
      popUpAnimationStyle: QuillTokens.of(context).popupAnimation,
      position: RelativeRect.fromRect(
        at & const Size(1, 1),
        Offset.zero & box.size,
      ),
      items: [
        PopupMenuItem(
          value: TabMenuChoice.close,
          child: Text(l10n.tabMenuClose),
        ),
        PopupMenuItem(
          value: TabMenuChoice.closeOthers,
          enabled: w.many,
          child: Text(l10n.tabMenuCloseOthers),
        ),
        PopupMenuItem(
          value: TabMenuChoice.closeToTheRight,
          enabled: !w.last,
          child: Text(l10n.tabMenuCloseRight),
        ),
        PopupMenuItem(
          value: TabMenuChoice.closeAll,
          child: Text(l10n.tabMenuCloseAll),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: TabMenuChoice.reopen,
          enabled: w.canReopen,
          child: Text(l10n.tabMenuReopen),
        ),
        // O caminho e a pasta só existem com um arquivo.
        if (w.path != null && w.path!.isNotEmpty) ...[
          const PopupMenuDivider(),
          PopupMenuItem(
            value: TabMenuChoice.copyPath,
            child: Text(l10n.tabMenuCopyPath),
          ),
          PopupMenuItem(
            value: TabMenuChoice.showInFolder,
            child: Text(l10n.tabMenuShowFolder),
          ),
        ],
      ],
    );
    if (choice != null) w.onMenu(choice);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.contextMenu ||
        (e.logicalKey == LogicalKeyboardKey.f10 &&
            HardwareKeyboard.instance.isShiftPressed)) {
      final box = context.findRenderObject() as RenderBox?;
      unawaited(
        _menu(
          box == null
              ? Offset.zero
              : box.localToGlobal(box.size.bottomLeft(Offset.zero)),
        ),
      );
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final _Tab(:title, :path, :modified, :current, :onSelect, :onClose) =
        widget;
    final t = QuillTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final c = t.colors;
    final modern = t.component == ComponentStyle.modern;
    final name = modified ? l10n.tabModifiedNamed(title) : title;
    // As cores do WControlSurface (o conteúdo próprio não as recebe dele).
    final fg = modern
        ? (current ? c.onSecondaryContainer : c.onSurfaceVariant)
        : c.onSurface;
    // No moderno, o fundo da aba vai por baixo do nome e do X juntos: o X
    // fica dentro da aba, e não ao lado dela. No bisel, a peça é um bisel só
    // (levantado; a aba da frente, mais clara e afundada) e os dois botões de
    // dentro são planos (D-110).
    final back = !modern
        ? null
        : current
        ? c.secondaryContainer
        : _hover
        ? c.surfaceHigh
        : null;
    return Listener(
      onPointerDown: (e) {
        if (e.buttons == kMiddleMouseButton) onClose();
      },
      child: GestureDetector(
        behavior: HitTestBehavior.deferToChild,
        onSecondaryTapDown: (d) => unawaited(_menu(d.globalPosition)),
        child: Focus(
          canRequestFocus: false,
          onKeyEvent: _onKey,
          child: MouseRegion(
            onEnter: (_) => setState(() => _hover = true),
            onExit: (_) => setState(() => _hover = false),
            child: AnimatedContainer(
              duration: t.motion.fast,
              decoration: modern
                  ? BoxDecoration(
                      color: back,
                      borderRadius: BorderRadius.circular(t.radius.control),
                    )
                  : BevelDecoration(
                      colors: c,
                      fill: current ? c.surfaceLowest : c.surfaceContainerLow,
                      sunken: current,
                    ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _Tab.maxWidth),
                    child: WControlSurface(
                      tooltip: path ?? title,
                      onPressed: onSelect,
                      flat: true,
                      selected: current,
                      semantics: (child) => Semantics(
                        container: true,
                        button: true,
                        selected: current,
                        label: name,
                        // Quem usa o leitor de tela não arrasta: move uma casa.
                        customSemanticsActions: {
                          if (!widget.first)
                            CustomSemanticsAction(
                              label: l10n.tabMoveLeft,
                            ): () =>
                                widget.onMove(-1),
                          if (!widget.last)
                            CustomSemanticsAction(
                              label: l10n.tabMoveRight,
                            ): () =>
                                widget.onMove(1),
                        },
                        child: child,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            widget.icon ?? Symbols.description_rounded,
                            size: t.density.icon - 4,
                            color: fg,
                            fill: current ? 1 : 0,
                          ),
                          SizedBox(width: t.space.xs),
                          Flexible(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.font.body.copyWith(
                                color: fg,
                                fontFamily: t.font.family,
                                fontWeight: current
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                fontStyle: widget.italic
                                    ? FontStyle.italic
                                    : FontStyle.normal,
                              ),
                            ),
                          ),
                          if (modified) ...[
                            SizedBox(width: t.space.xs),
                            // O ponto das alterações (o nome para o leitor de tela já diz).
                            ExcludeSemantics(
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: c.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  WButton(
                    icon: Symbols.close_rounded,
                    label: l10n.tabCloseNamed(title),
                    onPressed: onClose,
                    flat: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
