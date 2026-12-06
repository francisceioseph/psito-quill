// ESQUELETO da Fase 2 da Etapa 9: só o que os testes precisam para compilar.
// A Fase 5 escreve de verdade.
import 'package:flutter/material.dart' show Brightness;

import '../tokens.dart';
import 'claro.dart';
import 'escuro.dart';

enum QuillThemeMode { claro, escuro, sistema }

class ThemeFamily {
  const ThemeFamily({
    required this.id,
    required this.light,
    required this.dark,
    this.zen = true,
  });
  final String id;
  final QuillTokens light, dark;
  final bool zen;
  QuillTokens variant(Brightness b) => b == Brightness.dark ? dark : light;
}

const themeFamilies = <ThemeFamily>[
  ThemeFamily(id: 'moderno', light: claro, dark: escuro),
];

ThemeFamily familyById(String id) => themeFamilies.first;

ThemeFamily familyOf(QuillTokens variant) => themeFamilies.first;

QuillTokens resolveTheme(
  String family,
  QuillThemeMode mode,
  Brightness system,
) => claro;

({String family, QuillThemeMode mode}) migrateThemeId(String old) =>
    (family: '', mode: QuillThemeMode.claro);
