// O painel Notas (Fase 3, Etapa 8, D-082): pelo trilho, nova nota, gravar
// sozinho, as ligações (criar, abrir a nota, abrir o capítulo), as menções,
// o filtro e a linha do tempo.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/l10n/gen/app_localizations_pt.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/notes.dart';
import 'package:psito_quill/src/commands/commands_book.dart';
import 'package:psito_quill/src/commands/menus.dart';
import 'package:psito_quill/src/ui/organisms/notes_panel.dart';

import '../support/harness.dart';

void main() {
  Harness? current;

  String makeBook(Harness h) {
    final dir = '${h.dir.path}/Dustland.psitobook';
    createBookDir(dir);
    for (final fileBase in ['001-abertura', '002-a-poeira']) {
      File('test/fixtures/capitulo-curto.odt')
          .copySync('$dir/capitulos/$fileBase.odt');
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

  Finder inPanel(Finder finder) =>
      find.descendant(of: find.byType(NotesPanel), matching: finder);

  Finder fieldWithHint(String hint) => inPanel(
    find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == hint,
    ),
  );

  NotesPanelState panelState(WidgetTester tester) =>
      tester.state<NotesPanelState>(find.byType(NotesPanel));

  Future<void> pressCtrl(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    addTearDown(() => tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft));
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
  }

  group('Notas, ligações, menções e filtros', () {
    testWidgets(
      'cria nota, salva automaticamente, navega por links/menções e filtra lista',
      (tester) async {
        final h = await pumpApp(tester);
        final dir = makeBook(h);
        await tester.runAsync(() => h.workspace.openPath(dir));
        await tester.pump();

        // Pelo trilho.
        await tester.tap(find.text('Notas').first);
        await tester.pumpAndSettle();
        expect(find.byType(NotesPanel), findsOneWidget);
        expect(find.textContaining('Nenhuma nota ainda'), findsOneWidget);

        // A busca vira o nome da nota nova.
        await tester.enterText(fieldWithHint('Buscar nas notas'), 'Ana Ruiz');
        await tester.tap(find.bySemanticsLabel('Nova nota').first);
        await tester.pumpAndSettle();
        expect(panelState(tester).openNote?.name, 'Ana Ruiz');
        expect(File('$dir/notas/ana-ruiz.md').existsSync(), isTrue);

        await tester.enterText(
          fieldWithHint('Apelidos, separados por vírgula'),
          'Ruiva',
        );
        await tester.enterText(
          fieldWithHint(
            'Escreva aqui. [[Nome]] liga a outra nota ou a um capítulo.',
          ),
          'Nasceu em [[Poço Fundo]]. Aparece em [[A poeira]].',
        );
        await tester.pump();

        // Ctrl+Z no campo é do campo, não do capítulo.
        h.kit.emitState('.uno:Undo', 'enabled');
        await tester.pump();
        expect(h.doc.canUndo, isTrue);

        await pressCtrl(tester, LogicalKeyboardKey.keyZ);
        expect(h.kit.unoCommands, isNot(contains('.uno:Undo')));
        expect(find.text('Criar Poço Fundo'), findsOneWidget);
        expect(find.text('A poeira'), findsWidgets);

        // Grava sozinho, 1 s depois.
        await tester.pump(const Duration(milliseconds: 1100));
        final savedNote = parseNote(
          'ana-ruiz.md',
          File('$dir/notas/ana-ruiz.md').readAsStringSync(),
        );
        expect(savedNote.aliases, ['Ruiva']);
        expect(savedNote.body, contains('[[Poço Fundo]]'));

        // Uma ligação que não existe cria a nota e abre.
        await tester.tap(find.text('Criar Poço Fundo'));
        await tester.pumpAndSettle();
        expect(panelState(tester).openNote?.name, 'Poço Fundo');
        expect(File('$dir/notas/poco-fundo.md').existsSync(), isTrue);

        // A Ana menciona o Poço.
        expect(find.text('Mencionada em'), findsOneWidget);
        await tester.tap(inPanel(find.text('Ana Ruiz')));
        await tester.pumpAndSettle();
        expect(panelState(tester).openNote?.name, 'Ana Ruiz');

        // A ligação a um capítulo abre o capítulo.
        await tester.tap(inPanel(find.text('A poeira')));
        await tester.pumpAndSettle();
        expect(h.doc.path, endsWith('002-a-poeira.odt'));

        // A lista: o filtro pelo tipo e a busca pelo apelido.
        await tester.tap(find.bySemanticsLabel('Voltar às notas'));
        await tester.pumpAndSettle();
        await tester.enterText(fieldWithHint('Buscar nas notas'), '');
        await tester.pump();
        expect(inPanel(find.text('Ana Ruiz')), findsOneWidget);
        expect(inPanel(find.text('Poço Fundo')), findsOneWidget);

        await tester.tap(inPanel(find.text('Lugares')));
        await tester.pump();
        expect(inPanel(find.text('Ana Ruiz')), findsNothing);

        await tester.tap(inPanel(find.text('Todas')));
        await tester.enterText(fieldWithHint('Buscar nas notas'), 'ruiva');
        await tester.pump();
        expect(inPanel(find.text('Ana Ruiz')), findsOneWidget);
        expect(inPanel(find.text('Poço Fundo')), findsNothing);

        await tester.pump(const Duration(seconds: 3));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Linha do tempo, lixeira e menu Livro', () {
    testWidgets(
      'exibe eventos da linha do tempo, envia nota para lixeira e fecha painel pelo trilho',
      (tester) async {
        final h = await pumpApp(tester);
        final dir = makeBook(h);
        writeNote(
          dir,
          const Note(
            file: 'tempo.md',
            name: 'Cronologia',
            kind: NoteKind.timeline,
            body: '- Ano 1: o poço seca\n- Ano 3: a Poeira chega',
          ),
        );

        await tester.runAsync(() => h.workspace.openPath(dir));
        await tester.pump();

        await tester.tap(find.text('Notas').first);
        await tester.pumpAndSettle();
        expect(inPanel(find.text('Cronologia')), findsOneWidget);

        await tester.tap(inPanel(find.text('Cronologia')));
        await tester.pumpAndSettle();

        // Com eventos, abre na vista da linha do tempo.
        expect(inPanel(find.text('Ano 1')), findsOneWidget);
        expect(inPanel(find.text('a Poeira chega')), findsOneWidget);

        await tester.tap(find.bySemanticsLabel('Mandar a nota para a lixeira'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(FilledButton, 'Mandar para a lixeira'),
        );
        await tester.pumpAndSettle();

        expect(File('$dir/notas/tempo.md').existsSync(), isFalse);
        expect(File('$dir/lixeira/tempo.md').existsSync(), isTrue);
        expect(find.textContaining('Nenhuma nota ainda'), findsOneWidget);

        // O trilho fecha o painel aberto.
        await tester.tap(find.text('Notas').first);
        await tester.pumpAndSettle();
        expect(find.byType(NotesPanel), findsNothing);

        await tester.pump(const Duration(seconds: 3));
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'menu Livro do Clássico 97 inclui ação de notas na ordem esperada',
      () {
        final bookMenu = editorMenus(
          AppLocalizationsPt(),
        ).firstWhere((menu) => menu.items.contains(BookCommandIds.newChapter));
        expect(
          bookMenu.items,
          containsAllInOrder([
            BookCommandIds.notes,
            BookCommandIds.newNote,
            BookCommandIds.closeBook,
          ]),
        );
      },
    );
  });
}
