import 'package:flutter/material.dart' show Brightness;

import '../tokens.dart';
import 'classico97.dart';
import 'escuro.dart';

/// Clássico 97 escuro. PROVISÓRIO: a Fase 6 da Etapa 9 dá o carvão e o
/// marinho; por ora, as cores do escuro com a forma do Clássico.
final classico97Escuro = QuillTokens(
  id: 'classico97Escuro',
  brightness: Brightness.dark,
  component: classico97.component,
  paperScheme: 'PsitoQuillClassicoEscuro',
  radius: classico97.radius,
  font: classico97.font,
  density: classico97.density,
  colors: escuro.colors,
);
