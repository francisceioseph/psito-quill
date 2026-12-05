// A moldura de um painel ao lado da página, que arrasta (B1, D-104).
//
// Padrão Decorator: o painel não sabe a própria largura nem que ela muda. A
// moldura o envolve, dá a largura e põe a alça na borda do lado da página. O
// painel que ela recebe é o mesmo widget durante o arrastar (a memoização do
// D-037 continua valendo: só o layout é refeito).
//
// Padrão State: durante o arrastar a largura vive aqui. As preferências são
// gravadas uma vez, ao soltar.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../panel_widths.dart';
import '../tokens/tokens.dart';

class ResizableSide extends StatefulWidget {
  const ResizableSide({
    super.key,
    required this.panel,
    required this.name,
    required this.width,
    required this.window,
    required this.others,
    required this.onCommit,
    required this.child,
    this.onRight = false,
  });

  final PanelId panel;

  /// O nome do painel, para o leitor de tela ("Largura do painel Fichário").
  final String name;

  /// A largura que está na tela, já ajustada à janela ([fitPanelWidth]).
  final double width;

  /// A largura da janela e o que os trilhos e o outro painel tomam dela.
  final double window, others;

  /// A largura escolhida: ao soltar a alça, ou a cada tecla.
  final ValueChanged<double> onCommit;

  /// O painel fica à direita da página: a alça é na borda esquerda dele, e
  /// a ← o alarga.
  final bool onRight;

  final Widget child;

  /// A faixa da borda que pega o ponteiro.
  static const handleWidth = 6.0;

  @override
  State<ResizableSide> createState() => _ResizableSideState();
}

class _ResizableSideState extends State<ResizableSide> {
  late final _focus = FocusNode(debugLabel: 'alça ${widget.panel.name}');

  /// A largura que o ponteiro pede, sem os limites (null: não há arrasto).
  /// Guardar a pedida faz a alça esperar o ponteiro voltar depois do limite.
  double? _wanted;
  bool _hover = false, _focused = false;

  double _fit(double w) =>
      fitPanelWidth(w, window: widget.window, others: widget.others);

  double get _shown => _wanted == null ? widget.width : _fit(_wanted!);

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _endDrag() {
    if (_wanted == null) return;
    // Primeiro as preferências: a página se refaz já com a largura nova, e o
    // painel não pisca na antiga.
    _change(_shown);
    setState(() => _wanted = null);
  }

  /// Um passo ou um arrasto: só grava o que muda na tela. Numa janela sem
  /// espaço, "alargar" não pode trocar a largura guardada pela apertada.
  void _change(double width) {
    if (width != widget.width) widget.onCommit(width);
  }

  /// +1 alarga, -1 estreita.
  void _step(int direction, {bool big = false}) =>
      _change(_fit(stepPanelWidth(widget.width, direction, big: big)));

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    // As teclas com Ctrl, Alt ou Super são dos atalhos.
    if (event is KeyUpEvent ||
        keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final big = keyboard.isShiftPressed;
    // A seta anda com a borda: à direita da página, ← alarga.
    final right = widget.onRight ? -1 : 1;
    if (key == LogicalKeyboardKey.arrowRight) {
      _step(right, big: big);
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      _step(-right, big: big);
    } else if (key == LogicalKeyboardKey.home) {
      widget.onCommit(panelMin);
    } else if (key == LogicalKeyboardKey.end) {
      widget.onCommit(panelMax);
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      widget.onCommit(widget.panel.standard);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final width = _shown;
    final label = l10n.panelWidthLabel(widget.name);
    String value(double w) => l10n.panelWidthValue(w.round());
    final lit = _hover || _focused || _wanted != null;
    return SizedBox(
      width: width,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          Positioned(
            top: 0,
            bottom: 0,
            left: widget.onRight ? 0 : null,
            right: widget.onRight ? null : 0,
            width: ResizableSide.handleWidth,
            child: Semantics(
              container: true,
              slider: true,
              label: label,
              value: value(width),
              increasedValue: value(_fit(stepPanelWidth(width, 1))),
              decreasedValue: value(_fit(stepPanelWidth(width, -1))),
              onIncrease: () => _step(1),
              onDecrease: () => _step(-1),
              child: Focus(
                focusNode: _focus,
                onKeyEvent: _onKey,
                onFocusChange: (v) => setState(() => _focused = v),
                child: Tooltip(
                  message: label,
                  excludeFromSemantics: true,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.resizeColumn,
                    onEnter: (_) => setState(() => _hover = true),
                    onExit: (_) => setState(() => _hover = false),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      excludeFromSemantics: true,
                      // Conta o movimento desde o aperto: a borda não fica
                      // para trás do ponteiro.
                      dragStartBehavior: DragStartBehavior.down,
                      onHorizontalDragStart: (_) =>
                          setState(() => _wanted = widget.width),
                      onHorizontalDragUpdate: (d) => setState(
                        () => _wanted =
                            _wanted! +
                            (widget.onRight ? -d.delta.dx : d.delta.dx),
                      ),
                      onHorizontalDragEnd: (_) => _endDrag(),
                      onHorizontalDragCancel: _endDrag,
                      onTap: _focus.requestFocus,
                      onDoubleTap: () => widget.onCommit(widget.panel.standard),
                      child: Align(
                        alignment: widget.onRight
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                        child: SizedBox(
                          width: 2,
                          height: double.infinity,
                          child: lit
                              ? ColoredBox(color: t.colors.focusRing)
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
