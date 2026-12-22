// As cenas no fichário (Fase 3, Etapa 5, D-079): as de um capítulo fechado
// vêm do livro.json e abrem pela seta ou pela tecla →; o clique abre o
// capítulo; o menu Livro tem os comandos; e o soltar ignora as linhas de
// cena.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/l10n/gen/app_localizations_pt.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/commands/commands_book.dart';
import 'package:psito_quill/src/commands/menus.dart';
import 'package:psito_quill/src/ui/organisms/binder_panel.dart';

import '../support/harness.dart';

void main() {
  Harness? current;

  String makeBook(Harness h) {
    final dir = '${h.dir.path}/Dustland.psitobook';
    createBookDir(dir);
    for (final fileBase in ['001-abertura', '002-a-poeira']) {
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
          ),
          BookNode(
            id: 'b',
            kind: BookNodeKind.chapter,
            title: 'A poeira',
            file: 'capitulos/002-a-poeira.odt',
            words: 2000,
            scenes: ['A estrada vazia', 'O vento parou'],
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

  tearDown(() {
    current?.dispose();
    current = null;
  });

  group('Navegação e expansão de cenas no fichário', () {
    testWidgets(
      'expande com →, abre capítulo ao clicar na cena e recolhe com ←',
      (tester) async {
        final h = await pumpApp(tester);
        final dir = makeBook(h);
        await tester.runAsync(() => h.workspace.openPath(dir));
        await tester.pump();
        await tester.pump();

        // Fechadas: o capítulo diz quantas tem, e as linhas não estão lá.
        expect(
          find.bySemanticsLabel(
            RegExp(r'^A poeira, Rascunho, 2\.000 palavras, 2 cenas$'),
          ),
          findsOneWidget,
        );
        expect(find.text('A estrada vazia'), findsNothing);
        expect(h.doc.isOn('.uno:ModifiedStatus'), isFalse);

        await tester.tap(find.text('Abertura'));
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();

        expect(find.text('A estrada vazia'), findsOneWidget);
        expect(find.text('O vento parou'), findsOneWidget);
        expect(find.bySemanticsLabel('Cena 2, O vento parou'), findsOneWidget);
        expect(
          h.doc.path,
          '$dir/capitulos/001-abertura.odt',
          reason: 'a seta só mostra, não abre',
        );

        await tester.tap(find.text('O vento parou'));
        await tester.pump();
        await tester.pump();
        expect(h.doc.path, '$dir/capitulos/002-a-poeira.odt');

        // ← numa cena volta ao capítulo e esconde as cenas (o capítulo da tela
        // começa com elas à mostra; as dele vêm da cópia, que o falso não tem).
        // No fichário: a aba do capítulo também mostra o título (D-100).
        await tester.tap(
          find.descendant(
            of: find.byType(BinderPanel),
            matching: find.text('Abertura'),
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(find.text('A estrada vazia'), findsOneWidget);

        await tester.tap(find.text('A estrada vazia'));
        await tester.pump();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump();

        expect(find.text('A estrada vazia'), findsNothing);
        expect(tester.takeException(), isNull);

        // Os timers da interface (as dicas, a pausa da Estrutura ao vivo) terminam.
        await tester.pump(const Duration(seconds: 3));
      },
    );
  });

  group('a nova cena fora do texto (C4)', () {
    testWidgets(
      'Dado o cursor numa célula de tabela, quando uso Nova cena, então nada '
      'muda, e o aviso aparece',
      (tester) async {
        final h = await pumpApp(tester);
        await tester.runAsync(() => h.workspace.openPath(h.file('cap.odt')));
        await tester.pump();
        h.kit.paragraphStyles = [...h.kit.paragraphStyles, 'Cena'];
        h.kit.bodyParagraphs = ['Um.', 'Dois.'];
        h.doc.refreshSnapshot();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pump();
        // A macro não faz nada fora do corpo do texto (sondado no c4-macro).
        h.kit.cursorInBody = false;

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(EditableText).last, 'Nova cena');
        await tester.pump();
        await tester.testTextInput.receiveAction(TextInputAction.done);
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 200)),
          );
          await tester.pump();
        }

        expect(h.kit.sceneSeparators, 0);
        expect(
          find.textContaining('só entra no corpo do texto'),
          findsOneWidget,
        );
        await tester.pump(const Duration(seconds: 3));
      },
    );
  });

  group('Menus de cenas no Clássico 97', () {
    test('inclui comandos de cena nos menus Livro e Inserir', () {
      final menus = editorMenus(AppLocalizationsPt());
      final bookMenu = menus.firstWhere(
        (menu) => menu.items.contains(BookCommandIds.newChapter),
      );
      expect(
        menus.firstWhere((menu) => menu.title == 'Inserir').items,
        contains(BookCommandIds.newScene),
      );
      expect(
        bookMenu.items,
        containsAllInOrder([
          BookCommandIds.newScene,
          BookCommandIds.splitChapter,
          BookCommandIds.joinChapter,
          BookCommandIds.convertScenes,
        ]),
      );
    });
  });

  group('soltar com as cenas à mostra', () {
    Book sampleBook() => Book(
      title: 'x',
      nodes: [
        BookNode(
          id: 'a',
          kind: BookNodeKind.chapter,
          title: 'A',
          scenes: ['1', '2'],
        ),
        BookNode(id: 'b', kind: BookNodeKind.chapter, title: 'B'),
        BookNode(id: 'c', kind: BookNodeKind.chapter, title: 'C'),
      ],
    );
    // As linhas: A(0) a1(1) a2(2) B(3) C(4).
    List<BinderRow> rows(Book b) =>
        binderRows(b, scenesOf: (c) => c.scenes.length);

    test('as cenas ficam embaixo do capítulo delas', () {
      final book = sampleBook();
      expect(
        [for (final row in rows(book)) row.scene],
        [null, 0, 1, null, null],
      );
    });

    test('soltar entre as cenas de A cai depois de A', () {
      final book = sampleBook();
      expect(binderDrop(book, rows(book), 4, 2), (partId: null, index: 1));
    });

    test('A com as cenas dele, solto embaixo de B', () {
      final book = sampleBook();
      expect(binderDrop(book, rows(book), 0, 4), (partId: null, index: 2));
    });
  });
}
