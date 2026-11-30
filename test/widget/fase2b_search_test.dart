// A busca única (D-050): um campo para o texto e os comandos. As
// ocorrências vêm da cópia, o clique leva a ela, e a cópia sai ao fechar.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/kit/fake/fake_quill_kit.dart';
import 'package:psito_quill/src/ui/organisms/command_palette.dart';
import 'package:psito_quill/src/ui/organisms/find_panel.dart';

import '../support/harness.dart';

void main() {
  late Harness h;
  late FakeQuillKit kit;
  Harness? current;

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1920, 1080));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    h = current = Harness();
    kit = h.kit
      ..bodyParagraphs = const [
        'Ele disse a estrada velha acabou.',
        'Nada aqui.',
        'Na estrada, o posto.',
      ];

    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
      ),
    );
    h.doc.open('/livro/cap.odt');
    await tester.pump();
    await tester.pump();
  }

  tearDown(() {
    current?.dispose();
    current = null;
  });

  Future<void> pressCtrl(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    addTearDown(() => tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft));
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  Future<void> waitForCopyRead(
    WidgetTester tester, {
    Duration settleDelay = const Duration(milliseconds: 300),
  }) async {
    await tester.pump(settleDelay);
    // A leitura da cópia roda num isolate: tempo de verdade.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 400)),
    );
    await tester.pump();
  }

  Future<void> enterInPalette(WidgetTester tester, String text) async {
    await tester.enterText(
      find.descendant(
        of: find.byType(CommandPalette),
        matching: find.byType(EditableText),
      ),
      text,
    );
    await waitForCopyRead(tester);
  }

  Future<void> enterInFindPanel(WidgetTester tester, String text) async {
    await tester.enterText(
      find
          .descendant(
            of: find.byType(FindPanel),
            matching: find.byType(EditableText),
          )
          .first,
      text,
    );
    await waitForCopyRead(
      tester,
      settleDelay: const Duration(milliseconds: 350),
    );
  }

  group('Busca única e paleta de comandos (D-050)', () {
    testWidgets(
      'Ctrl+L busca no documento e nos comandos; clicar salta e descarta a cópia',
      (tester) async {
        await pumpApp(tester);
        await pressCtrl(tester, LogicalKeyboardKey.keyL);

        expect(find.byType(CommandPalette), findsOneWidget);
        await enterInPalette(tester, 'estrada');

        expect(find.text('No documento'), findsOneWidget);
        expect(find.text('2 ocorrências'), findsOneWidget);
        expect(find.text('p. 1'), findsNWidgets(2));

        final copyPath = kit.copies.last.$1;
        expect(
          File(copyPath).existsSync(),
          isTrue,
          reason: 'a cópia vive enquanto a busca está aberta',
        );

        await tester.tap(find.textContaining('posto', findRichText: true));
        await tester.pumpAndSettle();

        expect(find.byType(CommandPalette), findsNothing);
        expect(kit.unoCommands.last, '.uno:ExecuteSearch');
        expect(kit.unoArgs.last, contains(r'(?<=Na )estrada(?=, o posto\\.)'));
        expect(
          File(copyPath).existsSync(),
          isFalse,
          reason: 'fechou, a cópia saiu',
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Ctrl+K encontra comando por nome e executa ao confirmar', (
      tester,
    ) async {
      await pumpApp(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyK);

      await enterInPalette(tester, 'negrito');
      expect(find.text('Comandos'), findsOneWidget);
      expect(find.text('Nada no documento'), findsOneWidget);

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(kit.unoCommands.last, '.uno:Bold');
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'ação "com opções" abre o painel Localizar e substituir com o termo atual',
      (tester) async {
        await pumpApp(tester);

        await tester.tap(find.text('Pesquisar no texto e nos comandos'));
        await tester.pumpAndSettle();
        await enterInPalette(tester, 'estrada');

        await tester.tap(find.text('Localizar e substituir, com opções…'));
        await tester.pumpAndSettle();

        expect(find.byType(FindPanel), findsOneWidget);
        expect(find.widgetWithText(TextField, 'estrada'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Painel Localizar e invalidação da cópia (D-062)', () {
    testWidgets(
      'lista ocorrências, salta mantendo painel aberto e recria cópia após mudança',
      (tester) async {
        await pumpApp(tester);
        await pressCtrl(tester, LogicalKeyboardKey.keyU);

        expect(find.byType(FindPanel), findsOneWidget);
        await enterInFindPanel(tester, 'estrada');

        expect(find.text('2 ocorrências'), findsOneWidget);
        expect(
          find.bySemanticsLabel(RegExp(r'Na estrada, o posto.*página 1')),
          findsOneWidget,
        );

        final copiesBeforeJump = kit.copies.length;
        await tester.tap(find.textContaining('posto', findRichText: true));
        await tester.pump();

        expect(kit.unoArgs.last, contains(r'(?<=Na )estrada(?=, o posto\\.)'));
        expect(
          find.byType(FindPanel),
          findsOneWidget,
          reason: 'o painel fica aberto',
        );

        // Sem mudar o documento, reutiliza a cópia existente; após alteração, gera outra.
        await enterInFindPanel(tester, 'posto');
        expect(kit.copies.length, copiesBeforeJump);

        kit.emitState('.uno:StateWordCount', '99 palavras, 500 caracteres');
        await enterInFindPanel(tester, 'estrada');
        expect(kit.copies.length, copiesBeforeJump + 1);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
