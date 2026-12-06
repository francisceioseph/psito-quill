// Todo texto da interface com um tamanho e a fonte do tema (C9.2). As telas
// são as do inventário (test/support/screens.dart). Ficam de fora os ícones e
// as amostras dos cartões de estilo, que são o documento.
@Tags(['vermelho'])
library;

import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:psito_quill/src/ui/atoms/w_button.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';
import 'package:psito_quill/src/ui/tokens/tokens.dart';

import '../support/harness.dart';
import '../support/real_fonts.dart';
import '../support/screens.dart';
import '../support/text_runs.dart';
import 'helpers.dart';

/// Os trechos fora dos tamanhos ou da fonte do tema, um por linha.
List<String> _strange(List<TextRun> runs, QuillFont font) {
  final sizes = fontSizesOf(font);
  return {
    for (final r in runs)
      if (!r.preview &&
          (!sizes.contains(r.size) ||
              (font.family != null &&
                  r.family != font.family &&
                  r.family != font.monoFamily)))
        '${r.size} ${r.family} ${r.origin} "${r.text}"',
  }.toList();
}

void main() {
  setUpAll(loadRealFonts);

  group('Em todas as telas do inventário, todo texto tem um tamanho do '
      'QuillFont do tema e a família do tema', () {
    for (final theme in builtInThemes) {
      for (final screen in inventoryScreens) {
        if (screen.only case final only? when !only(theme.id)) continue;
        testWidgets('${screen.name}, ${theme.id}', (tester) async {
          final h = Harness();
          addTearDown(h.dispose);
          // Os estouros de layout são do teste da mão.
          final before = FlutterError.onError;
          FlutterError.onError = (_) {};
          late final List<TextRun> runs;
          try {
            await pumpScreen(tester, h, screen, theme: theme.id);
            runs = textRunsOn(tester);
          } finally {
            FlutterError.onError = before;
          }
          expect(_strange(runs, theme.font), isEmpty);
        });
      }
    }
  });

  group('A dica usa o texto pequeno e a fonte do tema', () {
    for (final theme in builtInThemes) {
      testWidgets(theme.id, (tester) async {
        await tester.pumpWidget(
          themed(
            Center(
              child: WButton(
                icon: Symbols.save_rounded,
                label: 'Salvar',
                onPressed: () {},
              ),
            ),
            theme,
          ),
        );
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(find.byType(WButton)));
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        final tip = textRunsOn(tester).singleWhere((r) => r.text == 'Salvar');
        expect(
          (
            tip.size,
            theme.font.family == null || tip.family == theme.font.family,
          ),
          (theme.font.bodySmall.fontSize, true),
        );
      });
    }
  });

  testWidgets('O título de um diálogo no Clássico 97 tem 13', (tester) async {
    final h = Harness();
    addTearDown(h.dispose);
    await pumpScreen(
      tester,
      h,
      inventoryScreens.firstWhere((s) => s.name == 'diálogo goals_dialog'),
      theme: 'classico97',
    );
    final title = textRunsOn(tester)
        .firstWhere((r) => r.text.startsWith('Metas de'));
    expect(title.size, 13);
  });
}
