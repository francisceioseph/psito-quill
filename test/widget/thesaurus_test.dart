// "Sinônimos…" (Fase 5, Etapa 1, D-124), no app com o motor falso.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/document/thesaurus.dart';
import 'package:psito_quill/src/kit/lok/vcl_keys.dart';
import 'package:psito_quill/src/ui/atoms/w_chip.dart';
import 'package:psito_quill/src/ui/molecules/w_dialog.dart';

import '../support/harness.dart';
import '../support/thesaurus_stub.dart';

void main() {
  late Harness h;
  late Directory dictionary;
  final installed = thesaurusDir;

  setUp(() {
    dictionary = Directory.systemTemp.createTempSync('sinonimos-');
    writeThesaurus(dictionary);
    thesaurusDir = dictionary;
  });
  tearDown(() {
    h.dispose();
    thesaurusDir = installed;
    dictionary.deleteSync(recursive: true);
  });

  Future<void> pumpApp(WidgetTester tester, String text) async {
    await tester.binding.setSurfaceSize(const Size(1500, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    h = Harness();
    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
      ),
    );
    h.doc.open('/a.odt');
    h.kit.text = text;
    await tester.pumpAndSettle();
  }

  /// A leitura do dicionário é num isolate: precisa do relógio de verdade.
  Future<void> answer(WidgetTester tester) async {
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      if (find.byType(WChip).evaluate().isNotEmpty ||
          find.textContaining('dicionário').evaluate().isNotEmpty) {
        break;
      }
    }
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.f7);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    await answer(tester);
  }

  final replace = find.descendant(
    of: find.byType(WDialog),
    matching: find.text('Trocar'),
  );

  testWidgets('Dado "Escuro", Quando troco, Então a maiúscula fica e um '
      'Ctrl+Z desfaz', (tester) async {
    await pumpApp(tester, 'Escuro');
    await open(tester);
    await tester.tap(find.widgetWithText(WChip, 'tenebroso'));
    await tester.pump();
    await tester.tap(replace);
    await tester.pumpAndSettle();
    expect(h.kit.text, 'Tenebroso');
    h.doc.undo();
    expect(h.kit.text, 'Escuro');
  });

  testWidgets('Sem escolher, "Trocar" fica desligado', (tester) async {
    await pumpApp(tester, 'escuro');
    await open(tester);
    await tester.tap(replace, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(WDialog), findsOneWidget);
    expect(h.kit.text, 'escuro');
  });

  testWidgets('Dado "casas", Então a janela diz que mostra "casa"', (
    tester,
  ) async {
    await pumpApp(tester, 'as casas');
    await open(tester);
    expect(find.textContaining('sinônimos de “casa”'), findsOneWidget);
    expect(find.widgetWithText(WChip, 'moradia'), findsOneWidget);
  });

  testWidgets('Dado que desisto, Então a palavra deixa de estar selecionada', (
    tester,
  ) async {
    await pumpApp(tester, 'escuro');
    await open(tester);
    expect(h.doc.hasSelection, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(WDialog), findsNothing);
    expect(h.doc.hasSelection, isFalse);
    expect(h.kit.keys.any((k) => k.$3 == VclKey.escape), isTrue);
    expect(h.kit.text, 'escuro');
  });

  testWidgets('Dado o cursor longe de uma palavra, Então escrevo uma, e não '
      'há o que trocar', (tester) async {
    await pumpApp(tester, 'fim.');
    await open(tester);
    final field = find.descendant(
      of: find.byType(WDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, 'casa');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await answer(tester);
    await tester.tap(find.widgetWithText(WChip, 'lar'));
    await tester.pump();
    await tester.tap(replace, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(WDialog), findsOneWidget);
    expect(h.kit.text, 'fim.');
  });

  testWidgets('Dado um computador sem o dicionário, Então a janela diz qual '
      'pacote instalar', (tester) async {
    thesaurusDir = Directory('${dictionary.path}/nada');
    await pumpApp(tester, 'escuro');
    await open(tester);
    expect(find.textContaining('mythes-pt-br'), findsOneWidget);
  });
}
