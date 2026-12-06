import 'package:flutter/material.dart';

import '../tokens.dart';
import 'classico97.dart';

/// Clássico 97 escuro (C9.4, D-105): o cinza-carvão com os biséis e o
/// marinho. A forma é a do Clássico 97 claro; só as cores são daqui.
///
/// O azul do botão é o do 97 clareado: ele precisa de 4,5:1 com o branco por
/// cima e de 3:1 sobre a face. A janela é estreita, e a face é um pouco mais
/// escura que o #333333 do desenho, onde ela nem existia. O marinho puro fica
/// no que não é texto nem contorno: o ligado e o item escolhido.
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
    primary: Color(0xFF6F8FF7),
    onPrimary: Color(0xFF101010),
    secondaryContainer: Color(0xFF000080),
    onSecondaryContainer: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFF000080),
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
    paperInk: Color(0xFFE0E0E0),
    cursor: Color(0xFFE0E0E0),
    selection: Color(0x885A7BD8),
    focusRing: Color(0xFFE6E6E6),
    bevelLight: Color(0xFF5A5A5A),
    bevelDark: Color(0xFF151515),
    danger: Color(0xFFFF8080),
    // A Revisão: o azul e o vermelho da paleta de 16 cores, clareados para os
    // ícones; a página usa o par do claro, invertido (D-074).
    changeInsert: Color(0xFF9C9CFF),
    changeDelete: Color(0xFFFF8080),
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
