import 'package:flutter/material.dart';

import '../tokens.dart';

/// Claro: o Material 3 da semente #415F91 (o azul do desenho), com a
/// superfície levemente azulada e o papel branco (D-042).
const claro = QuillTokens(
  id: 'claro',
  brightness: Brightness.light,
  component: ComponentStyle.modern,
  paperScheme: 'PsitoQuillClaro',
  radius: QuillRadius(control: 8, panel: 16),
  font: QuillFont(family: null),
  colors: QuillColors(
    surface: Color(0xFFF9F9FF),
    surfaceContainerLow: Color(0xFFF3F3FA),
    onSurface: Color(0xFF191C20),
    onSurfaceVariant: Color(0xFF44474E),
    outlineVariant: Color(0xFFC4C6D0),
    primary: Color(0xFF415F91),
    onPrimary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFDAE2F9),
    onSecondaryContainer: Color(0xFF3E4759),
    primaryContainer: Color(0xFFD6E3FF),
    onPrimaryContainer: Color(0xFF284777),
    tertiary: Color(0xFF705575),
    tertiaryContainer: Color(0xFFFAD8FD),
    onTertiaryContainer: Color(0xFF29132E),
    surfaceLowest: Color(0xFFFFFFFF),
    surfaceContainer: Color(0xFFEDEDF4),
    surfaceHigh: Color(0xFFE7E8EE),
    surfaceHighest: Color(0xFFE2E2E9),
    outline: Color(0xFF74777F),
    backdrop: Color(0xFFEDEDF4),
    paper: Color(0xFFFFFFFF),
    paperInk: Color(0xFF1B1B1F),
    cursor: Color(0xFF1B1B1F),
    selection: Color(0x55415F91),
    focusRing: Color(0xFF415F91),
    bevelLight: Color(0xFFFFFFFF),
    bevelDark: Color(0xFF74777F),
    danger: Color(0xFFBA1A1A),
    // A Revisão (M7): o azul sublinhado e o vermelho riscado no papel branco.
    changeInsert: Color(0xFF1F5FBF),
    changeDelete: Color(0xFFC0262D),
    changeSwap: Color(0xFF7A3E9D),
    changeMove: Color(0xFF1A7A1A),
    changeFormat: Color(0xFF8A5A00),
    dangerContainer: Color(0xFFFFDAD6),
    onDangerContainer: Color(0xFF410002),
    labels: [
      Color(0xFFD32F2F),
      Color(0xFFE07B00),
      Color(0xFF2E7D32),
      Color(0xFF1565C0),
      Color(0xFF7B1FA2),
    ],
  ),
);
