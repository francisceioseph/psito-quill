import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ui/atoms/bevel_decoration.dart';
import 'package:psito_quill/src/ui/atoms/w_button.dart';
import 'package:psito_quill/src/ui/atoms/w_dropdown.dart';
import 'package:psito_quill/src/ui/atoms/w_label.dart';
import 'package:psito_quill/src/ui/molecules/swatch_row.dart';
import 'package:psito_quill/src/ui/molecules/w_list_row.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';
import 'package:psito_quill/src/ui/tokens/tokens.dart';

import '../support/bevel_atoms.dart';
import '../support/classic_sentinel.dart';
import '../support/real_fonts.dart';
import 'helpers.dart';

/// Os temas de verdade e um com o estilo bisel (o do 97, que entra na Fase 2),
/// para a Strategy do ComponentStyle ser exercitada desde já.
final themes = [
  ...builtInThemes,
  claro.copyWith(component: ComponentStyle.bevel),
];

void main() {
  // As fontes de verdade entram no setUpAll: ler arquivo dentro de um
  // testWidgets nunca termina (o relógio dele é falso).
  group('o bisel escuro', () {
    setUpAll(loadRealFonts);

    testWidgets('No Clássico 97 escuro, nenhum átomo de bisel pinta #FFFFFF '
        'nem #C0C0C0', (tester) async {
      final dark = themeById('classico97Escuro');
      expect(dark.id, 'classico97Escuro', reason: 'a variante existe');
      final theme = withSentinelText(dark);
      final painted = <String>[];
      for (final MapEntry(key: name, value: atom) in bevelAtoms().entries) {
        final n = await classicWhitesOf(tester, atom, theme);
        if (n.white + n.silver > 0) {
          painted.add('$name: branco ${n.white}, #C0C0C0 ${n.silver}');
        }
      }
      expect(painted, isEmpty);
    });
  });

  for (final id in ['classico97', 'classico97Escuro']) {
    testWidgets('No Clássico 97, o item escolhido de um menu e de uma WListRow '
        'tem o fundo marinho ($id)', (tester) async {
      final t = themeById(id);
      expect(t.id, id, reason: 'a variante existe');
      final menu = t.toThemeData().menuButtonTheme.style!;
      expect(
        menu.backgroundColor?.resolve({WidgetState.hovered}),
        t.colors.primaryContainer,
        reason: 'o item do menu sob o mouse',
      );
      expect(
        menu.foregroundColor?.resolve({WidgetState.hovered}),
        t.colors.onPrimaryContainer,
      );
      await tester.pumpWidget(
        themed(
          const WListRow(
            semanticLabel: 'linha',
            selected: true,
            child: Text('linha'),
          ),
          t,
        ),
      );
      final boxes = tester.widgetList<DecoratedBox>(
        find.ancestor(
          of: find.text('linha'),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect(
        boxes.map((b) => (b.decoration as BoxDecoration).color),
        contains(t.colors.primaryContainer),
      );
    });
  }

  testWidgets('No Clássico 97, a SwatchRow monta sem derrubar a tela', (
    tester,
  ) async {
    await tester.pumpWidget(
      themed(
        SizedBox(
          width: 240,
          child: SwatchRow(
            swatches: [
              (rgb: 0x336699, label: 'azul', selected: false, onPressed: () {}),
            ],
          ),
        ),
        themeById('classico97'),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  for (final t in builtInThemes) {
    testWidgets('WLabel: meta usa o bodySmall na cor apagada, group usa o '
        'group, text usa o body (${t.id})', (tester) async {
      await tester.pumpWidget(
        themed(
          const Column(
            children: [
              WLabel('texto'),
              WLabel('apoio', role: WLabelRole.meta),
              WLabel('grupo', role: WLabelRole.group),
              WLabel('erro', role: WLabelRole.meta, tone: WLabelTone.danger),
            ],
          ),
          t,
        ),
      );
      TextStyle style(String s) => tester.widget<Text>(find.text(s)).style!;
      expect(style('texto').fontSize, t.font.body.fontSize);
      expect(style('texto').color, t.colors.onSurface);
      expect(style('apoio').fontSize, t.font.bodySmall.fontSize);
      expect(style('apoio').color, t.colors.onSurfaceVariant);
      expect(style('grupo').fontSize, t.font.group.fontSize);
      expect(style('grupo').fontWeight, FontWeight.w600);
      expect(style('grupo').color, t.colors.onSurfaceVariant);
      expect(style('erro').color, t.colors.danger, reason: 'o tom manda');
    });
  }

  for (final t in themes) {
    final name = '${t.id}/${t.component.name}';

    testWidgets('WButton aperta pelo mouse e pelo teclado ($name)', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        themed(
          Center(
            child: WButton(
              icon: Icons.save_outlined,
              label: 'Salvar',
              onPressed: () => taps++,
            ),
          ),
          t,
        ),
      );

      await tester.tap(find.byType(WButton));
      await tester.pump();
      expect(taps, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(taps, 2);
    });

    testWidgets('WToggle diz ao leitor de tela se está ligado ($name)', (
      tester,
    ) async {
      await tester.pumpWidget(
        themed(
          Center(
            child: WToggle(
              icon: Icons.format_bold,
              label: 'Negrito',
              value: true,
              onPressed: () {},
            ),
          ),
          t,
        ),
      );

      expect(
        tester.getSemantics(find.byType(WToggle)),
        matchesSemantics(
          label: 'Negrito',
          isButton: true,
          hasToggledState: true,
          isToggled: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
    });

    testWidgets('botão desligado não dispara ação e marca semântica ($name)', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        themed(
          const Center(
            child: WButton(
              icon: Icons.save_outlined,
              label: 'Salvar',
              onPressed: null,
            ),
          ),
          t,
        ),
      );

      await tester.tap(find.byType(WButton), warnIfMissed: false);
      await tester.pump();
      expect(taps, 0);

      expect(
        tester.getSemantics(find.byType(WButton)),
        isSemantics(
          label: 'Salvar',
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
        ),
      );
    });

    testWidgets('as cores vêm dos tokens ($name)', (tester) async {
      await tester.pumpWidget(
        themed(
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              WLabel('alerta', tone: WLabelTone.danger),
              WLabel('normal'),
            ],
          ),
          t,
        ),
      );

      final dangerText = tester.widget<Text>(find.text('alerta'));
      expect(dangerText.style?.color, t.colors.danger);

      final normalText = tester.widget<Text>(find.text('normal'));
      expect(normalText.style?.color, t.colors.onSurface);
    });
  }

  testWidgets('bisel ligado inverte as bordas (afundado)', (tester) async {
    final bevel = claro.copyWith(component: ComponentStyle.bevel);

    bool sunken() {
      final toggle = find.byType(WToggle);
      final container = tester.widget<AnimatedContainer>(
        find.descendant(of: toggle, matching: find.byType(AnimatedContainer)),
      );
      final d = container.decoration!;
      // Em repouso o botão de ícone do 97 é plano (sem bisel).
      return d is BevelDecoration && d.sunken;
    }

    await tester.pumpWidget(
      themed(
        Center(
          child: WToggle(
            icon: Icons.format_bold,
            label: 'N',
            value: false,
            onPressed: () {},
          ),
        ),
        bevel,
      ),
    );
    expect(sunken(), isFalse);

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
        bevel,
      ),
    );
    expect(sunken(), isTrue);
  });

  testWidgets('WDropdown mostra o valor atual, abre e escolhe; o menu fecha', (
    tester,
  ) async {
    double? chosen;
    var closed = 0;

    await tester.pumpWidget(
      themed(
        Center(
          child: WDropdown<double>(
            label: 'Tamanho',
            text: '12',
            items: const [WDropdownItem(10, '10'), WDropdownItem(14, '14')],
            onSelected: (v) => chosen = v,
            onClosed: () => closed++,
          ),
        ),
        claro,
      ),
    );

    expect(find.text('12'), findsOneWidget);

    await tester.tap(find.text('12'));
    await tester.pumpAndSettle();
    expect(find.text('14'), findsOneWidget);

    await tester.tap(find.text('14'));
    await tester.pumpAndSettle();

    expect(chosen, 14);
    expect(closed, 1);
    expect(find.text('10'), findsNothing);
  });

  testWidgets('WDropdown desligado não abre', (tester) async {
    await tester.pumpWidget(
      themed(
        const Center(
          child: WDropdown<int>(
            label: 'Fonte',
            text: 'Serif',
            items: [WDropdownItem(1, 'Um')],
            onSelected: null,
          ),
        ),
        claro,
      ),
    );

    await tester.tap(find.text('Serif'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Um'), findsNothing);
  });

  testWidgets(
    'WTextButton: a aba atual é "selecionada" para o leitor de tela',
    (tester) async {
      await tester.pumpWidget(
        themed(
          Row(
            children: [
              WTextButton(label: 'Arquivo', onPressed: () {}),
              WTextButton(label: 'Início', selected: true, onPressed: () {}),
            ],
          ),
          claro,
        ),
      );

      expect(
        tester.getSemantics(find.bySemanticsLabel('Início')),
        isSemantics(label: 'Início', isButton: true, isSelected: true),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Arquivo')),
        isSemantics(label: 'Arquivo', isButton: true, isSelected: false),
      );
    },
  );

  testWidgets('OnAccent põe a letra do destaque (branca sobre o azul do 97)', (
    tester,
  ) async {
    await tester.pumpWidget(
      themed(
        const Center(child: OnAccent(child: WLabel('escolhida'))),
        classico97,
      ),
    );
    final text = tester.widget<Text>(find.text('escolhida'));
    expect(text.style?.color, classico97.colors.onSecondaryContainer);
    expect(text.style?.color, const Color(0xFFFFFFFF));
  });
}
