// As famílias de tema (C9.5, D-105). Composite pequeno: a família agrupa a
// variante clara e a escura, e quem desenha só vê um QuillTokens.
import 'package:flutter/material.dart' show Brightness;

import '../tokens.dart';
import 'alto_contraste.dart';
import 'classico97.dart';
import 'classico97_escuro.dart';
import 'claro.dart';
import 'escuro.dart';
import 'sepia.dart';
import 'sepia_escuro.dart';

/// O modo do tema: as três escolhas do botão.
enum QuillThemeMode { claro, escuro, sistema }

/// Uma família: as duas variantes de um tema. Os ids das variantes são os de
/// sempre ('claro', 'escuro', 'sepia'...).
class ThemeFamily {
  const ThemeFamily({
    required this.id,
    required this.light,
    required this.dark,
  });

  /// "moderno", "sepia", "altoContraste" ou "classico97".
  final String id;
  final QuillTokens light, dark;

  QuillTokens variant(Brightness b) => b == Brightness.dark ? dark : light;
}

const moderno = ThemeFamily(id: 'moderno', light: claro, dark: escuro);

/// Na ordem do menu e das preferências. A primeira é o padrão.
final themeFamilies = <ThemeFamily>[
  moderno,
  ThemeFamily(id: 'sepia', light: sepia, dark: sepiaEscuro),
  const ThemeFamily(
    id: 'altoContraste',
    light: altoContrasteClaro,
    dark: altoContrasteEscuro,
  ),
  ThemeFamily(id: 'classico97', light: classico97, dark: classico97Escuro),
];

/// O ciclo do papel do modo zen. O Clássico 97 fica de fora: o zen não tem
/// controles com bisel.
const _zenCycle = ['sepia', 'moderno', 'altoContraste'];

/// A família seguinte no ciclo do zen (de fora dele, volta ao começo).
String nextZenFamily(String id) =>
    _zenCycle[(_zenCycle.indexOf(id) + 1) % _zenCycle.length];

/// A família de um id (a primeira, se não existe).
ThemeFamily familyById(String id) =>
    themeFamilies.firstWhere((f) => f.id == id, orElse: () => moderno);

/// A família de uma variante (ou de uma cópia dela, pelo id).
ThemeFamily familyOf(QuillTokens variant) => themeFamilies.firstWhere(
  (f) => f.light.id == variant.id || f.dark.id == variant.id,
  orElse: () => moderno,
);

/// O tema da tela. Função pura: o modo é a Strategy que escolhe o brilho, e o
/// do sistema só vale quando é ele o escolhido.
QuillTokens resolveTheme(
  String family,
  QuillThemeMode mode,
  Brightness system,
) => familyById(family).variant(switch (mode) {
  QuillThemeMode.claro => Brightness.light,
  QuillThemeMode.escuro => Brightness.dark,
  QuillThemeMode.sistema => system,
});

/// A família e o modo de uma variante: o que o 'tema' das preferências até a
/// Etapa 8 dizia. Um id desconhecido vira o padrão de uma instalação nova.
({String family, QuillThemeMode mode}) migrateThemeId(String old) {
  for (final f in themeFamilies) {
    if (f.light.id == old) return (family: f.id, mode: QuillThemeMode.claro);
    if (f.dark.id == old) return (family: f.id, mode: QuillThemeMode.escuro);
  }
  return (family: moderno.id, mode: QuillThemeMode.sistema);
}
