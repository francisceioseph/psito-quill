// A página do livro, as notas, os links e a impressão (Fase 3, Etapas 3 e 4,
// D-075 e D-076), com o motor falso.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/kit/fake/fake_quill_kit.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill/src/ui/atoms/w_button.dart';

import '../support/harness.dart';

void main() {
  late Harness h;
  late FakeQuillKit kit;
  Harness? current;

  tearDown(() {
    current?.dispose();
    current = null;
  });

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1500, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    h = current = Harness();
    kit = h.kit;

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
  }

  Future<void> openInsertTab(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(WTextButton, 'Inserir'));
    await tester.pump();
  }

  Future<void> tapBigButton(WidgetTester tester, String label) async {
    final bigButton = find.widgetWithText(WBigButton, label);
    await tester.ensureVisible(bigButton);
    await tester.pump();
    await tester.tap(bigButton);
    await tester.pumpAndSettle();
  }

  Future<void> pressCtrlKey(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    addTearDown(() => tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft));
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  Future<void> pressCtrlAltKey(
    WidgetTester tester,
    LogicalKeyboardKey key,
  ) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    addTearDown(() async {
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    });
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  group('Impressão em PDF (Ctrl+P)', () {
    testWidgets(
      'envia cópia em PDF para impressão e exibe aviso na barra de status',
      (tester) async {
        await pumpApp(tester);
        await pressCtrlKey(tester, LogicalKeyboardKey.keyP);

        expect(kit.copies.last.$2, 'pdf');
        expect(kit.prints, hasLength(1));
        expect(kit.prints.single.$1, kit.copies.last.$1);
        expect(find.text('Enviado à impressora.'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('não exibe aviso de envio quando impressão é cancelada', (
      tester,
    ) async {
      await pumpApp(tester);
      kit.printOutcome = PrintOutcome.cancelled;

      await pressCtrlKey(tester, LogicalKeyboardKey.keyP);

      expect(kit.prints, hasLength(1));
      expect(find.text('Enviado à impressora.'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Notas de rodapé, caracteres especiais e cabeçalho', () {
    testWidgets(
      'Ctrl+Alt+F e botão da faixa enviam comando de nota de rodapé',
      (tester) async {
        await pumpApp(tester);
        await pressCtrlAltKey(tester, LogicalKeyboardKey.keyF);
        expect(kit.unoCommands.last, '.uno:InsertFootnote');

        await openInsertTab(tester);
        kit.unoCommands.clear();
        await tapBigButton(tester, 'Nota de rodapé');
        expect(kit.unoCommands, ['.uno:InsertFootnote']);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'busca sem acento encontra caractere especial e clique insere o símbolo',
      (tester) async {
        await pumpApp(tester);
        await openInsertTab(tester);
        await tapBigButton(tester, 'Caractere especial…');

        expect(find.text('Caracteres especiais'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'travessao');
        await tester.pump();

        final emDash = find.bySemanticsLabel('travessão (—)');
        expect(emDash, findsOneWidget);
        await tester.tap(emDash);
        await tester.pumpAndSettle();

        expect(find.text('Caracteres especiais'), findsNothing);
        expect(kit.text, endsWith('—'));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('ativa cabeçalho de página pelo menu da faixa Inserir', (
      tester,
    ) async {
      await pumpApp(tester);
      await openInsertTab(tester);

      final headerMenu = find.text('Cabeçalho').first;
      await tester.ensureVisible(headerMenu);
      await tester.pump();
      await tester.tap(headerMenu);
      await tester.pumpAndSettle();

      // O menu do grupo: o primeiro item é o próprio Cabeçalho.
      await tester.tap(find.text('Cabeçalho').last);
      await tester.pumpAndSettle();

      expect(kit.unoCommands, contains('.uno:InsertPageHeader'));
      expect(
        kit.unoArgs[kit.unoCommands.lastIndexOf('.uno:InsertPageHeader')],
        contains('"On"'),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('Links: criação e navegação segura', () {
    testWidgets('diálogo de link envia texto e URL ao motor', (tester) async {
      await pumpApp(tester);
      await openInsertTab(tester);
      await tapBigButton(tester, 'Link…');

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'o site');
      await tester.enterText(fields.at(1), 'https://exemplo.org');
      await tester.pump();

      await tester.tap(find.widgetWithText(FilledButton, 'Aplicar'));
      await tester.pumpAndSettle();

      expect(kit.unoCommands.last, '.uno:SetHyperlink');
      expect(
        kit.unoArgs.last,
        allOf(
          contains('"value":"o site"'),
          contains('"value":"https://exemplo.org"'),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('solicita confirmação para link web e bloqueia esquema file:', (
      tester,
    ) async {
      await pumpApp(tester);
      kit.emit(
        const CursorMoved(
          Rect.fromLTWH(1440, 1440, 20, 280),
          link: DocLink('site', 'https://exemplo.org'),
        ),
      );
      await tester.pump();

      expect(h.doc.link?.url, 'https://exemplo.org');
      h.doc.onLinkClicked!(h.doc.link!);
      await tester.pumpAndSettle();
      expect(find.text('Abrir o link?'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
      await tester.pumpAndSettle();
      expect(find.text('Abrir o link?'), findsNothing);

      h.doc.onLinkClicked!(const DocLink('x', 'file:///home/x/rodar.desktop'));
      await tester.pumpAndSettle();
      expect(find.text('Abrir o link?'), findsNothing);
      expect(find.textContaining('só abre endereços da web'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
