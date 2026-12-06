// As famílias e o modo na tela (C9.5, D-105): o sistema, o botão escuro, o zen
// e as escolhas do menu.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/atoms/w_button.dart';
import 'package:psito_quill/src/ui/organisms/classic_bars.dart';
import 'package:psito_quill/src/ui/organisms/ribbon.dart';
import 'package:psito_quill/src/ui/pages/editor_page.dart';
import 'package:psito_quill/src/ui/tokens/themes/families.dart';
import 'package:psito_quill/src/ui/tokens/tokens.dart';

import '../support/harness.dart';

void main() {
  Harness? current;
  tearDown(() {
    current?.dispose();
    current = null;
  });

  Future<Harness> pumpApp(
    WidgetTester tester, {
    required void Function(Settings) choose,
    Brightness system = Brightness.light,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1500, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher
      ..localesTestValue = [const Locale('pt', 'BR')]
      ..platformBrightnessTestValue = system;
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    final h = current = Harness();
    h.kit.bodyParagraphs = ['O gato.'];
    h.settings.inspector = false;
    choose(h.settings);
    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
      ),
    );
    h.doc.open('/livro/cap.odt');
    await tester.pumpAndSettle();
    h.kit.unoCommands.clear();
    return h;
  }

  String themeOnScreen(WidgetTester tester) =>
      QuillTokens.of(tester.element(find.byType(Scaffold).first)).id;

  int paperChanges(Harness h) =>
      h.kit.unoCommands.where((c) => c == '.uno:ChangeTheme').length;

  Future<void> systemTurns(WidgetTester tester, Brightness b) async {
    tester.platformDispatcher.platformBrightnessTestValue = b;
    await tester.pumpAndSettle();
  }

  testWidgets('Dado o modo sistema e o app aberto, quando o sistema passa a '
      'escuro, então o tema da tela é o escuro da família e o papel é trocado '
      'uma vez', (tester) async {
    final h = await pumpApp(
      tester,
      choose: (s) => s
        ..themeFamily = 'moderno'
        ..themeMode = QuillThemeMode.sistema,
    );
    expect(themeOnScreen(tester), 'claro');

    await systemTurns(tester, Brightness.dark);

    expect(themeOnScreen(tester), 'escuro');
    expect(paperChanges(h), 1);
  });

  testWidgets('Dado o modo claro, quando o sistema muda, então nada muda e o '
      'papel não é trocado', (tester) async {
    final h = await pumpApp(
      tester,
      choose: (s) => s
        ..themeFamily = 'moderno'
        ..themeMode = QuillThemeMode.claro,
    );

    await systemTurns(tester, Brightness.dark);

    expect(themeOnScreen(tester), 'claro');
    expect(paperChanges(h), 0);
  });

  testWidgets('Dado o Sépia claro, quando aperto o botão escuro da faixa, '
      'então o tema é o Sépia escuro', (tester) async {
    final h = await pumpApp(tester, choose: (s) => s.useTheme('sepia'));

    await tester.tap(find.widgetWithIcon(WToggle, Symbols.dark_mode_rounded));
    await tester.pumpAndSettle();

    expect(themeOnScreen(tester), 'sepiaEscuro');
    expect(h.settings.themeFamily, 'sepia');
    expect(h.settings.themeMode, QuillThemeMode.escuro);
  });

  testWidgets('Dado o zen, quando aperto o botão do papel, então a família do '
      'zen cicla Sépia → Moderno → Alto contraste, e o modo não muda', (
    tester,
  ) async {
    final h = await pumpApp(
      tester,
      choose: (s) => s
        ..themeFamily = 'moderno'
        ..themeMode = QuillThemeMode.claro
        ..zenFamily = 'sepia',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.f11);
    await tester.pump();

    final seen = <String>[];
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Papel'));
      await tester.pump();
      seen.add(h.settings.zenFamily);
    }

    expect(seen, ['moderno', 'altoContraste', 'sepia']);
    expect(h.settings.themeMode, QuillThemeMode.claro);
    expect(h.settings.themeFamily, 'moderno');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('O menu Exibir › Tema mostra as quatro famílias e os três modos, '
      'com o escolhido marcado', (tester) async {
    await pumpApp(tester, choose: (s) => s.useTheme('classico97'));
    if (find.text('Tema').evaluate().isEmpty) {
      await tester.tap(find.text('Exibir'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Tema'));
    await tester.pumpAndSettle();

    const families = ['Moderno', 'Sépia', 'Alto contraste', 'Clássico 97'];
    const modes = ['Claro', 'Escuro', 'Seguir o sistema'];
    final checked = <String>[];
    for (final label in [...families, ...modes]) {
      final item = find.widgetWithText(MenuItemButton, label);
      expect(item, findsOneWidget, reason: label);
      final mark = find.descendant(
        of: item,
        matching: find.byIcon(Symbols.check_rounded),
      );
      if (mark.evaluate().isNotEmpty) checked.add(label);
    }
    expect(checked, ['Clássico 97', 'Claro']);
  });

  // Achado na Fase 5: o id do tema não muda do "claro" ao "sistema" com o
  // sistema claro, e a faixa é memoizada (D-037).
  testWidgets('Dado o menu Tema já visto, quando o modo passa a "sistema" e a '
      'tela não muda, então a marca acompanha', (tester) async {
    final h = await pumpApp(tester, choose: (s) => s.useTheme('classico97'));
    bool checked() {
      final menu = tester.widget<ClassicMenuBar>(find.byType(ClassicMenuBar));
      final theme = menu.extraMenus.single as SubmenuButton;
      final item = theme.menuChildren.whereType<MenuItemButton>().last;
      return (item.leadingIcon! as Icon).icon == Symbols.check_rounded;
    }

    expect(checked(), isFalse);

    h.settings.themeMode = QuillThemeMode.sistema;
    await tester.pumpAndSettle();

    expect(themeOnScreen(tester), 'classico97');
    expect(checked(), isTrue);
  });

  testWidgets('A paleta acha "Modo escuro" e "Seguir o sistema"', (
    tester,
  ) async {
    await pumpApp(tester, choose: (s) => s.useTheme('claro'));
    final commands = tester.widget<Ribbon>(find.byType(Ribbon)).commands;
    final ids = commands.all.map((c) => c.id);
    expect(
      ids,
      containsAll([
        for (final f in ['moderno', 'sepia', 'altoContraste', 'classico97'])
          'tema.familia.$f',
        'tema.modo.claro',
        'tema.modo.escuro',
        'tema.modo.sistema',
      ]),
    );

    for (final label in ['Modo escuro', 'Seguir o sistema']) {
      (tester.state(find.byType(EditorPage)) as dynamic).openPalette();
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, label);
      await tester.pumpAndSettle();
      expect(find.text(label), findsWidgets, reason: label);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    }
  });
}
