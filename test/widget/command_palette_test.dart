// Os recentes da busca única (B6, emenda ao D-050): com o campo vazio, as
// últimas buscas e os últimos comandos; só o que a pessoa escolheu entra.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/commands/commands_document.dart';
import 'package:psito_quill/src/ui/organisms/command_palette.dart';

import '../support/harness.dart';

void main() {
  late Harness h;
  Harness? current;

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1920, 1080));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    h = current = Harness();
    h.kit.bodyParagraphs = const [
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

  Future<void> openPalette(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.byType(CommandPalette), findsOneWidget);
  }

  Future<void> waitForCopyRead(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 400)),
    );
    await tester.pump();
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(
      find.descendant(
        of: find.byType(CommandPalette),
        matching: find.byType(EditableText),
      ),
      text,
    );
    await waitForCopyRead(tester);
  }

  Finder inPalette(Finder f) =>
      find.descendant(of: find.byType(CommandPalette), matching: f);

  testWidgets('Dada a busca aberta, quando digito "estrada" letra a letra, '
      'escolho uma ocorrência e abro de novo, então o campo vazio mostra '
      '"estrada" em "Buscas recentes", e nenhum pedaço (B6, defeito 2)', (
    tester,
  ) async {
    await pumpApp(tester);
    var saves = 0;
    h.settings.addListener(() => saves++);

    await openPalette(tester);
    for (final prefix in ['es', 'est', 'estr', 'estra', 'estrad', 'estrada']) {
      await type(tester, prefix);
    }
    // A leitura é de um isolate: com a máquina cheia, passa dos 400 ms.
    for (
      var i = 0;
      i < 20 && inPalette(find.text('p. 1')).evaluate().isEmpty;
      i++
    ) {
      await waitForCopyRead(tester);
    }
    expect(saves, 0, reason: 'nada é gravado a cada tecla');
    expect(h.settings.recentSearches, isEmpty);

    await tester.tap(inPalette(find.text('p. 1')).first);
    await tester.pumpAndSettle();
    expect(h.settings.recentSearches, ['estrada']);

    await openPalette(tester);
    expect(inPalette(find.text('Buscas recentes')), findsOneWidget);
    expect(inPalette(find.text('estrada')), findsOneWidget);
    expect(inPalette(find.text('estrad')), findsNothing);
    expect(inPalette(find.text('es')), findsNothing);
  });

  testWidgets('Quando rodo "Negrito" pela busca e abro de novo, então ele está '
      'em "Comandos recentes"', (tester) async {
    await pumpApp(tester);
    await openPalette(tester);
    await type(tester, 'negrito');
    await tester.tap(inPalette(find.text('Negrito')).first);
    await tester.pumpAndSettle();
    expect(h.settings.recentCommands, [CommandIds.bold]);

    await openPalette(tester);
    expect(inPalette(find.text('Comandos recentes')), findsOneWidget);
    expect(inPalette(find.text('Negrito')), findsWidgets);
  });

  testWidgets(
    'Quando escolho "Limpar os recentes", então as duas listas somem',
    (tester) async {
      await pumpApp(tester);
      h.settings
        ..addRecentSearch('dragão')
        ..addRecentCommand(CommandIds.bold);
      await openPalette(tester);
      expect(inPalette(find.text('Buscas recentes')), findsOneWidget);
      await tester.tap(inPalette(find.text('Limpar os recentes')));
      await tester.pumpAndSettle();
      expect(h.settings.recentSearches, isEmpty);
      expect(h.settings.recentCommands, isEmpty);
      expect(inPalette(find.text('Buscas recentes')), findsNothing);
      expect(inPalette(find.text('Comandos recentes')), findsNothing);
    },
  );

  testWidgets('Dado o campo vazio, quando aperto Enter (ou ↓ e Enter), então '
      'a busca recente escolhida vai para o campo e busca, e a janela '
      'continua aberta', (tester) async {
    await pumpApp(tester);
    h.settings
      ..addRecentSearch('posto')
      ..addRecentSearch('estrada');
    await openPalette(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await waitForCopyRead(tester);
    final field = tester.widget<EditableText>(
      inPalette(find.byType(EditableText)),
    );
    expect(field.controller.text, 'posto');
    expect(find.byType(CommandPalette), findsOneWidget);
    expect(inPalette(find.text('No documento')), findsOneWidget);
  });

  testWidgets('Dado o "Guardar recentes" desligado, quando escolho uma '
      'ocorrência, então as listas ficam só na memória', (tester) async {
    await pumpApp(tester);
    h.settings.keepRecents = false;
    await openPalette(tester);
    await type(tester, 'estrada');
    await tester.tap(inPalette(find.text('p. 1')).first);
    await tester.pumpAndSettle();
    // Valem nesta sessão (a store é nula nos testes; a gravação é do
    // settings_test).
    expect(h.settings.recentSearches, ['estrada']);
  });
}
