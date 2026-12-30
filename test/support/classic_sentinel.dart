// O Clássico 97 escuro tem texto claro sobre o carvão e o marinho, de
// propósito, e a borda de uma letra clara passa por #C0C0C0 na mistura. Para a
// conta dos pixels só pegar o branco e o cinza dos biséis e dos fundos, o
// texto nunca passa de #BFBFBF (C9.4).
import 'dart:ui';

import 'package:psito_quill/src/ui/tokens/tokens.dart';

Color _text(Color c) => Color.from(
  alpha: c.a,
  red: c.r.clamp(0, 0xBF / 255),
  green: c.g.clamp(0, 0xBF / 255),
  blue: c.b.clamp(0, 0xBF / 255),
);

QuillTokens withSentinelText(QuillTokens t) {
  final o = t.colors;
  return t.copyWith(
    colors: QuillColors(
      surface: o.surface,
      surfaceContainerLow: o.surfaceContainerLow,
      onSurface: _text(o.onSurface),
      onSurfaceVariant: _text(o.onSurfaceVariant),
      outlineVariant: o.outlineVariant,
      primary: o.primary,
      onPrimary: _text(o.onPrimary),
      secondaryContainer: o.secondaryContainer,
      onSecondaryContainer: _text(o.onSecondaryContainer),
      primaryContainer: o.primaryContainer,
      onPrimaryContainer: _text(o.onPrimaryContainer),
      tertiary: o.tertiary,
      tertiaryContainer: o.tertiaryContainer,
      onTertiaryContainer: _text(o.onTertiaryContainer),
      surfaceLowest: o.surfaceLowest,
      surfaceContainer: o.surfaceContainer,
      surfaceHigh: o.surfaceHigh,
      surfaceHighest: o.surfaceHighest,
      outline: o.outline,
      backdrop: o.backdrop,
      paper: o.paper,
      paperInk: _text(o.paperInk),
      cursor: o.cursor,
      selection: o.selection,
      focusRing: o.focusRing,
      bevelLight: o.bevelLight,
      bevelDark: o.bevelDark,
      danger: o.danger,
      dangerContainer: o.dangerContainer,
      onDangerContainer: _text(o.onDangerContainer),
      changeInsert: o.changeInsert,
      changeDelete: o.changeDelete,
      changeSwap: o.changeSwap,
      changeMove: o.changeMove,
      changeFormat: o.changeFormat,
      labels: o.labels,
    ),
  );
}
