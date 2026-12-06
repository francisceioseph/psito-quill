// A barra de rolagem do Clássico 97 (D-110), como no Design System do
// Windows 95: a faixa de 16 px e o botão de rolagem com o bisel levantado. O
// Flutter só deixa a forma do botão ser nossa: a faixa é uma cor lisa (a
// média do pontilhado) e as setas das pontas não existem.
import 'package:flutter/material.dart';

import '../tokens/tokens.dart';
import 'bevel_decoration.dart';

/// O comprimento mínimo do botão: cabe o bisel inteiro.
const _kThumb = 16.0;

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
        return WScrollbar(controller: details.controller, child: child);
      case TargetPlatform.android:
      case TargetPlatform.fuchsia:
      case TargetPlatform.iOS:
        return child;
    }
  }
}

class WScrollbar extends StatelessWidget {
  const WScrollbar({
    super.key,
    required this.child,
    this.controller,
    this.notificationPredicate,
  });

  final Widget child;
  final ScrollController? controller;
  final ScrollNotificationPredicate? notificationPredicate;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    if (t.component != ComponentStyle.bevel) {
      return Scrollbar(
        controller: controller,
        notificationPredicate: notificationPredicate,
        child: child,
      );
    }
    final c = t.colors;
    return RawScrollbar(
      controller: controller,
      notificationPredicate:
          notificationPredicate ?? defaultScrollNotificationPredicate,
      thickness: _kThumb,
      minThumbLength: _kThumb,
      minOverscrollLength: _kThumb,
      crossAxisMargin: 0,
      mainAxisMargin: 0,
      interactive: true,
      trackVisibility: true,
      thumbVisibility: controller == null ? null : true,
      thumbColor: c.surfaceContainer,
      trackColor: c.bevelHighlight ?? c.surfaceHigh,
      trackBorderColor: c.surface.withValues(alpha: 0),
      shape: _BevelThumb(c),
      child: child,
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
