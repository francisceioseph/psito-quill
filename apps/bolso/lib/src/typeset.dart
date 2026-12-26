// A página do livro numa tela pequena (D-136): a fonte, a cor e as medidas de
// cada estilo, em proporção ao texto corrido. O corpo do livro fica do tamanho
// que a pessoa escolheu para ler, e o resto cresce ou encolhe com ele.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:psito_quill_book/chapter_text.dart';

class Typeset {
  Typeset(
    this.scheme, {
    required this.fontSize,
    required this.bodyPt,
    required this.fontOf,
    this.justify = false,
  });
  final ColorScheme scheme;

  /// O tamanho do texto corrido, na tela e no documento.
  final double fontSize, bodyPt;

  /// O nome que o Flutter conhece de uma família do livro.
  final String Function(String family) fontOf;

  /// Justificar o que o livro justifica. Numa coluna estreita e sem hifenização
  /// isso abre buracos entre as palavras (D-139).
  final bool justify;

  /// Uma medida do papel (cm) na tela.
  double _px(double? cm) => (cm ?? 0) * 72 / 2.54 * fontSize / bodyPt;

  double sizeOf(double? pt) =>
      fontSize * ((pt ?? bodyPt) / bodyPt).clamp(0.75, 2.0);

  TextStyle styleOf(TextLook l) {
    final family = fontOf(l.font ?? '');
    return TextStyle(
      fontFamily: family,
      fontSize: sizeOf(l.size),
      fontWeight: l.bold ?? false ? FontWeight.bold : FontWeight.normal,
      fontStyle: l.italic ?? false ? FontStyle.italic : FontStyle.normal,
      height: (_natural(family) * (l.line ?? 1)).clamp(1.2, 2.0),
      letterSpacing: 0,
      color: colorOf(l.color) ?? scheme.onSurface,
    );
  }

  TextAlign alignOf(TextLook l) => switch (l.align) {
    null || BlockAlign.start => TextAlign.start,
    BlockAlign.center => TextAlign.center,
    BlockAlign.end => TextAlign.end,
    BlockAlign.justify => justify ? TextAlign.justify : TextAlign.start,
  };

  double indentOf(TextLook l) => _px(l.indent).clamp(0, fontSize * 3);

  /// Metade do espaço de antes e metade do de depois: dois vizinhos iguais
  /// ficam à distância que o papel tem.
  EdgeInsets spaceOf(TextLook l) => EdgeInsets.only(
    left: _px(l.left).clamp(0, fontSize * 3),
    top: _px(l.top).clamp(0, fontSize * 3) / 2,
    bottom: _px(l.bottom).clamp(0, fontSize * 3) / 2,
  );

  /// A altura da linha simples, em vezes o tamanho: cada fonte tem a sua.
  static final _heights = <String, double>{};
  static double _natural(String family) => _heights[family] ??= () {
    final p = TextPainter(
      text: TextSpan(
        text: 'x',
        style: TextStyle(fontFamily: family, fontSize: 100),
      ),
      textDirection: TextDirection.ltr,
    );
    final h = p.preferredLineHeight / 100;
    p.dispose();
    return h;
  }();

  /// A cor do livro legível neste fundo; null é a cor do texto: um quase
  /// preto do papel é só a tinta.
  Color? colorOf(int? rgb) {
    if (rgb == null) return null;
    var c = HSLColor.fromColor(Color(0xFF000000 | rgb));
    if (c.lightness < 0.3 && c.saturation < 0.15) return null;
    final dark = scheme.brightness == Brightness.dark;
    if (dark) c = c.withLightness(max(c.lightness, 1 - c.lightness));
    for (var i = 0; i < 25 && _contrast(c.toColor()) < 4.5; i++) {
      c = c.withLightness((c.lightness + (dark ? 0.04 : -0.04)).clamp(0, 1));
    }
    return c.toColor();
  }

  double _contrast(Color c) {
    final a = c.computeLuminance(), b = scheme.surface.computeLuminance();
    return (max(a, b) + 0.05) / (min(a, b) + 0.05);
  }
}
