// O Clássico 97 escuro tem texto branco sobre o marinho, de propósito. Para a
// conta dos pixels só pegar o branco dos biséis e dos fundos, o texto sai num
// quase branco (C9.4).
import 'dart:ui';

import 'package:psito_quill/src/ui/tokens/tokens.dart';

const _almostWhite = Color(0xFFF1F1F1);

Color _text(Color c) => c == const Color(0xFFFFFFFF) ? _almostWhite : c;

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
      labels: o.labels,
    ),
  );
}
