import 'package:flutter/material.dart';

import '../tokens.dart';

/// Clássico 97: cinza #C0C0C0, bisel 3D, destaque azul-marinho. A fonte é a
/// Liberation Sans, livre e instalada junto com o LibreOffice (D-034).

const classico97 = QuillTokens(
  id: 'classico97',
  brightness: Brightness.light,
  component: ComponentStyle.bevel,
  paperScheme: 'PsitoQuillClassico',
  radius: QuillRadius(control: 0, panel: 0),
  font: QuillFont(
    family: 'Liberation Sans',
    title: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.2),
    subtitle: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, height: 1.2),
    body: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, height: 1.25),
    bodySmall: TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w400,
      height: 1.25,
    ),
    caption: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, height: 1.15),
    tabular: TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w400,
      height: 1.15,
      fontFeatures: [FontFeature.tabularFigures()],
    ),
    group: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, height: 1.25),
  ),
  density: QuillDensity(
    control: 26,
    toolbar: 34,
    statusBar: 24,
    icon: 20,
  ), // o 97 continua apertado (D-049)
  colors: QuillColors(
    surface: Color(0xFFC0C0C0),
    surfaceContainerLow: Color(0xFFC0C0C0),
    onSurface: Color(0xFF000000),
    onSurfaceVariant: Color(0xFF3A3A3A),
    outlineVariant: Color(0xFF808080),
    primary: Color(0xFF000080),
    onPrimary: Color(0xFFFFFFFF),
    // A seleção é o azul-marinho com letra branca, como nos menus do 97 (D-110).
    secondaryContainer: Color(0xFF000080),
    onSecondaryContainer: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFF000080),
    onPrimaryContainer: Color(0xFFFFFFFF),
    tertiary: Color(0xFF800080),
    tertiaryContainer: Color(0xFFFFFFE1),
    onTertiaryContainer: Color(0xFF000000),
    surfaceLowest: Color(0xFFFFFFFF),
    surfaceContainer: Color(0xFFC0C0C0),
    surfaceHigh: Color(0xFFD4D0C8),
    surfaceHighest: Color(0xFFDFDFDF),
    outline: Color(0xFF808080),
    backdrop: Color(0xFF808080),
    paper: Color(0xFFFFFFFF),
    paperInk: Color(0xFF000000),
    cursor: Color(0xFF000000),
    selection: Color(0x66000080),
    focusRing: Color(0xFF000000),
    bevelLight: Color(0xFFFFFFFF),
    bevelDark: Color(0xFF808080),
    bevelHighlight: Color(0xFFDFDFDF),
    bevelShadow: Color(0xFF000000),
    danger: Color(0xFF800000),
    // A Revisão (M7): o azul e o vermelho da paleta de 16 cores.
    changeInsert: Color(0xFF0000C0),
    changeDelete: Color(0xFFC00000),
    dangerContainer: Color(0xFFFFFFFF),
    onDangerContainer: Color(0xFF800000),
    labels: [
      Color(0xFFFF0000),
      Color(0xFFFF8000),
      Color(0xFF008000),
      Color(0xFF0000FF),
      Color(0xFF800080),
    ],
  ),
);
