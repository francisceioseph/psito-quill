// Os átomos da Etapa 1 da Fase 2B (D-042): o ligado tonal, o ícone
// preenchido, e os átomos novos (WSegmented, WSwitch, WSlider, WChip), nos
// três temas, pelo mouse, pelo teclado e pelo leitor de tela.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ui/atoms/w_button.dart';
import 'package:psito_quill/src/ui/atoms/w_chip.dart';
import 'package:psito_quill/src/ui/atoms/w_segmented.dart';
import 'package:psito_quill/src/ui/atoms/w_slider.dart';
import 'package:psito_quill/src/ui/atoms/w_switch.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';
import 'package:psito_quill/src/ui/tokens/tokens.dart';

import 'helpers.dart';

void main() {
  for (final theme in builtInThemes) {
    final themeId = theme.id;

    group('Átomos interativos por tema ($themeId)', () {
      testWidgets('WToggle ligado: tonal e com o ícone preenchido ($themeId)', (
        tester,
      ) async {
        await tester.pumpWidget(
          themed(
            Center(
              child: WToggle(
                icon: Icons.format_bold,
                label: 'N',
                value: true,
                onPressed: () {},
              ),
            ),
            theme,
          ),
        );

        final icon = tester.widget<Icon>(find.byType(Icon));
        if (theme.component == ComponentStyle.modern) {
          expect(icon.fill, 1);
          expect(icon.color, theme.colors.onSecondaryContainer);
          final box =
              tester
                      .widget<AnimatedContainer>(find.byType(AnimatedContainer))
                      .decoration!
                  as BoxDecoration;
          expect(box.color, theme.colors.secondaryContainer);
        }

        expect(
          tester.getSize(find.byType(AnimatedContainer)).height,
          theme.density.control,
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('WSegmented escolhe pelo clique e pelo teclado ($themeId)', (
        tester,
      ) async {
        var selectedValue = 'texto';

        await tester.pumpWidget(
          themed(
            StatefulBuilder(
              builder: (context, setState) => Center(
                child: WSegmented<String>(
                  label: 'Seção',
                  segments: const [
                    WSegment('texto', 'Texto'),
                    WSegment('paragrafo', 'Parágrafo'),
                    WSegment('pagina', 'Página'),
                  ],
                  selected: selectedValue,
                  onChanged: (valueChanged) =>
                      setState(() => selectedValue = valueChanged),
                ),
              ),
            ),
            theme,
          ),
        );

        expect(
          tester.getSemantics(find.bySemanticsLabel('Texto')),
          isSemantics(isSelected: true, isInMutuallyExclusiveGroup: true),
        );

        await tester.tap(find.text('Página'));
        await tester.pump();
        expect(selectedValue, 'pagina');

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();

        expect(selectedValue, 'paragrafo');
        expect(
          tester.getSemantics(find.bySemanticsLabel('Parágrafo')),
          isSemantics(isSelected: true),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets(
        'WSwitch liga pelo clique e pelo Espaço, e diz o estado ($themeId)',
        (tester) async {
          var enabled = false;

          await tester.pumpWidget(
            themed(
              StatefulBuilder(
                builder: (context, setState) => Center(
                  child: WSwitch(
                    label: 'Reduzir movimento',
                    value: enabled,
                    onChanged: (valueChanged) =>
                        setState(() => enabled = valueChanged),
                  ),
                ),
              ),
              theme,
            ),
          );

          expect(
            tester.getSemantics(find.byType(WSwitch)),
            isSemantics(
              label: 'Reduzir movimento',
              hasToggledState: true,
              isToggled: false,
            ),
          );

          await tester.tap(find.byType(WSwitch));
          await tester.pumpAndSettle();
          expect(enabled, isTrue);

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pumpAndSettle();
          expect(enabled, isFalse);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'WSlider muda pelas setas e só avisa o fim ao soltar ($themeId)',
        (tester) async {
          var zoomValue = 100.0;
          double? finalValue;

          await tester.pumpWidget(
            themed(
              StatefulBuilder(
                builder: (context, setState) => Center(
                  child: WSlider(
                    label: 'Zoom',
                    value: zoomValue,
                    min: 20,
                    max: 500,
                    divisions: 48,
                    valueLabel: '${zoomValue.round()} %',
                    onChanged: (valueChanged) =>
                        setState(() => zoomValue = valueChanged),
                    onChangeEnd: (valueChanged) => finalValue = valueChanged,
                  ),
                ),
              ),
              theme,
            ),
          );

          await tester.drag(find.byType(Slider), const Offset(30, 0));
          await tester.pumpAndSettle();

          expect(zoomValue, greaterThan(100));
          expect(finalValue, zoomValue);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets('WChip é um botão com estado de escolhido ($themeId)', (
        tester,
      ) async {
        var taps = 0;

        await tester.pumpWidget(
          themed(
            Center(
              child: WChip(
                label: 'Com serifa',
                selected: true,
                onPressed: () => taps++,
              ),
            ),
            theme,
          ),
        );

        await tester.tap(find.byType(WChip));
        expect(taps, 1);
        expect(
          tester.getSemantics(find.byType(WChip)),
          isSemantics(label: 'Com serifa', isButton: true, isSelected: true),
        );
        expect(tester.getSize(find.byType(AnimatedContainer)).height, 28);
        expect(tester.takeException(), isNull);
      });
    });
  }

  group('Densidade confortável (44 px)', () {
    testWidgets(
      'aumenta o tamanho do botão e o ícone para densidade confortável',
      (tester) async {
        final comfortableTheme = claro.copyWith(
          density: QuillDensity.comfortable,
        );

        await tester.pumpWidget(
          themed(
            Center(
              child: WButton(
                icon: Icons.save,
                label: 'Salvar',
                onPressed: () {},
              ),
            ),
            comfortableTheme,
          ),
        );

        expect(
          tester.getSize(find.byType(AnimatedContainer)),
          const Size(44, 44),
        );
        expect(tester.widget<Icon>(find.byType(Icon)).size, 24);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
