// O modo Livro (Fase 3, Etapa 1, D-071): o fichário no trilho, abrir os
// capítulos, o teclado, o título da janela, a barra de status, a tela
// inicial e os recentes.
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:psito_quill/src/ui/atoms/w_button.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/ui/organisms/binder_panel.dart';
import 'package:psito_quill/src/ui/organisms/nav_rail.dart';

import '../support/harness.dart';

void main() {
  Harness? current;

  /// Um livro com um capítulo solto e uma parte com dois.
  String makeBook(Harness h) {
    final dir = '${h.dir.path}/Dustland.psitobook';
    createBookDir(dir);
    for (final fileBase in ['001-abertura', '002-a-poeira', '003-o-poco']) {
      File('$dir/capitulos/$fileBase.odt').writeAsStringSync('');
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
            words: 100,
          ),
          BookNode(
            id: 'p',
            kind: BookNodeKind.part,
            title: 'Parte I',
            children: [
              BookNode(
                id: 'b',
                kind: BookNodeKind.chapter,
                title: 'A poeira',
                file: 'capitulos/002-a-poeira.odt',
                words: 2000,
              ),
              BookNode(
                id: 'c',
                kind: BookNodeKind.chapter,
                title: 'O poço',
                file: 'capitulos/003-o-poco.odt',
                words: 3000,
              ),
            ],
          ),
        ],
      ),
    );
    return dir;
  }

  Future<Harness> pumpApp(WidgetTester tester) async {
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
    return h;
  }

  Future<void> openBook(WidgetTester tester, Harness h, String dir) async {
    await tester.runAsync(() => h.workspace.openPath(dir));
    await tester.pump();
    await tester.pump();
  }

  Future<void> pressAlt(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    addTearDown(() => tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft));
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();
  }

  tearDown(() {
    current?.dispose();
    current = null;
  });

  group('Abertura, abas e fechamento do livro', () {
    testWidgets(
      'abrir livro exibe fichário, abre primeiro capítulo e atualiza título e recentes',
      (tester) async {
        final h = await pumpApp(tester);
        final dir = makeBook(h);

        await openBook(tester, h, dir);

        expect(h.doc.path, '$dir/capitulos/001-abertura.odt');
        expect(find.byType(BinderPanel), findsOneWidget);

        final rail = tester.widget<NavRail<Object?>>(
          find.byWidgetPredicate((w) => w is NavRail && w.label == 'Painéis'),
        );
        expect(rail.items.first.label, 'Fichário');
        expect(h.window.titles.last, 'Dustland — Abertura — Psito Quill');
        expect(
          h.recents.paths.first,
          dir,
          reason: 'o livro entra nos recentes',
        );
        expect(
          h.recents.paths,
          isNot(contains('$dir/capitulos/001-abertura.odt')),
          reason: 'os capítulos não',
        );

        // O livro inteiro: 5.100 no livro.json, com a Abertura (100) pelo que o
        // motor conta agora (o falso abre com 0 palavras).
        expect(find.text('5.000 no livro'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'clicar capítulo abre nova aba, marca semântica e atualiza título da janela',
      (tester) async {
        final h = await pumpApp(tester);
        final dir = makeBook(h);
        await openBook(tester, h, dir);

        await tester.tap(find.text('O poço'));
        await tester.pump();
        await tester.pump();

        expect(h.doc.path, '$dir/capitulos/003-o-poco.odt');
        expect(h.doc.tabs.length, 2, reason: 'cada capítulo numa aba (D-054)');
        expect(
          find.bySemanticsLabel(RegExp(r'^O poço, Rascunho, 3\.000 palavras$')),
          findsOneWidget,
        );
        expect(h.window.titles.last, 'Dustland — O poço — Psito Quill');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('fechar livro fecha abas abertas e oculta o fichário', (
      tester,
    ) async {
      final h = await pumpApp(tester);
      final dir = makeBook(h);
      await openBook(tester, h, dir);

      await tester.runAsync(() => h.workspace.closeBook());
      await tester.pump();
      await tester.pump();

      expect(h.workspace.book.isOpen, isFalse);
      expect(h.doc.tabs, isEmpty);
      expect(find.byType(BinderPanel), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Edição de estrutura, metadados e teclado', () {
    testWidgets(
      'Alt+seta move para dentro da parte, F2 renomeia e Delete envia para lixeira',
      (tester) async {
        final h = await pumpApp(tester);
        final dir = makeBook(h);
        await openBook(tester, h, dir);
        final bookController = h.workspace.book;

        await tester.tap(find.text('Abertura'));
        await tester.pump();

        await pressAlt(tester, LogicalKeyboardKey.arrowDown);
        expect(bookController.book!.nodes.first.title, 'Parte I');
        expect(
          bookController.book!.nodes.first.children.first.title,
          'Abertura',
          reason: 'descer sobre a parte entra nela',
        );
        expect(
          readBook(dir).nodes.first.children.first.id,
          'a',
          reason: 'grava na hora',
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.f2);
        await tester.pump();
        await tester.pump();
        await tester.enterText(find.byType(TextField).first, 'Prólogo');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
        expect(bookController.book!.find('a')!.$1.title, 'Prólogo');

        await tester.tap(find.text('A poeira'));
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.delete);
        await tester.pumpAndSettle();

        expect(find.text('Mandar para a lixeira?'), findsOneWidget);
        await tester.tap(
          find.widgetWithText(WTextButton, 'Mandar para a lixeira'),
        );
        await tester.pumpAndSettle();

        expect(bookController.book!.find('b'), isNull);
        expect(File('$dir/lixeira/002-a-poeira.odt').existsSync(), isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'altera status, rótulo de cor e sinopse do capítulo selecionado',
      (tester) async {
        final h = await pumpApp(tester);
        final dir = makeBook(h);
        await openBook(tester, h, dir);

        await tester.tap(find.text('A poeira'));
        await tester.pump();

        await tester.tap(
          find.descendant(
            of: find.byType(BinderPanel),
            matching: find.text('Revisão'),
          ),
        );
        await tester.pump();

        await tester.tap(
          find.descendant(
            of: find.byType(BinderPanel),
            matching: find.byTooltip('Verde'),
          ),
        );
        await tester.pump();

        await tester.enterText(
          find.byType(TextField).last,
          'Eles chegam à cidade.',
        );
        await tester.pump(const Duration(milliseconds: 700));

        final updatedChapter = readBook(dir).find('b')!.$1;
        expect(
          (
            updatedChapter.status,
            updatedChapter.label,
            updatedChapter.synopsis,
          ),
          (ChapterStatus.revision, 2, 'Eles chegam à cidade.'),
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Tela inicial e recentes', () {
    testWidgets(
      'exibe ações de novo livro/importação e mostra livro recente sem erro',
      (tester) async {
        final h = await pumpApp(tester);
        final dir = makeBook(h);
        h.recents.add(dir);
        await tester.pump();

        expect(find.bySemanticsLabel('Novo livro'), findsOneWidget);
        expect(find.bySemanticsLabel('Importar um manuscrito'), findsOneWidget);
        expect(
          find.text('Dustland.psitobook'),
          findsOneWidget,
          reason: 'o nome da pasta do livro',
        );
        expect(
          find.text('Não encontrado'),
          findsNothing,
          reason: 'a data vem do livro.json',
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Partes recolhidas (D-156)', () {
    Finder row(String title) => find.descendant(
      of: find.byType(BinderPanel),
      matching: find.text(title),
    );
    Finder arrow(IconData icon) => find.descendant(
      of: find.byType(BinderPanel),
      matching: find.byIcon(icon),
    );

    /// O ícone da pasta da parte: ele e a seta clicam juntos.
    Finder folder() => arrow(Symbols.folder_rounded);

    testWidgets(
      'a seta recolhe a parte, mostra as palavras dela e fica gravada',
      (tester) async {
        final h = await pumpApp(tester);
        await openBook(tester, h, makeBook(h));
        expect(row('A poeira'), findsOneWidget);

        await tester.tap(folder());
        await tester.pumpAndSettle();
        expect(row('A poeira'), findsNothing);
        expect(row('O poço'), findsNothing);
        expect(row('Parte I'), findsOneWidget);
        expect(row('5.000'), findsOneWidget);
        expect(find.byTooltip('2 capítulos · 5.000 palavras'), findsOneWidget);
        expect(h.settings.binderClosed, contains('p'));

        // O painel que se monta de novo lembra.
        await tester.tap(find.byTooltip('Fechar o fichário'));
        await tester.pumpAndSettle();
        expect(find.byType(BinderPanel), findsNothing);
        await tester.tap(find.byTooltip('Fichário'));
        await tester.pumpAndSettle();
        expect(row('A poeira'), findsNothing);

        await tester.tap(folder());
        await tester.pumpAndSettle();
        expect(row('A poeira'), findsOneWidget);
        expect(h.settings.binderClosed, isNot(contains('p')));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('pelo teclado: ← sobe à parte e a recolhe, → e Enter a abrem', (
      tester,
    ) async {
      final h = await pumpApp(tester);
      await openBook(tester, h, makeBook(h));
      await tester.tap(row('O poço'));
      await tester.pumpAndSettle();

      Future<void> press(LogicalKeyboardKey k) async {
        await tester.sendKeyEvent(k);
        await tester.pumpAndSettle();
      }

      await press(LogicalKeyboardKey.arrowLeft);
      expect(row('O poço'), findsOneWidget, reason: 'só o foco subiu');
      await press(LogicalKeyboardKey.arrowLeft);
      expect(row('O poço'), findsNothing);
      await press(LogicalKeyboardKey.arrowRight);
      expect(row('O poço'), findsOneWidget);
      await press(LogicalKeyboardKey.enter);
      expect(row('O poço'), findsNothing);
    });

    testWidgets('ir a um capítulo de uma parte recolhida a abre', (
      tester,
    ) async {
      final h = await pumpApp(tester);
      await openBook(tester, h, makeBook(h));
      await tester.tap(folder());
      await tester.pumpAndSettle();
      expect(row('O poço'), findsNothing);

      final c = h.workspace.book.book!.find('c')!.$1;
      await tester.runAsync(() async => h.workspace.openChapter(c));
      await tester.pumpAndSettle();
      expect(row('O poço'), findsOneWidget);
      expect(h.settings.binderClosed, isNot(contains('p')));
    });

    testWidgets('Alt+↓ para dentro de uma parte recolhida a abre', (
      tester,
    ) async {
      final h = await pumpApp(tester);
      await openBook(tester, h, makeBook(h));
      await tester.tap(folder());
      await tester.pumpAndSettle();
      await tester.tap(row('Abertura'));
      await tester.pumpAndSettle();
      await pressAlt(tester, LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(row('Abertura'), findsOneWidget);
    });

    testWidgets('o menu da parte recolhe e expande todas', (tester) async {
      final h = await pumpApp(tester);
      await openBook(tester, h, makeBook(h));
      h.workspace.book.addPart('Parte II');
      await tester.pumpAndSettle();

      Future<void> choose(String item) async {
        await tester.tap(row('Parte I'), buttons: kSecondaryButton);
        await tester.pumpAndSettle();
        await tester.tap(find.text(item));
        await tester.pumpAndSettle();
      }

      await choose('Recolher todas as partes');
      expect(row('A poeira'), findsNothing);
      expect(h.settings.binderClosed.contains('p'), isTrue);
      await choose('Expandir todas as partes');
      expect(row('A poeira'), findsOneWidget);
      expect(h.settings.binderClosed.contains('p'), isFalse);
    });
  });

  group('soltar no fichário (binderDrop)', () {
    Book sampleBook() => Book(
      title: 'x',
      nodes: [
        BookNode(id: 'a', kind: BookNodeKind.chapter, title: 'A'),
        BookNode(
          id: 'p',
          kind: BookNodeKind.part,
          title: 'P',
          children: [
            BookNode(id: 'b', kind: BookNodeKind.chapter, title: 'B'),
            BookNode(id: 'c', kind: BookNodeKind.chapter, title: 'C'),
          ],
        ),
        BookNode(id: 'd', kind: BookNodeKind.chapter, title: 'D'),
      ],
    );
    // As linhas: A(0) P(1) B(2) C(3) D(4).

    test('numa parte recolhida, o capítulo entra no fim dela', () {
      final book = sampleBook();
      bool closed(BookNode n) => n.id == 'p';
      final rows = binderRows(book, closed: closed);
      expect([for (final r in rows) r.node.id], ['a', 'p', 'd']);
      expect(binderDrop(book, rows, 2, 2, closed: closed), (
        partId: 'p',
        index: 2,
      ));
      // Acima dela, o capítulo fica no primeiro nível.
      expect(binderDrop(book, rows, 2, 1, closed: closed), (
        partId: null,
        index: 1,
      ));
    });

    test('um capítulo logo abaixo da parte entra nela', () {
      final book = sampleBook();
      expect(binderDrop(book, binderRows(book), 4, 2), (partId: 'p', index: 0));
    });

    test('abaixo de um capítulo da parte, fica na parte depois dele', () {
      final book = sampleBook();
      expect(binderDrop(book, binderRows(book), 0, 3), (partId: 'p', index: 1));
    });

    test('no topo, o primeiro do livro', () {
      final book = sampleBook();
      expect(binderDrop(book, binderRows(book), 3, 0), (
        partId: null,
        index: 0,
      ));
    });

    test(
      'uma parte vai sempre para o primeiro nível, depois de quem está acima',
      () {
        final book = sampleBook();
        expect(binderDrop(book, binderRows(book), 1, 5), (
          partId: null,
          index: 3,
        ));
        expect(binderDrop(book, binderRows(book), 1, 0), (
          partId: null,
          index: 0,
        ));
      },
    );
  });
}
