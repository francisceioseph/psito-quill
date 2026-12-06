// O botão de cor da faixa (cor da fonte, realce): o ícone com uma barrinha
// da cor atual embaixo; clicar abre as amostras. A cor é do documento (RGB
// do motor), não do tema.
import 'package:flutter/material.dart';

import '../atoms/w_button.dart';
import '../atoms/w_color_swatch.dart';
import '../tokens/tokens.dart';

const _opaque = 0xFF000000;

class ColorMenuButton extends StatelessWidget {
  const ColorMenuButton({
    super.key,
    required this.icon,
    required this.label,
    required this.current,
    required this.currentName,
    this.knowsCurrent = true,
    required this.noneLabel,
    required this.choices,
    required this.onSelected,
    this.onClosed,
  });

  final IconData icon;

  /// "Cor da fonte".
  final String label;

  /// O RGB atual; null: automática (ou sem realce).
  final int? current;

  /// O nome da cor atual, para o leitor de tela ("vermelho").
  final String currentName;

  /// false: o motor não diz a cor atual (o fundo do parágrafo), e nenhuma
  /// aparece escolhida.
  final bool knowsCurrent;
  final String noneLabel;

  /// O nome e o RGB de cada amostra.
  final List<(String, int)> choices;

  /// null: desligado (só leitura).
  final ValueChanged<int?>? onSelected;
  final VoidCallback? onClosed;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final c = t.colors;
    final rgb = current;
    return MenuAnchor(
      onClose: onClosed,
      menuChildren: [
        Padding(
          padding: EdgeInsets.all(t.space.sm),
          child: Builder(
            builder: (menuContext) {
              void pick(int? v) {
                onSelected?.call(v);
                MenuController.maybeOf(menuContext)?.close();
              }

              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  WColorSwatch(
                    rgb: null,
                    label: noneLabel,
                    selected: knowsCurrent && rgb == null,
                    onPressed: () => pick(null),
                  ),
                  for (final (name, value) in choices)
                    WColorSwatch(
                      rgb: value,
                      label: name,
                      selected: knowsCurrent && rgb == value,
                      onPressed: () => pick(value),
                    ),
                ],
              );
            },
          ),
        ),
      ],
      builder: (context, controller, _) => WControlSurface(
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
          value: knowsCurrent ? currentName : null,
          child: child,
        ),
        width: t.density.control,
        // O botão já tem a largura certa: sem a margem, a barra e o ícone
        // não são espremidos e ficam centrados.
        padded: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // O glifo já traz uma barra de cor embaixo, de um lugar e de uma
            // largura que não são os nossos: corta-se essa parte e desenha-se
            // a barra da cor atual, centrada.
            _GlyphWithoutBar(
              icon: icon,
              size: t.density.icon - 2,
              color: onSelected == null
                  ? c.onSurface.withValues(alpha: 0.38)
                  : c.onSurfaceVariant,
            ),
            Container(
              width: 16,
              height: 3,
              decoration: BoxDecoration(
                color: rgb == null ? c.onSurfaceVariant : Color(rgb | _opaque),
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// O ícone sem a barra que o glifo traz no pé (fração do corpo do ícone).
class _GlyphWithoutBar extends StatelessWidget {
  const _GlyphWithoutBar({
    required this.icon,
    required this.size,
    required this.color,
  });

  final IconData icon;
  final double size;
  final Color color;

  static const _kept = 0.72;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: Align(
      alignment: Alignment.topCenter,
      heightFactor: _kept,
      child: Icon(icon, size: size, color: color),
    ),
  );
}
