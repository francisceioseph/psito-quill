// Átomo de lista: um campo que abre um menu (estilo, fonte, tamanho).
//
// O menu é o MenuAnchor do Flutter (teclado e leitor de tela de graça), com
// as cores dos tokens.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../tokens/tokens.dart';
import 'w_button.dart';

class WDropdownItem<T> {
  const WDropdownItem(this.value, this.label, {this.preview});
  final T value;
  final String label;

  /// O item desenhado de outro jeito (o estilo no próprio estilo); null: o
  /// [label] na letra da interface. Recebe se o item está em destaque (o
  /// bloco azul do 97), para a letra trocar de cor.
  final Widget Function(bool highlighted)? preview;
}

class WDropdown<T> extends StatelessWidget {
  const WDropdown({
    super.key,
    required this.label,
    required this.text,
    required this.items,
    required this.onSelected,
    this.width = 160,
    this.onClosed,
  });

  /// Nome para o leitor de tela e a dica ("Fonte").
  final String label;

  /// O que o campo mostra agora (o valor atual, vindo do motor).
  final String text;
  final List<WDropdownItem<T>> items;

  /// null: desabilitado.
  final ValueChanged<T>? onSelected;
  final double width;

  /// Ao fechar o menu, escolhendo ou não (para devolver o foco ao documento).
  final VoidCallback? onClosed;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final c = t.colors;
    final style = t.font.body.copyWith(fontFamily: t.font.family);
    final bevel = t.component == ComponentStyle.bevel;
    // No 97 a lista é um menu comum: linhas planas, sem a margem do Material
    // e o azul-marinho sob o mouse.
    return MenuAnchor(
      onClose: onClosed,
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(c.surfaceContainer),
        surfaceTintColor: WidgetStatePropertyAll(c.surfaceContainer),
        padding: bevel ? const WidgetStatePropertyAll(EdgeInsets.zero) : null,
        side: WidgetStatePropertyAll(
          BorderSide(color: bevel ? c.onSurface : c.outlineVariant),
        ),
        maximumSize: const WidgetStatePropertyAll(Size(double.infinity, 420)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              t.component == ComponentStyle.modern ? t.radius.control : 0,
            ),
          ),
        ),
      ),
      menuChildren: [
        for (final item in items)
          _DropdownRow(
            onPressed: onSelected == null
                ? null
                : () => onSelected!(item.value),
            minimum: Size(width, t.density.control),
            preview: item.preview,
            label: Text(item.label, style: style),
          ),
      ],
      builder: (context, controller, _) => WControlSurface(
        text: text,
        trailingIcon: Symbols.arrow_drop_down_rounded,
        width: width,
        outlined: true,
        tooltip: label,
        selected: false,
        onPressed: onSelected == null
            ? null
            : () => controller.isOpen ? controller.close() : controller.open(),
        semantics: (child) => Semantics(
          container: true,
          button: true,
          enabled: onSelected != null,
          label: label,
          value: text,
          child: child,
        ),
      ),
    );
  }
}

/// Uma linha da lista. Com uma [preview], ela sabe quando a linha está em
/// destaque (o mouse ou o foco): o [MenuItemButton] diz pelos estados.
class _DropdownRow extends StatefulWidget {
  const _DropdownRow({
    required this.onPressed,
    required this.minimum,
    required this.label,
    this.preview,
  });

  final VoidCallback? onPressed;
  final Size minimum;
  final Widget label;
  final Widget Function(bool highlighted)? preview;

  @override
  State<_DropdownRow> createState() => _DropdownRowState();
}

class _DropdownRowState extends State<_DropdownRow> {
  final _states = WidgetStatesController();

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preview = widget.preview;
    return MenuItemButton(
      onPressed: widget.onPressed,
      statesController: _states,
      style: ButtonStyle(minimumSize: WidgetStatePropertyAll(widget.minimum)),
      child: preview == null
          ? widget.label
          : ListenableBuilder(
              listenable: _states,
              builder: (context, _) => preview(
                QuillTokens.of(context).component == ComponentStyle.bevel &&
                    _states.value.any(
                      const {
                        WidgetState.hovered,
                        WidgetState.focused,
                        WidgetState.pressed,
                      }.contains,
                    ),
              ),
            ),
    );
  }
}
