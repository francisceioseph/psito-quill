import 'package:flutter/material.dart';

import '../tokens.dart';
import 'classico97.dart';

/// Clássico 97 escuro (C9.4, D-105): o cinza-carvão com os biséis e o
/// marinho. A forma é a do Clássico 97 claro; só as cores são daqui.
///
/// O destaque é um verde-azulado apagado, no lugar do azul-marinho do 97
/// (que cansava no escuro): o texto claro sobre ele passa de 4,5:1, e ele
/// marca o ligado, o item escolhido e a seleção. A tinta do papel é um cinza
/// claro (#C4C4C4), mais suave que o quase branco, para os olhos.
final classico97Escuro = QuillTokens(
  id: 'classico97Escuro',
  brightness: Brightness.dark,
  component: classico97.component,
  paperScheme: 'PsitoQuillClassicoEscuro',
  radius: classico97.radius,
  font: classico97.font,
  density: classico97.density,
  colors: const QuillColors(
    surface: Color(0xFF2D2D2D),
    surfaceContainerLow: Color(0xFF2D2D2D),
    onSurface: Color(0xFFE6E6E6),
    onSurfaceVariant: Color(0xFFB4B4B4),
    outlineVariant: Color(0xFF6E6E6E),
    // Clareado na auditoria (D-109): 4,56:1 sobre o cinza como texto; o texto
    // sobre ele passa a ser escuro (6,9:1).
    primary: Color(0xFF6FC2B8),
    onPrimary: Color(0xFF101010),
    secondaryContainer: Color(0xFF2B5F5B),
    onSecondaryContainer: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFF2B5F5B),
    onPrimaryContainer: Color(0xFFFFFFFF),
    tertiary: Color(0xFFE090E0),
    // A dica: o amarelo do 97, apagado.
    tertiaryContainer: Color(0xFF3D3A26),
    onTertiaryContainer: Color(0xFFF2F0D0),
    surfaceLowest: Color(0xFF1E1E1E),
    surfaceContainer: Color(0xFF2D2D2D),
    surfaceHigh: Color(0xFF404040),
    surfaceHighest: Color(0xFF3C3C3C),
    outline: Color(0xFF6E6E6E),
    backdrop: Color(0xFF121212),
    paper: Color(0xFF1E1E1E),
    paperInk: Color(0xFFC4C4C4),
    cursor: Color(0xFFE0E0E0),
    selection: Color(0x884A9A92),
    focusRing: Color(0xFFE6E6E6),
    bevelLight: Color(0xFF5A5A5A),
    bevelDark: Color(0xFF151515),
    bevelHighlight: Color(0xFF404040),
    bevelShadow: Color(0xFF000000),
    danger: Color(0xFFFF8080),
    // A Revisão: o azul e o vermelho da paleta de 16 cores, clareados para os
    // ícones; a página usa o par do claro, invertido (D-074).
    changeInsert: Color(0xFF9C9CFF),
    changeDelete: Color(0xFFFF8080),
    changeSwap: Color(0xFFE08CE8),
    changeMove: Color(0xFF58D058),
    changeFormat: Color(0xFFF0B040),
    dangerContainer: Color(0xFF1E1E1E),
    onDangerContainer: Color(0xFFFF8080),
    labels: [
      Color(0xFFFF6B6B),
      Color(0xFFFFA040),
      Color(0xFF40C040),
      Color(0xFF8C8CFF),
      Color(0xFFD878D8),
    ],
  ),
);
