// WSegmented: botões segmentados, uma escolha entre poucas (as seções do
// painel Formatar, a disposição das páginas, o tipo de tabulação).
//
// Um contorno só, com divisórias; o escolhido fica tonal. Cada segmento
// recebe o foco pelo Tab e diz ao leitor de tela se está escolhido. No
// Clássico 97 (bisel), o escolhido fica afundado.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens/tokens.dart';

/// Um segmento: o valor, o rótulo (também o nome para o leitor de tela) e,
/// se houver, o ícone. Com [iconOnly], o rótulo vira só a dica.
class WSegment<T> {
  const WSegment(
    this.value,
    this.label, {
    this.icon,
    this.iconOnly = false,
    this.tightIcon,
  });
  final T value;
  final String label;
  final IconData? icon;
  final bool iconOnly;

  /// Com [WSegmented.byLabel], o ícone que fica no lugar do rótulo quando os
  /// nomes não cabem todos.
  final IconData? tightIcon;
}

class WSegmented<T> extends StatelessWidget {
  const WSegmented({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    required this.label,
    this.compact = false,
    this.expanded = false,
    this.byLabel = false,
  });

  /// Mais baixo e estreito, para caber na barra de status.
  final bool compact;

  /// Estica os segmentos para ocupar toda a largura disponível.
  final bool expanded;

  /// Ocupa a largura toda, cada segmento na proporção do nome dele (as abas
  /// da nota, D-104): em partes iguais, o nome comprido sairia cortado com
  /// espaço sobrando nos curtos. Se nem assim couberem, os que têm
  /// [WSegment.tightIcon] viram o ícone.
  final bool byLabel;

  final List<WSegment<T>> segments;
  final T selected;
  final ValueChanged<T>? onChanged;

  /// O nome do grupo para o leitor de tela ("Seção do painel").
  final String label;

  @override
  Widget build(BuildContext context) {
    if (!byLabel) return _build(context, segments, null);
    return LayoutBuilder(
      builder: (context, box) {
        // O contorno e as divisórias, de 1 px cada.
        final room = box.maxWidth - segments.length - 1;
        var shown = segments;
        var widths = [for (final s in shown) _naturalWidth(context, s)];
        if (widths.fold(0.0, (a, b) => a + b) > room) {
          shown = [
            for (final s in segments)
              s.tightIcon == null
                  ? s
                  : WSegment(
                      s.value,
                      s.label,
                      icon: s.tightIcon,
                      iconOnly: true,
                    ),
          ];
          widths = [for (final s in shown) _naturalWidth(context, s)];
        }
        return _build(context, shown, widths);
      },
    );
  }

  /// A largura que o segmento pede sem cortar nada.
  double _naturalWidth(BuildContext context, WSegment<T> s) {
    final t = QuillTokens.of(context);
    var content = t.density.icon - 2;
    if (!s.iconOnly) {
      final painter = TextPainter(
        text: TextSpan(
          text: s.label,
          style: DefaultTextStyle.of(context).style.merge(_segmentText(t)),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      content = painter.width.ceilToDouble() + 1;
      painter.dispose();
    }
    return math.max(t.density.control + t.space.md, content + 2 * t.space.sm);
  }

  /// [widths]: as larguras pedidas, quando os segmentos são pela medida do
  /// nome; null, em partes iguais ou do tamanho de cada um.
  Widget _build(
    BuildContext context,
    List<WSegment<T>> shown,
    List<double>? widths,
  ) {
    final t = QuillTokens.of(context);
    final c = t.colors;
    final modern = t.component == ComponentStyle.modern;
    final h = compact ? t.density.statusBar - t.space.xs : t.density.control;
    final side = BorderSide(color: modern ? c.outline : c.bevelDark);
    _Segment<T> segment(WSegment<T> s) => _Segment<T>(
      compact: compact,
      tight: widths != null,
      segment: s,
      selected: s.value == selected,
      onPressed: onChanged == null ? null : () => onChanged!(s.value),
    );
    return Semantics(
      container: true,
      label: label,
      explicitChildNodes: true,
      child: Container(
        height: h,
        decoration: BoxDecoration(
          border: Border.fromBorderSide(side),
          borderRadius: BorderRadius.circular(modern ? h / 2 : 0),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          mainAxisSize: expanded || widths != null
              ? MainAxisSize.max
              : MainAxisSize.min,
          children: [
            for (var i = 0; i < shown.length; i++) ...[
              if (i > 0) Container(width: 1, color: side.color),
              if (widths != null)
                Expanded(flex: widths[i].round(), child: segment(shown[i]))
              else if (expanded)
                Expanded(child: segment(shown[i]))
              else
                Flexible(child: segment(shown[i])),
            ],
          ],
        ),
      ),
    );
  }
}

/// O texto de um segmento (a medida e o desenho usam o mesmo).
TextStyle _segmentText(QuillTokens t) => t.font.bodySmall.copyWith(
  fontWeight: FontWeight.w500,
  fontFamily: t.font.family,
);

class _Segment<T> extends StatefulWidget {
  const _Segment({
    required this.segment,
    required this.selected,
    required this.onPressed,
    this.compact = false,
    this.tight = false,
  });
  final WSegment<T> segment;
  final bool compact;

  /// A margem pequena dos lados (pela medida do nome).
  final bool tight;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  State<_Segment<T>> createState() => _SegmentState<T>();
}

class _SegmentState<T> extends State<_Segment<T>> {
  bool _hover = false, _focused = false;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final c = t.colors;
    final s = widget.segment;
    final modern = t.component == ComponentStyle.modern;
    final enabled = widget.onPressed != null;
    final fg = !enabled
        ? c.onSurface.withValues(alpha: 0.38)
        : widget.selected && modern
        ? c.onSecondaryContainer
        : c.onSurface;
    final bg = widget.selected
        ? (modern ? c.secondaryContainer : c.surfaceHighest)
        : _hover
        ? c.surfaceHigh
        : null;
    final showText = !s.iconOnly || s.icon == null;
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (s.icon case final icon?)
          Icon(
            icon,
            size: t.density.icon - 2,
            color: fg,
            fill: widget.selected && modern ? 1 : 0,
          ),
        if (s.icon != null && showText) SizedBox(width: t.space.sm),
        if (showText)
          Flexible(
            child: Text(
              s.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _segmentText(t).copyWith(color: fg),
            ),
          ),
      ],
    );
    final body = FocusableActionDetector(
      enabled: enabled,
      mouseCursor: enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onShowHoverHighlight: (v) => setState(() => _hover = v),
      onShowFocusHighlight: (v) => setState(() => _focused = v),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onPressed?.call();
            return null;
          },
        ),
      },
      child: GestureDetector(
        onTap: widget.onPressed,
        child: Container(
          constraints: BoxConstraints(
            minWidth: widget.compact
                ? t.density.control
                : t.density.control + t.space.md,
          ),
          padding: EdgeInsets.symmetric(
            horizontal: widget.compact || widget.tight
                ? t.space.sm
                : t.space.lg,
          ),
          decoration: BoxDecoration(
            color: bg,
            border: _focused ? Border.all(color: c.focusRing, width: 2) : null,
          ),
          child: Center(widthFactor: 1, child: ExcludeSemantics(child: child)),
        ),
      ),
    );
    return Semantics(
      container: true,
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: widget.selected,
      enabled: enabled,
      label: s.label,
      child: s.iconOnly
          ? Tooltip(
              message: s.label,
              waitDuration: const Duration(milliseconds: 600),
              child: body,
            )
          : body,
    );
  }
}
