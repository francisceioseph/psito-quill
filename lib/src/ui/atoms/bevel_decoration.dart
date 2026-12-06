// O bisel do Clássico 97, modernizado (D-110): uma borda fina de 1 px, sem as
// duas camadas do Windows 95. Levantado, só o contorno; afundado (apertado ou
// ligado), o contorno mais escuro e uma sombra de 1 px por dentro, em cima e à
// esquerda. O campo afundado de texto (fundo branco) segue o mesmo desenho.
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
    // O apertado fica com o contorno escuro; o campo de texto (branco) e o
    // levantado, com o cinza.
    final pressed = d.sunken && d.fill != c.surfaceLowest;
    final edge = pressed ? (c.bevelShadow ?? c.bevelDark) : c.outline;
    canvas.drawRect(
      r.deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = edge,
    );
    if (d.sunken) {
      final inner = Paint()..color = c.outline.withValues(alpha: 0.6);
      canvas.drawRect(
        Rect.fromLTWH(r.left + 1, r.top + 1, r.width - 2, 1),
        inner,
      );
      canvas.drawRect(
        Rect.fromLTWH(r.left + 1, r.top + 1, 1, r.height - 2),
        inner,
      );
    }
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
}
