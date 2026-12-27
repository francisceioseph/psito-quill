// Encaixa o que desenha nos pixels da tela (D-148).
//
// Os ladrilhos do motor já vêm na resolução da tela, e um pixel deles tem de
// cair num pixel dela. A rolagem para em qualquer fração (o touchpad, o
// centralizar o cursor), e em meio pixel a placa repete uma linha da letra e
// pula outra. Aqui o filho inteiro anda no máximo meio pixel, só no desenho:
// a rolagem e o layout não mudam.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

class PixelSnap extends SingleChildRenderObjectWidget {
  const PixelSnap({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPixelSnap(
    View.of(context).devicePixelRatio,
    MediaQuery.devicePixelRatioOf(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderPixelSnap).update(
        View.of(context).devicePixelRatio,
        MediaQuery.devicePixelRatioOf(context),
      );
}

class _RenderPixelSnap extends RenderProxyBox {
  _RenderPixelSnap(this._viewRatio, this._localRatio);

  /// Pixels da tela por pixel lógico da janela, e por pixel lógico daqui de
  /// dentro (o `UiZoom` muda o segundo).
  double _viewRatio, _localRatio;

  void update(double viewRatio, double localRatio) {
    if (viewRatio == _viewRatio && localRatio == _localRatio) return;
    _viewRatio = viewRatio;
    _localRatio = localRatio;
    markNeedsPaint();
  }

  Offset get _shift {
    final at = localToGlobal(Offset.zero) * _viewRatio;
    return Offset(
          at.dx.roundToDouble() - at.dx,
          at.dy.roundToDouble() - at.dy,
        ) /
        _localRatio;
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      super.paint(context, offset + _shift);

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final s = _shift;
    transform.translateByDouble(s.dx, s.dy, 0, 1);
  }
}
