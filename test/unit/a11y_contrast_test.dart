// A auditoria de acessibilidade (Etapa 12, D-109): o contraste de cada par de
// cor dos tokens, em cada variante de cada família (WCAG 2.2: 1.4.3, 4,5:1 para
// o texto; 1.4.11, 3:1 para o que não é texto). O desligado é isento (1.4.3).
library;

import 'dart:math';

import 'package:flutter/material.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';
import 'package:psito_quill/src/ui/tokens/tokens.dart';

double _lin(double c) =>
    c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4).toDouble();
double _lum(Color c) =>
    0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b);

/// A razão de contraste da WCAG entre duas cores.
double contrast(Color a, Color b) {
  final x = _lum(a), y = _lum(b);
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

/// Os pares conferidos: nome → (primeiro plano, fundo, mínimo).
Map<String, (Color, Color, double)> pairsOf(QuillColors c) => {
  'onSurface/surface': (c.onSurface, c.surface, 4.5),
  'onSurface/surfaceContainerLow': (c.onSurface, c.surfaceContainerLow, 4.5),
  'onSurface/surfaceContainer': (c.onSurface, c.surfaceContainer, 4.5),
  'onSurface/surfaceHigh': (c.onSurface, c.surfaceHigh, 4.5),
  'onSurfaceVariant/surface': (c.onSurfaceVariant, c.surface, 4.5),
  'onSurfaceVariant/surfaceContainerLow': (
    c.onSurfaceVariant,
    c.surfaceContainerLow,
    4.5,
  ),
  'onPrimary/primary': (c.onPrimary, c.primary, 4.5),
  'onSecondaryContainer/secondaryContainer': (
    c.onSecondaryContainer,
    c.secondaryContainer,
    4.5,
  ),
  'onPrimaryContainer/primaryContainer': (
    c.onPrimaryContainer,
    c.primaryContainer,
    4.5,
  ),
  'onTertiaryContainer/tertiaryContainer': (
    c.onTertiaryContainer,
    c.tertiaryContainer,
    4.5,
  ),
  'onDangerContainer/dangerContainer': (
    c.onDangerContainer,
    c.dangerContainer,
    4.5,
  ),
  'paperInk/paper': (c.paperInk, c.paper, 4.5),
  'danger/surface (texto)': (c.danger, c.surface, 4.5),
  'primary/surface (texto)': (c.primary, c.surface, 4.5),
  'changeInsert/paper': (c.changeInsert, c.paper, 4.5),
  'changeDelete/paper': (c.changeDelete, c.paper, 4.5),
  'focusRing/surface (3:1)': (c.focusRing, c.surface, 3),
  'focusRing/surfaceContainerLow (3:1)': (
    c.focusRing,
    c.surfaceContainerLow,
    3,
  ),
  'primary/surface (3:1)': (c.primary, c.surface, 3),
  'cursor/paper (3:1)': (c.cursor, c.paper, 3),
  'outline/surface (3:1)': (c.outline, c.surface, 3),
};

/// O que falha hoje e está dito em `docs/ACESSIBILIDADE.md`. Cada linha tem o
/// motivo; uma linha que passa a passar sai da lista (o teste cobra).
const knownGaps = <String, String>{
  // O limite de um botão do Clássico 97 é o bisel (bevelLight e bevelDark),
  // não o `outline`: a peça se identifica pelo relevo e pelo rótulo.
  'classico97|outline/surface (3:1)': 'o bisel é o limite, não o outline',
  'classico97Escuro|outline/surface (3:1)': 'o bisel é o limite, não o outline',
};

void main() {
  test('Todo par de cor de toda variante passa, fora as lacunas ditas', () {
    final failing = <String>{};
    for (final t in builtInThemes) {
      pairsOf(t.colors).forEach((name, p) {
        if (contrast(p.$1, p.$2) < p.$3) failing.add('${t.id}|$name');
      });
    }
    expect(
      failing.difference(knownGaps.keys.toSet()),
      isEmpty,
      reason: 'um par abaixo do mínimo que a auditoria não diz',
    );
    expect(
      knownGaps.keys.toSet().difference(failing),
      isEmpty,
      reason: 'uma lacuna que já passa: tire da lista',
    );
  });

  test('As oito variantes estão no teste', () {
    expect(builtInThemes, hasLength(8));
  });
}
