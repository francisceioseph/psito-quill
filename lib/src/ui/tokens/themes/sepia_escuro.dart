import 'package:flutter/material.dart';

import '../tokens.dart';
import 'sepia.dart';

/// Sépia escuro (C9.4, D-105): papel velho à luz de vela, sem azul nenhum
/// fora das etiquetas e da Revisão. A forma é a do Sépia claro; o primary é
/// um dourado.
final sepiaEscuro = QuillTokens(
  id: 'sepiaEscuro',
  brightness: Brightness.dark,
  component: sepia.component,
  paperScheme: 'PsitoQuillSepiaEscuro',
  radius: sepia.radius,
  font: sepia.font,
  density: sepia.density,
  colors: const QuillColors(
    surface: Color(0xFF2A2219),
    surfaceContainerLow: Color(0xFF31281E),
    onSurface: Color(0xFFEADCC2),
    onSurfaceVariant: Color(0xFFCDBB9C),
    outlineVariant: Color(0xFF4F4335),
    primary: Color(0xFFD2A35A),
    onPrimary: Color(0xFF2A1C06),
    secondaryContainer: Color(0xFF4D3F2C),
    onSecondaryContainer: Color(0xFFF2E2C4),
    primaryContainer: Color(0xFF5E461F),
    onPrimaryContainer: Color(0xFFFFE6BC),
    tertiary: Color(0xFFD9B8C9),
    tertiaryContainer: Color(0xFF553B46),
    onTertiaryContainer: Color(0xFFFAD9E6),
    surfaceLowest: Color(0xFF211A13),
    surfaceContainer: Color(0xFF352C21),
    surfaceHigh: Color(0xFF40362A),
    surfaceHighest: Color(0xFF4B4033),
    outline: Color(0xFF998A72),
    backdrop: Color(0xFF1B150F),
    paper: Color(0xFF2D251B),
    paperInk: Color(0xFFE8D9BE),
    cursor: Color(0xFFE8D9BE),
    selection: Color(0x66D2A35A),
    focusRing: Color(0xFFD2A35A),
    bevelLight: Color(0xFF4F4335),
    bevelDark: Color(0xFF1B150F),
    danger: Color(0xFFFFB4A0),
    // A Revisão: os do Escuro, para os ícones na superfície escura; a página
    // usa o par do Sépia claro, invertido (D-074).
    changeInsert: Color(0xFF9CC2FF),
    changeDelete: Color(0xFFFFA4A4),
    changeSwap: Color(0xFFD8ACEB),
    changeMove: Color(0xFF7CCB74),
    changeFormat: Color(0xFFF0B95A),
    dangerContainer: Color(0xFF7F2412),
    onDangerContainer: Color(0xFFFFDAD2),
    labels: [
      Color(0xFFE59A8A),
      Color(0xFFE5B877),
      Color(0xFFB5CE8F),
      Color(0xFF9BC0DA),
      Color(0xFFCDA6D1),
    ],
  ),
);
