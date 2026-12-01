// A busca única (D-050): um campo para o texto e os comandos. As
// ocorrências vêm da cópia, o clique leva a ela, e a cópia sai ao fechar.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/document/search.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill/src/kit/fake/fake_quill_kit.dart';
import 'package:psito_quill/src/ui/organisms/command_palette.dart';
import 'package:psito_quill/src/ui/organisms/find_panel.dart';

import '../support/harness.dart';
import '../support/odt_stub.dart';

void main() {
  late Harness h;
  late FakeQuillKit kit;
  Harness? current;

  Future<void> pumpApp(WidgetTester tester, {bool openDoc = true}) async {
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
    if (openDoc) h.doc.open('/livro/cap.odt');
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

  // ------------------------------------------- A4: a busca única no livro --

  /// Um livro com três capítulos (o primeiro na tela), cada um com o texto
  /// de [texts] no arquivo. O da tela tem, no motor, o [screen].
  Future<String> pumpBook(
    WidgetTester tester, {
    List<List<String>> texts = const [
      ['A estrada velha.'],
      ['Nada aqui.'],
      ['Um zumbizal no fim.'],
    ],
    List<String> screen = const ['A estrada velha.'],
  }) async {
    await pumpApp(tester, openDoc: false);
    kit.bodyParagraphs = screen;
    final dir = '${h.dir.path}/Livro.psitobook';
    createBookDir(dir);
    const names = ['Um', 'Dois', 'Três'];
    // Os nomes que o arquivo segue (D-100): o número e o título.
    const files = ['001-um', '002-dois', '003-tres'];
    for (var i = 0; i < 3; i++) {
      writeOdtStub('$dir/capitulos/${files[i]}.odt', texts[i]);
    }
    writeBook(
      dir,
      Book(
        title: 'Livro',
        nodes: [
          for (var i = 0; i < 3; i++)
            BookNode(
              id: 'c$i',
              kind: BookNodeKind.chapter,
              title: names[i],
              file: 'capitulos/${files[i]}.odt',
            ),
        ],
      ),
    );
    await tester.runAsync(() => h.workspace.openPath(dir));
    await tester.pump();
    await tester.pump();
    expect(h.doc.path, '$dir/capitulos/001-um.odt');
    return dir;
  }

  /// Espera a busca no livro (500 ms de pausa e o isolate).
  Future<void> waitBook(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 600));
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
    }
  }

  Finder inPalette(Finder f) =>
      find.descendant(of: find.byType(CommandPalette), matching: f);

  group('A4 · a busca única procura no livro', () {
    testWidgets(
      'Dado um livro com três capítulos e "zumbizal" só no terceiro, quando '
      'busco "zumbizal" na busca única, então "No livro" mostra o terceiro '
      'capítulo, e Enter nele abre o capítulo e seleciona a ocorrência',
      (tester) async {
        final dir = await pumpBook(tester);
        await pressCtrl(tester, LogicalKeyboardKey.keyL);
        await enterInPalette(tester, 'zumbizal');
        await waitBook(tester);

        expect(inPalette(find.text('No livro')), findsOneWidget);
        expect(inPalette(find.text('Três')), findsOneWidget);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(find.byType(CommandPalette), findsNothing);
        expect(h.doc.path, '$dir/capitulos/003-tres.odt');
        expect(kit.unoCommands, contains('.uno:ExecuteSearch'));
        expect(kit.unoArgs.last, contains('zumbizal'));
        await tester.pump(const Duration(seconds: 3));
      },
    );

    testWidgets(
      'Dado um livro, quando busco na busca única, então "Neste capítulo" '
      'aparece antes do "No livro", e o capítulo da tela não se repete no '
      '"No livro"',
      (tester) async {
        await pumpBook(
          tester,
          texts: const [
            ['A estrada velha.'],
            ['Outra estrada.'],
            ['Nada.'],
          ],
        );
        await pressCtrl(tester, LogicalKeyboardKey.keyL);
        await enterInPalette(tester, 'estrada');
        await waitBook(tester);

        final here = inPalette(find.text('Neste capítulo'));
        final book = inPalette(find.text('No livro'));
        expect(here, findsOneWidget);
        expect(book, findsOneWidget);
        expect(
          tester.getTopLeft(here).dy,
          lessThan(tester.getTopLeft(book).dy),
        );
        expect(inPalette(find.text('Dois')), findsOneWidget);
        expect(inPalette(find.text('Um')), findsNothing);
        await tester.pump(const Duration(seconds: 3));
      },
    );

    testWidgets(
      'Dado um capítulo com 12 ocorrências noutro capítulo, então a busca '
      'única mostra 5, e a nota "Mais 7 em …"',
      (tester) async {
        await pumpBook(
          tester,
          texts: [
            const ['Nada.'],
            [for (var i = 0; i < 12; i++) 'Uma cinza $i.'],
            const ['Nada.'],
          ],
          screen: const ['Nada.'],
        );
        await pressCtrl(tester, LogicalKeyboardKey.keyL);
        await enterInPalette(tester, 'cinza');
        await waitBook(tester);

        // As ocorrências do livro dizem o capítulo ao leitor de tela.
        expect(
          find.bySemanticsLabel(RegExp(r', Dois, página \d+$')),
          findsNWidgets(5),
        );
        expect(inPalette(find.text('Mais 7 em Dois')), findsOneWidget);
        await tester.pump(const Duration(seconds: 3));
      },
    );

    testWidgets(
      'Dado que digito "zum", "zumb", "zumbi" depressa, então roda uma busca '
      'no livro de cada vez, e a lista é a de "zumbi"',
      (tester) async {
        await pumpBook(
          tester,
          texts: const [
            ['Nada.'],
            ['Um zumbaia.'],
            ['Um zumbido.'],
          ],
          screen: const ['Nada.'],
        );
        await pressCtrl(tester, LogicalKeyboardKey.keyL);
        final field = inPalette(find.byType(EditableText));
        for (final t in ['zum', 'zumb', 'zumbi']) {
          await tester.enterText(field, t);
          await tester.pump(const Duration(milliseconds: 100));
        }
        await waitBook(tester);
        await waitBook(tester);

        expect(inPalette(find.text('Três')), findsOneWidget);
        expect(inPalette(find.text('Dois')), findsNothing);
        await tester.pump(const Duration(seconds: 3));
      },
    );

    testWidgets(
      'Dado nenhum livro, então a busca única é a de hoje (sem "No livro")',
      (tester) async {
        await pumpApp(tester);
        await pressCtrl(tester, LogicalKeyboardKey.keyL);
        await enterInPalette(tester, 'estrada');
        await waitBook(tester);
        expect(inPalette(find.text('No documento')), findsOneWidget);
        expect(inPalette(find.text('No livro')), findsNothing);
        await tester.pump(const Duration(seconds: 3));
      },
    );
  });

  // --------------------------------------- M4: a seleção semeia a busca --

  /// O motor diz que há seleção, e o texto dela é [text].
  Future<void> selectInDocument(WidgetTester tester, String text) async {
    kit
      ..selectedText = text
      ..emit(const SelectionChanged([Rect.fromLTWH(1440, 1440, 900, 300)]));
    await tester.pump();
  }

  String fieldText(WidgetTester tester, Finder within) => tester
      .widget<EditableText>(
        find.descendant(of: within, matching: find.byType(EditableText)).first,
      )
      .controller
      .text;

  TextSelection fieldSelection(WidgetTester tester, Finder within) => tester
      .widget<EditableText>(
        find.descendant(of: within, matching: find.byType(EditableText)).first,
      )
      .controller
      .selection;

  group('M4 · a seleção vai ao campo da busca', () {
    testWidgets(
      'Dada a seleção "Ana" no documento, quando aperto Ctrl+U, então o '
      'campo do Substituir vem com "Ana" selecionado',
      (tester) async {
        await pumpApp(tester);
        await selectInDocument(tester, 'Ana');
        await pressCtrl(tester, LogicalKeyboardKey.keyU);
        await tester.pump();
        final panel = find.byType(FindPanel);
        expect(fieldText(tester, panel), 'Ana');
        expect(
          fieldSelection(tester, panel),
          const TextSelection(baseOffset: 0, extentOffset: 3),
        );
        await tester.pump(const Duration(seconds: 3));
      },
    );

    testWidgets(
      'Dada a seleção "Ana", quando aperto Ctrl+L, então o campo da busca '
      'única vem com "Ana"',
      (tester) async {
        await pumpApp(tester);
        await selectInDocument(tester, 'Ana');
        await pressCtrl(tester, LogicalKeyboardKey.keyL);
        await tester.pump();
        expect(fieldText(tester, find.byType(CommandPalette)), 'Ana');
        await tester.pump(const Duration(seconds: 3));
      },
    );

    testWidgets(
      'Dada uma seleção de dois parágrafos, quando aperto Ctrl+U, então o '
      'campo vem com a última busca, como hoje',
      (tester) async {
        await pumpApp(tester);
        h.doc.find(const SearchQuery('estrada'));
        await tester.pump();
        await selectInDocument(tester, 'Ana\nBia');
        await pressCtrl(tester, LogicalKeyboardKey.keyU);
        await tester.pump();
        expect(fieldText(tester, find.byType(FindPanel)), 'estrada');
        await tester.pump(const Duration(seconds: 3));
      },
    );

    testWidgets(
      'Dado que o kit demora a responder a seleção e eu já digitei "Bia", '
      'quando a resposta chega, então o campo continua "Bia"',
      (tester) async {
        await pumpApp(tester);
        kit.holdTextSelection = true;
        await selectInDocument(tester, 'Ana');
        await pressCtrl(tester, LogicalKeyboardKey.keyU);
        final panel = find.byType(FindPanel);
        await tester.enterText(
          find.descendant(of: panel, matching: find.byType(EditableText)).first,
          'Bia',
        );
        await tester.pump();
        kit.releaseTextSelection();
        await tester.pump();
        await tester.pump();
        expect(fieldText(tester, panel), 'Bia');
        await tester.pump(const Duration(seconds: 3));
      },
    );

    testWidgets(
      'Dado o Localizar aberto com "Ana", quando seleciono "Bia" no texto e '
      'aperto Ctrl+U, então o campo vira "Bia"',
      (tester) async {
        await pumpApp(tester);
        await selectInDocument(tester, 'Ana');
        await pressCtrl(tester, LogicalKeyboardKey.keyU);
        await tester.pump();
        final panel = find.byType(FindPanel);
        expect(fieldText(tester, panel), 'Ana');
        await selectInDocument(tester, 'Bia');
        await pressCtrl(tester, LogicalKeyboardKey.keyU);
        await tester.pump();
        expect(fieldText(tester, panel), 'Bia');
        await tester.pump(const Duration(seconds: 3));
      },
    );

    testWidgets(
      'Dado o Localizar aberto, quando a busca única manda "Com opções" com '
      '"Caio", então o campo vira "Caio"',
      (tester) async {
        await pumpApp(tester);
        await pressCtrl(tester, LogicalKeyboardKey.keyU);
        final panel = find.byType(FindPanel);
        await tester.enterText(
          find.descendant(of: panel, matching: find.byType(EditableText)).first,
          'Ana',
        );
        await tester.pump();
        await pressCtrl(tester, LogicalKeyboardKey.keyL);
        await enterInPalette(tester, 'Caio');
        await tester.tap(find.text('Localizar e substituir, com opções…'));
        await tester.pumpAndSettle();
        expect(fieldText(tester, panel), 'Caio');
        await tester.pump(const Duration(seconds: 3));
      },
    );
  });
}
