// A linha de lista dos painéis (C9.6, D-106). Decorator: ela põe a interação
// (mouse, foco, teclado e leitor de tela) em volta do conteúdo que o painel dá,
// para nenhum painel reescrever esse trecho.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens/tokens.dart';

class WListRow extends StatefulWidget {
  const WListRow({
    super.key,
    required this.child,
    required this.semanticLabel,
    this.onPressed,
    this.onSecondary,
    this.selected,
    this.padding,
    this.shortcuts,
    this.footer,
    this.framed = false,
    this.pill = false,
    this.readsChild = false,
    this.menu = false,
    this.expanded,
    this.header = false,
    this.accent,
  });

  /// Um cartão de um tipo (as alterações, D-158): a barra do lado e um véu
  /// desta cor. Escolhido, ganha o contorno dela, e o texto não muda de cor.
  final Color? accent;

  /// Uma linha que abre e fecha o que vem embaixo (a seção da sanfona):
  /// o leitor de tela diz se está aberta. null: a linha não abre nada.
  final bool? expanded;

  /// O cabeçalho de um grupo, para o leitor de tela pular de um a outro.
  final bool header;

  /// O conteúdo, que é do painel.
  final Widget child;
  final String semanticLabel;
  final VoidCallback? onPressed;

  /// O menu da linha: o clique direito e a tecla Menu.
  final VoidCallback? onSecondary;

  /// null: a linha não é de uma lista em que se escolhe.
  final bool? selected;
  final EdgeInsetsGeometry? padding;

  /// Os atalhos próprios da linha, com o foco nela.
  final Map<ShortcutActivator, VoidCallback>? shortcuts;

  /// Dentro da moldura e fora do clique: os botões próprios de um cartão.
  final Widget? footer;

  /// Um cartão: com contorno e fundo mesmo em repouso.
  final bool framed;

  /// Cantos bem redondos no moderno, como as pílulas da Estrutura.
  final bool pill;

  /// true: o conteúdo tem nós próprios para o leitor de tela (um cartão com
  /// botões dentro). false: o [semanticLabel] diz tudo.
  final bool readsChild;

  /// Uma linha de menu: no 97, plana, com o bloco azul-marinho sob o mouse e
  /// com o foco, como nos menus comuns. No moderno não muda nada.
  final bool menu;

  /// O fundo do item escolhido: suave no moderno; no bisel, o das listas do 97.
  static Color selectedFill(QuillTokens t) =>
      t.component == ComponentStyle.bevel
      ? t.colors.primaryContainer
      : t.colors.secondaryContainer;

  /// O texto por cima do [selectedFill].
  static Color selectedInk(QuillTokens t) => t.component == ComponentStyle.bevel
      ? t.colors.onPrimaryContainer
      : t.colors.onSecondaryContainer;

  @override
  State<WListRow> createState() => _WListRowState();
}

class _WListRowState extends State<WListRow> {
  // O mouse e o foco são da linha: o painel não se refaz por causa deles.
  bool _hover = false, _focused = false;

  bool get _enabled => widget.onPressed != null || widget.onSecondary != null;

  @override
  Widget build(BuildContext context) {
    final footer = widget.footer;
    if (footer == null) {
      return _interactive(_framed(context, _content(context)));
    }
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: _framed(
        context,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [_interactive(_content(context)), footer],
        ),
      ),
    );
  }

  bool _blockMenu(QuillTokens t) =>
      widget.menu && t.component == ComponentStyle.bevel;

  // O bloco cheio: o escolhido, e numa linha de menu do 97 o mouse e o foco.
  bool _lit(QuillTokens t) =>
      (widget.accent == null && (widget.selected ?? false)) ||
      (_blockMenu(t) && (_hover || _focused));

  Widget _content(BuildContext context) {
    Widget content = widget.child;
    if (_lit(QuillTokens.of(context))) {
      final ink = WListRow.selectedInk(QuillTokens.of(context));
      content = IconTheme.merge(
        data: IconThemeData(color: ink),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: ink),
          child: content,
        ),
      );
    }
    return widget.readsChild ? content : ExcludeSemantics(child: content);
  }

  Widget _framed(BuildContext context, Widget content) {
    final t = QuillTokens.of(context);
    final c = t.colors;
    final round = widget.pill && t.component == ComponentStyle.modern;
    final accent = widget.accent;
    final picked = widget.selected ?? false;
    final card = Container(
      padding: widget.padding,
      decoration: BoxDecoration(
        color: accent != null
            ? Color.alphaBlend(
                accent.withValues(
                  alpha: picked ? 0.16 : (_hover ? 0.10 : 0.05),
                ),
                c.surfaceContainer,
              )
            : _lit(t)
            ? WListRow.selectedFill(t)
            : _hover
            ? c.surfaceHigh
            : widget.framed
            ? c.surfaceContainer
            : null,
        borderRadius: BorderRadius.circular(round ? 16 : t.radius.control),
        border: _focused && !_blockMenu(t)
            ? Border.all(color: c.focusRing, width: 2)
            : accent != null && picked
            ? Border.all(color: accent, width: 2)
            : widget.framed
            ? Border.all(color: c.outlineVariant)
            : null,
      ),
      child: content,
    );
    if (accent == null) return card;
    return ClipRRect(
      borderRadius: BorderRadius.circular(t.radius.control),
      child: Stack(
        children: [
          card,
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: t.space.xs + 2,
            child: IgnorePointer(child: ColoredBox(color: accent)),
          ),
        ],
      ),
    );
  }

  Widget _interactive(Widget child) {
    final row = FocusableActionDetector(
      enabled: _enabled,
      mouseCursor: cursorFor(enabled: _enabled),
      onShowFocusHighlight: (v) => setState(() => _focused = v),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onPressed?.call();
            return null;
          },
        ),
      },
      // O realce do mouse não passa pelo modo de destaque do foco: um mouse
      // em cima é sempre um mouse.
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = _enabled),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onPressed,
          onSecondaryTap: widget.onSecondary,
          child: child,
        ),
      ),
    );
    final keys = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.contextMenu):
          ?widget.onSecondary,
      ...?widget.shortcuts,
    };
    return Semantics(
      container: true,
      button: true,
      selected: widget.selected,
      expanded: widget.expanded,
      header: widget.header,
      enabled: _enabled,
      label: widget.semanticLabel,
      child: keys.isEmpty ? row : CallbackShortcuts(bindings: keys, child: row),
    );
  }
}
