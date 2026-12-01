// A busca no livro (Fase 3, Etapa 6, D-080): "No livro" no painel
// Localizar lista as ocorrências de todos os capítulos, agrupadas; o clique
// abre o capítulo e seleciona; o capítulo da tela com alterações vale o do
// motor.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/ui/atoms/w_segmented.dart';
import 'package:psito_quill/src/ui/organisms/command_palette.dart';
import 'package:psito_quill/src/ui/organisms/find_panel.dart';

import '../support/harness.dart';

void main() {
  Harness? current;

  String createFixtureBook(Harness h) {
    final dir = '${h.dir.path}/Dustland.psitobook';
    createBookDir(dir);
    for (final slug in ['001-abertura', '002-a-poeira']) {
      File('test/fixtures/capitulo-curto.odt')
          .copySync('$dir/capitulos/$slug.odt');
    }
    writeBook(
      dir,
      Book(
        title: 'Dustland',
        nodes: [
          BookNode(
            id: 'a',
            kind: BookNodeKind.chapter,
            title: 'Abertura',
            file: 'capitulos/001-abertura.odt',
          ),
          BookNode(
            id: 'b',
            kind: BookNodeKind.chapter,
            title: 'A poeira',
            file: 'capitulos/002-a-poeira.odt',
          ),
        ],
      ),
    );
    return dir;
  }

  Future<Harness> pumpBookApp(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1500, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    final h = current = Harness();
    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
      ),
    );
    await tester.pump();

    final dir = createFixtureBook(h);
    await tester.runAsync(() => h.workspace.openPath(dir));
    await tester.pump();
    return h;
  }

  tearDown(() {
    current?.dispose();
    current = null;
  });

  Future<void> openFindInBook(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyU);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    await tester.tap(find.text('No livro'));
    await tester.pump();
  }

  Future<void> searchFor(WidgetTester tester, String text) async {
    final field = find
        .descendant(
          of: find.byType(FindPanel),
          matching: find.byType(EditableText),
        )
        .first;
    await tester.enterText(field, text);
    await tester.pump(const Duration(milliseconds: 550));

    for (
      var i = 0;
      i < 20 && find.text('Procurando no documento…').evaluate().isNotEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }
  }

  testWidgets(
    '"No livro" agrupa por capítulo; o clique abre o outro capítulo e seleciona',
    (tester) async {
      final h = await pumpBookApp(tester);
      h.kit.bodyParagraphs = ['O vento da abertura.'];

      await openFindInBook(tester);
      expect(find.text('Neste capítulo'), findsOneWidget);

      await searchFor(tester, 'vento');
      expect(
        find.bySemanticsLabel(RegExp(r'^Abertura, 1 ocorrência$')),
        findsOneWidget,
      );

      final list = find
          .descendant(
            of: find.byType(FindPanel),
            matching: find.byType(Scrollable),
          )
          .last;

      await tester.scrollUntilVisible(
        find.descendant(
          of: find.byType(FindPanel),
          matching: find.text('A poeira'),
        ),
        200,
        scrollable: list,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^A poeira, \d+ ocorrências$')),
        findsWidgets,
      );

      final hit = find
          .bySemanticsLabel(RegExp(r'vento.*, A poeira, página 1$'))
          .first;
      await tester.scrollUntilVisible(hit, 150, scrollable: list);
      await tester.pump();

      final searchesBefore = h.kit.unoCommands
          .where((c) => c == '.uno:ExecuteSearch')
          .length;

      await tester.tap(hit);
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
      await tester.pump();

      expect(h.doc.path, endsWith('002-a-poeira.odt'));
      final searchesAfter = h.kit.unoCommands
          .where((c) => c == '.uno:ExecuteSearch')
          .length;
      expect(
        searchesAfter,
        greaterThan(searchesBefore),
        reason: 'a ocorrência é selecionada quando o capítulo abre',
      );
      expect(
        h.kit.unoArgs.lastWhere((a) => a.contains('SearchItem')),
        contains('vento'),
      );
      await tester.pump(const Duration(seconds: 3));
    },
  );

  testWidgets(
    'o capítulo da tela com alterações vale o do motor; a expressão que não vale avisa',
    (tester) async {
      final h = await pumpBookApp(tester);
      h.kit.bodyParagraphs = ['O xilofone tocou na estrada.'];
      h.doc.insertText('x');
      await tester.pump();
      expect(h.doc.modified, isTrue);

      await openFindInBook(tester);
      await searchFor(tester, 'xilofone');

      expect(find.text('1 ocorrência em 1 capítulo'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'xilofone.*, Abertura, página 1$')),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Expressão regular'));
      await searchFor(tester, '(xilo');
      expect(find.text('A expressão regular não vale'), findsOneWidget);

      await tester.tap(find.byTooltip('Expressão regular'));
      await tester.tap(find.text('Neste capítulo'));
      await searchFor(tester, 'xilofone');
      expect(find.text('1 ocorrência'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    },
  );

  // A4: o painel lembra o "No livro", e o "Com opções" leva o escopo.
  bool inBook(WidgetTester tester) =>
      tester.widget<WSegmented<bool>>(find.byType(WSegmented<bool>)).selected;

  Future<void> pressCtrl(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Dado um livro, quando abro o Localizar, então o "No livro" vem ligado; '
    'quando o desligo, fecho e abro de novo, ele vem desligado',
    (tester) async {
      final h = await pumpBookApp(tester);
      await pressCtrl(tester, LogicalKeyboardKey.keyU);
      expect(inBook(tester), isTrue);

      await tester.tap(find.text('Neste capítulo'));
      await tester.pump();
      expect(inBook(tester), isFalse);
      expect(h.settings.findInBook, isFalse);

      await tester.tap(find.byTooltip('Fechar a busca'));
      await tester.pumpAndSettle();
      expect(find.byType(FindPanel), findsNothing);
      await pressCtrl(tester, LogicalKeyboardKey.keyU);
      expect(inBook(tester), isFalse);
      await tester.pump(const Duration(seconds: 3));
    },
  );

  testWidgets(
    'Dado que vi o livro na busca única, quando escolho "Com opções", então '
    'o painel abre no "No livro", com o texto',
    (tester) async {
      final h = await pumpBookApp(tester);
      h.settings.findInBook = false;
      await pressCtrl(tester, LogicalKeyboardKey.keyL);
      await tester.enterText(
        find.descendant(
          of: find.byType(CommandPalette),
          matching: find.byType(EditableText),
        ),
        'poeira',
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pump();
      await tester.tap(find.text('Localizar e substituir, com opções…'));
      await tester.pumpAndSettle();

      expect(find.byType(FindPanel), findsOneWidget);
      expect(inBook(tester), isTrue);
      expect(find.widgetWithText(TextField, 'poeira'), findsWidgets);
      await tester.pump(const Duration(seconds: 3));
    },
  );
}
