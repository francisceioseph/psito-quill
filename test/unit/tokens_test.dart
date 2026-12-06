import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';
import 'package:psito_quill/src/ui/tokens/tokens.dart';

double _luminance(Color c) => c.computeLuminance();
double contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  for (final t in builtInThemes) {
    group('tema ${t.id}', () {
      test('texto da interface legível (WCAG AA, 4,5:1)', () {
        expect(
          contrast(t.colors.onSurface, t.colors.surface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          contrast(t.colors.onSurface, t.colors.surfaceContainerLow),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          contrast(t.colors.onSurfaceVariant, t.colors.surface),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          contrast(t.colors.onPrimary, t.colors.primary),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('os pares do Material 3 são legíveis (4,5:1)', () {
        final c = t.colors;
        for (final (fg, bg, what) in [
          (c.onSecondaryContainer, c.secondaryContainer, 'ligado'),
          (c.onPrimaryContainer, c.primaryContainer, 'destaque'),
          (c.onTertiaryContainer, c.tertiaryContainer, 'aba de contexto'),
          (c.onDangerContainer, c.dangerContainer, 'erro'),
          (
            c.onSurfaceVariant,
            c.surfaceHighest,
            'texto secundário no tom mais alto',
          ),
          (c.onSurface, c.surfaceLowest, 'campo'),
        ]) {
          expect(contrast(fg, bg), greaterThanOrEqualTo(4.5), reason: what);
        }
      });

      test('o botão cheio aparece na superfície (WCAG 1.4.11, 3:1)', () {
        expect(
          contrast(t.colors.primary, t.colors.surface),
          greaterThanOrEqualTo(3),
        );
      });

      // O bisel desenha o contorno com a luz e a sombra, e não com o outline.
      if (t.component == ComponentStyle.modern) {
        test('o contorno forte aparece na superfície (WCAG 1.4.11, 3:1)', () {
          expect(
            contrast(t.colors.outline, t.colors.surface),
            greaterThanOrEqualTo(3),
          );
        });
      }

      test('tinta no papel com contraste de leitura longa (7:1)', () {
        expect(
          contrast(t.colors.paperInk, t.colors.paper),
          greaterThanOrEqualTo(7),
        );
      });

      if (isHighContrast(t)) {
        test('alto contraste: o texto passa de 7:1 (WCAG AAA)', () {
          final c = t.colors;
          for (final (fg, bg, what) in [
            (c.onSurface, c.surface, 'texto'),
            (c.onSurfaceVariant, c.surface, 'texto secundário'),
            (c.onSurface, c.surfaceContainerLow, 'painel'),
            (c.onPrimary, c.primary, 'botão cheio'),
            (c.onSecondaryContainer, c.secondaryContainer, 'ligado'),
            (c.onPrimaryContainer, c.primaryContainer, 'destaque'),
            (c.onTertiaryContainer, c.tertiaryContainer, 'aba de contexto'),
            (c.onSurfaceVariant, c.surfaceHighest, 'texto no tom mais alto'),
            (c.paperInk, c.paper, 'papel'),
          ]) {
            expect(contrast(fg, bg), greaterThanOrEqualTo(7), reason: what);
          }
          expect(
            contrast(c.outlineVariant, c.surface),
            greaterThanOrEqualTo(7),
            reason: 'as bordas',
          );
          expect(
            contrast(c.focusRing, c.surface),
            greaterThanOrEqualTo(4.5),
            reason: 'o anel de foco',
          );
        });
      }

      test('o cursor aparece no papel', () {
        expect(
          contrast(t.colors.cursor, t.colors.paper),
          greaterThanOrEqualTo(3),
        );
      });

      test('o group tem o tamanho do bodySmall e peso 600, e o body dos '
          'temas modernos é 14', () {
        expect(t.font.group.fontSize, t.font.bodySmall.fontSize);
        expect(t.font.group.fontWeight, FontWeight.w600);
        if (t.component == ComponentStyle.modern) {
          expect(t.font.body.fontSize, 14);
          expect(t.font.bodySmall.fontSize, 13);
        } else {
          // O Clássico 97 continua com os tamanhos dele.
          expect((t.font.body.fontSize, t.font.bodySmall.fontSize), (12, 11));
        }
      });

      test('o ThemeData leva os tokens junto', () {
        expect(
          t.toThemeData().extension<Object>(),
          isNull,
        ); // extensão é por tipo
        expect(t.toThemeData().extensions.values, contains(t));
      });
    });
  }

  test('cada tema tem o seu esquema de papel no LibreOffice', () {
    final names = builtInThemes.map((t) => t.paperScheme).toSet();
    expect(names.length, builtInThemes.length);
    final schemes = paperSchemes(builtInThemes);
    expect(
      schemes.map((s) => s.paper),
      everyElement(lessThanOrEqualTo(0xFFFFFF)),
    );
  });

  test('nenhuma cor literal fora dos arquivos de tema', () {
    // Atomic design com tokens: widgets só leem QuillTokens.
    final literal = RegExp(
      r'Color\(0x|Colors\.[a-z]|Color\.fromARGB|Color\.fromRGBO',
    );
    final offenders = <String>[];
    for (final f in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') ||
          f.path.contains('/tokens/themes/') ||
          f.path.contains('/l10n/gen/')) {
        continue;
      }
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (literal.hasMatch(lines[i])) offenders.add('${f.path}:${i + 1}');
      }
    }
    expect(offenders, isEmpty);
  });

  test('nenhum tamanho de letra literal fora dos arquivos de tema', () {
    // O tamanho é um papel do texto (D-104): os widgets leem os tokens.
    final literal = RegExp(r'fontSize:\s*[0-9]');
    final offenders = <String>[];
    for (final f in Directory(
      'lib/src/ui',
    ).listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.contains('/tokens/')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (literal.hasMatch(lines[i])) offenders.add('${f.path}:${i + 1}');
      }
    }
    expect(offenders, isEmpty);
  });
}
