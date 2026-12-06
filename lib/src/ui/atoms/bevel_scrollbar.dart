// A barra de rolagem do Clássico 97 (D-110), como no Design System do
// Windows 95: a faixa de 16 px e o botão de rolagem com o bisel levantado. O
// Flutter só deixa a forma do botão ser nossa: a faixa é uma cor lisa (a
// média do pontilhado) e as setas das pontas não existem.
import 'package:flutter/material.dart';

import '../tokens/tokens.dart';
import 'bevel_decoration.dart';

/// O comprimento mínimo do botão: cabe o bisel inteiro.
const _kThumb = 16.0;

/// A largura da barra fina dos painéis.
const _kSlim = 10.0;

/// A rolagem do app: nos temas de bisel, a barra do 97; nos outros, a do
/// Material, como sempre.
class QuillScrollBehavior extends MaterialScrollBehavior {
  const QuillScrollBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    switch (getPlatform(context)) {
      case TargetPlatform.linux:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
        return WScrollbar(
          controller: details.controller,
          slim: axisDirectionToAxis(details.direction) == Axis.vertical,
          child: child,
        );
      case TargetPlatform.android:
      case TargetPlatform.fuchsia:
      case TargetPlatform.iOS:
        return child;
    }
  }
}

class WScrollbar extends StatefulWidget {
  const WScrollbar({
    super.key,
    required this.child,
    this.controller,
    this.notificationPredicate,
    this.slim = false,
  });

  final Widget child;

  /// A das listas dos painéis: fina, numa calha só dela, que existe quando a
  /// lista rola. Assim a barra não cobre o que fica na borda direita (as
  /// contagens, as marcas). A da página é a cheia, por cima da margem.
  final bool slim;
  final ScrollController? controller;
  final ScrollNotificationPredicate? notificationPredicate;

  @override
  State<WScrollbar> createState() => _WScrollbarState();
}

class _WScrollbarState extends State<WScrollbar> {
  // Só as listas finas que rolam ganham a calha.
  bool _gutter = false;

  bool _onMetrics(ScrollMetricsNotification n) {
    if (!widget.slim || n.depth != 0) return false;
    final rolls = n.metrics.maxScrollExtent > 0;
    if (rolls != _gutter) setState(() => _gutter = rolls);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    if (t.component != ComponentStyle.bevel) {
      return Scrollbar(
        controller: widget.controller,
        notificationPredicate: widget.notificationPredicate,
        child: widget.child,
      );
    }
    final c = t.colors;
    final slim = widget.slim;
    Widget content = widget.child;
    if (slim) {
      content = NotificationListener<ScrollMetricsNotification>(
        onNotification: _onMetrics,
        child: Row(
          children: [
            Expanded(child: content),
            if (_gutter) const SizedBox(width: _kSlim + 2),
          ],
        ),
      );
    }
    return RawScrollbar(
      controller: widget.controller,
      notificationPredicate:
          widget.notificationPredicate ?? defaultScrollNotificationPredicate,
      thickness: slim ? _kSlim : _kThumb,
      minThumbLength: _kThumb,
      minOverscrollLength: _kThumb,
      crossAxisMargin: slim ? 1 : 0,
      mainAxisMargin: 0,
      interactive: true,
      trackVisibility: !slim,
      thumbVisibility: widget.controller == null
          ? null
          : (slim ? _gutter : true),
      thumbColor: c.surfaceContainer,
      trackColor: c.bevelHighlight ?? c.surfaceHigh,
      trackBorderColor: c.surface.withValues(alpha: 0),
      shape: _BevelThumb(c),
      child: content,
    );
  }
}

/// O botão da barra: um bisel levantado, desenhado pelo [BevelDecoration].
class _BevelThumb extends OutlinedBorder {
  const _BevelThumb(this.colors);
  final QuillColors colors;

  @override
  OutlinedBorder copyWith({BorderSide? side}) => this;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  ShapeBorder scale(double t) => this;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRect(rect);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRect(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    BevelDecoration(colors: colors, fill: colors.surfaceContainer)
        .createBoxPainter()
        .paint(canvas, rect.topLeft, ImageConfiguration(size: rect.size));
  }
}
