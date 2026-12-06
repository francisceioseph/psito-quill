import 'package:flutter/material.dart' show Brightness;

import '../tokens.dart';
import 'escuro.dart';
import 'sepia.dart';

/// Sépia escuro. PROVISÓRIO: a Fase 6 da Etapa 9 dá as cores quentes; por
/// ora, as do escuro com a forma do Sépia.
final sepiaEscuro = QuillTokens(
  id: 'sepiaEscuro',
  brightness: Brightness.dark,
  component: sepia.component,
  paperScheme: 'PsitoQuillSepiaEscuro',
  radius: sepia.radius,
  font: sepia.font,
  density: sepia.density,
  colors: escuro.colors,
);
