// Uma variante escura falsa do Clássico 97, só para o inventário do bisel
// (C9.4): cada cor invertida e nunca acima de 0xBF. Assim nem uma cor nem a
// mistura de duas na borda de uma letra chega a #C0C0C0 ou #FFFFFF: um pixel
// desses só pode vir de fora dos tokens.
import 'dart:ui';

import 'package:psito_quill/src/ui/tokens/themes/classico97.dart';
import 'package:psito_quill/src/ui/tokens/tokens.dart';

Color _invert(Color c) {
  int channel(double v) => (255 - (v * 255).round()).clamp(0, 0xBF);
  return Color.fromARGB(
    (c.a * 255).round(),
    channel(c.r),
    channel(c.g),
    channel(c.b),
  );
}

QuillTokens invertedClassic() {
  final o = classico97.colors;
  return classico97.copyWith(
    colors: QuillColors(
      surface: _invert(o.surface),
      surfaceContainerLow: _invert(o.surfaceContainerLow),
      onSurface: _invert(o.onSurface),
      onSurfaceVariant: _invert(o.onSurfaceVariant),
      outlineVariant: _invert(o.outlineVariant),
      primary: _invert(o.primary),
      onPrimary: _invert(o.onPrimary),
      secondaryContainer: _invert(o.secondaryContainer),
      onSecondaryContainer: _invert(o.onSecondaryContainer),
      primaryContainer: _invert(o.primaryContainer),
      onPrimaryContainer: _invert(o.onPrimaryContainer),
      tertiary: _invert(o.tertiary),
      tertiaryContainer: _invert(o.tertiaryContainer),
      onTertiaryContainer: _invert(o.onTertiaryContainer),
      surfaceLowest: _invert(o.surfaceLowest),
      surfaceContainer: _invert(o.surfaceContainer),
      surfaceHigh: _invert(o.surfaceHigh),
      surfaceHighest: _invert(o.surfaceHighest),
      outline: _invert(o.outline),
      backdrop: _invert(o.backdrop),
      paper: _invert(o.paper),
      paperInk: _invert(o.paperInk),
      cursor: _invert(o.cursor),
      selection: _invert(o.selection),
      focusRing: _invert(o.focusRing),
      bevelLight: _invert(o.bevelLight),
      bevelDark: _invert(o.bevelDark),
      danger: _invert(o.danger),
      dangerContainer: _invert(o.dangerContainer),
      onDangerContainer: _invert(o.onDangerContainer),
      changeInsert: _invert(o.changeInsert),
      changeDelete: _invert(o.changeDelete),
      changeSwap: _invert(o.changeDelete),
      changeMove: _invert(o.changeMove),
      changeFormat: _invert(o.changeFormat),
      labels: [for (final c in o.labels) _invert(c)],
    ),
  );
}
