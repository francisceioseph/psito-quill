// As famílias de tema e o modo (Etapa 9 dos ajustes, C9.5 e C9.4).
@Tags(['vermelho'])
library;

import 'package:flutter/material.dart' show Brightness, HSLColor, Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ui/tokens/themes/families.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';
import 'package:psito_quill/src/ui/tokens/tokens.dart';

int _rgb(Color c) => c.toARGB32() & 0xFFFFFF;

void main() {
  test(
    'Toda família tem as duas variantes: o claro com o brilho claro, o '
    'escuro com o brilho escuro, o mesmo component, radius, font e density',
    () {
      expect(
        [for (final f in themeFamilies) f.id],
        ['moderno', 'sepia', 'altoContraste', 'classico97'],
      );
      for (final f in themeFamilies) {
        expect(f.light.brightness, Brightness.light, reason: f.id);
        expect(f.dark.brightness, Brightness.dark, reason: f.id);
        expect(f.dark.component, f.light.component, reason: f.id);
        expect(f.dark.radius, f.light.radius, reason: f.id);
        expect(f.dark.font, f.light.font, reason: f.id);
        expect(f.dark.density, f.light.density, reason: f.id);
      }
    },
  );

  test('Os ids das variantes são únicos, e toda variante está em uma família '
      'só', () {
    final ids = [for (final t in builtInThemes) t.id];
    expect(ids, hasLength(8));
    expect(ids.toSet(), hasLength(8));
    for (final t in builtInThemes) {
      final homes = themeFamilies.where(
        (f) => f.light.id == t.id || f.dark.id == t.id,
      );
      expect(homes, hasLength(1), reason: t.id);
      expect(familyOf(t).id, homes.single.id, reason: t.id);
    }
  });

  test('resolveTheme: o Sépia em escuro dá o sepiaEscuro; em sistema com o '
      'sistema escuro, também; em sistema com o claro, o sepia', () {
    String id(QuillThemeMode mode, Brightness system) =>
        resolveTheme('sepia', mode, system).id;
    expect(id(QuillThemeMode.escuro, Brightness.light), 'sepiaEscuro');
    expect(id(QuillThemeMode.sistema, Brightness.dark), 'sepiaEscuro');
    expect(id(QuillThemeMode.sistema, Brightness.light), 'sepia');
    expect(id(QuillThemeMode.claro, Brightness.dark), 'sepia');
  });

  test('migrateThemeId: o tema antigo vira a família e o modo dele', () {
    const table = {
      'claro': ('moderno', QuillThemeMode.claro),
      'escuro': ('moderno', QuillThemeMode.escuro),
      'sepia': ('sepia', QuillThemeMode.claro),
      'altoContrasteEscuro': ('altoContraste', QuillThemeMode.escuro),
      'altoContrasteClaro': ('altoContraste', QuillThemeMode.claro),
      'classico97': ('classico97', QuillThemeMode.claro),
      'nao-existe': ('moderno', QuillThemeMode.sistema),
    };
    for (final MapEntry(key: old, value: want) in table.entries) {
      final got = migrateThemeId(old);
      expect((got.family, got.mode), want, reason: old);
    }
  });

  test('enginePaper: para toda família, o esquema do escuro é o do claro da '
      'mesma família, e a inversão leva ao papel do escuro', () {
    expect(themeFamilies, hasLength(4));
    for (final f in themeFamilies) {
      final light = enginePaper(f.light), dark = enginePaper(f.dark);
      expect(light.invert, isNull, reason: f.id);
      expect(dark.scheme, f.light.paperScheme, reason: f.id);
      expect(dark.invert!.paper, _rgb(f.dark.colors.paper), reason: f.id);
      expect(dark.invert!.ink, _rgb(f.dark.colors.paperInk), reason: f.id);
      expect(dark.invert!.source, _rgb(f.light.colors.paper), reason: f.id);
    }
  });

  test('O Clássico 97 escuro e o Sépia escuro entram no builtInThemes (e assim '
      'em todos os contrastes do tokens_test)', () {
    for (final id in ['classico97Escuro', 'sepiaEscuro']) {
      expect(themeById(id).id, id);
      expect(themeById(id).brightness, Brightness.dark, reason: id);
    }
  });

  test('O Sépia escuro é quente: o matiz da surface e do paper fica entre 20° '
      'e 50°, e nenhuma cor da paleta é azul, salvo as da Revisão e das '
      'etiquetas', () {
    final t = themeById('sepiaEscuro');
    expect(t.id, 'sepiaEscuro');
    final c = t.colors;
    for (final (what, color) in [('surface', c.surface), ('paper', c.paper)]) {
      expect(
        HSLColor.fromColor(color).hue,
        inInclusiveRange(20, 50),
        reason: what,
      );
    }
    final blue = [
      for (final (what, color) in _palette(c))
        if (_isBlue(color)) what,
    ];
    expect(blue, isEmpty);
  });
}

bool _isBlue(Color color) {
  final hsl = HSLColor.fromColor(color);
  return hsl.saturation > 0.15 && hsl.hue >= 180 && hsl.hue <= 270;
}

/// As cores da interface e do papel (a Revisão e as etiquetas ficam de fora).
List<(String, Color)> _palette(QuillColors c) => [
  ('surface', c.surface),
  ('surfaceContainerLow', c.surfaceContainerLow),
  ('onSurface', c.onSurface),
  ('onSurfaceVariant', c.onSurfaceVariant),
  ('outlineVariant', c.outlineVariant),
  ('primary', c.primary),
  ('onPrimary', c.onPrimary),
  ('secondaryContainer', c.secondaryContainer),
  ('onSecondaryContainer', c.onSecondaryContainer),
  ('primaryContainer', c.primaryContainer),
  ('onPrimaryContainer', c.onPrimaryContainer),
  ('tertiary', c.tertiary),
  ('tertiaryContainer', c.tertiaryContainer),
  ('onTertiaryContainer', c.onTertiaryContainer),
  ('surfaceLowest', c.surfaceLowest),
  ('surfaceContainer', c.surfaceContainer),
  ('surfaceHigh', c.surfaceHigh),
  ('surfaceHighest', c.surfaceHighest),
  ('outline', c.outline),
  ('backdrop', c.backdrop),
  ('paper', c.paper),
  ('paperInk', c.paperInk),
  ('cursor', c.cursor),
  ('selection', c.selection),
  ('focusRing', c.focusRing),
  ('bevelLight', c.bevelLight),
  ('bevelDark', c.bevelDark),
  ('danger', c.danger),
  ('dangerContainer', c.dangerContainer),
  ('onDangerContainer', c.onDangerContainer),
];
