// O bisel do Windows 95 (D-110): duas camadas de 1 px. Levantado, por fora
// claro em cima e à esquerda e escuro embaixo e à direita; por dentro, o
// claro suave e o cinza. Afundado, o contrário.
import 'package:flutter/widgets.dart';

import '../tokens/tokens.dart';

class BevelDecoration extends Decoration {
  const BevelDecoration({
    required this.colors,
    required this.fill,
    this.sunken = false,
    this.focused = false,
  });

  final QuillColors colors;
  final Color fill;
  final bool sunken, focused;

  @override
  EdgeInsetsGeometry get padding => const EdgeInsets.all(2);

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _Painter(this);
}

class _Painter extends BoxPainter {
  _Painter(this.d);
  final BevelDecoration d;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration cfg) {
    final size = cfg.size;
    if (size == null) return;
    final c = d.colors;
    final r = offset & size;
    canvas.drawRect(r, Paint()..color = d.fill);
    final outerHi = d.sunken ? c.bevelDark : c.bevelLight;
    final outerLo = d.sunken ? c.bevelLight : (c.bevelShadow ?? c.bevelDark);
    final innerHi = d.sunken
        ? (c.bevelShadow ?? c.bevelDark)
        : (c.bevelHighlight ?? c.bevelLight);
    final innerLo = d.sunken ? (c.bevelHighlight ?? c.bevelLight) : c.bevelDark;
    _layer(canvas, r, outerHi, outerLo);
    _layer(canvas, r.deflate(1), innerHi, innerLo);
    if (d.focused) {
      canvas.drawRect(
        r.inflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = c.focusRing,
      );
    }
  }

  // Quatro faixas de 1 px: o claro em cima e à esquerda, o escuro nos outros.
  void _layer(Canvas canvas, Rect r, Color hi, Color lo) {
    final h = Paint()..color = hi, l = Paint()..color = lo;
    canvas.drawRect(Rect.fromLTWH(r.left, r.top, r.width - 1, 1), h);
    canvas.drawRect(Rect.fromLTWH(r.left, r.top, 1, r.height - 1), h);
    canvas.drawRect(Rect.fromLTWH(r.left, r.bottom - 1, r.width, 1), l);
    canvas.drawRect(Rect.fromLTWH(r.right - 1, r.top, 1, r.height), l);
  }
}
