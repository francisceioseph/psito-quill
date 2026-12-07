// As notas como documentos (Etapa 13, D-114, revê o D-082 da Fase 3): o
// painel Notas é a lista, a nota abre numa aba com o ícone do tipo e a Ficha
// ao lado; a ligação `quill:` abre sem perguntar; a barra de estado diz
// "Nota · N palavras" e "Fora da meta".
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/l10n/gen/app_localizations_pt.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/commands/commands_book.dart';
import 'package:psito_quill/src/commands/commands_plan.dart';
import 'package:psito_quill/src/commands/menus.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill/src/ui/atoms/w_text_field.dart';
import 'package:psito_quill/src/ui/organisms/doc_tabs.dart';
import 'package:psito_quill/src/ui/organisms/note_sheet_panel.dart';
import 'package:psito_quill/src/ui/organisms/notes_panel.dart';
import 'package:psito_quill/src/ui/organisms/status_bar.dart';

import '../support/harness.dart';
import '../support/odt_stub.dart';
import 'beats_panel_test.dart' show commandsOf, pumpBookApp;

void main() {
  Harness? current;
  tearDown(() {
    current?.dispose();
    current = null;
  });

  /// Um livro com um capítulo que cita a Ana, e as notas Ana (com o Teo) e
  /// Teo, e a Cronologia (linha do tempo).
  Future<String> openBook(WidgetTester tester, Harness h) async {
    final dir = '${h.dir.path}/Dustland.psitobook';
    createBookDir(dir);
    Directory('$dir/notas').createSync();
    writeOdtStub('$dir/capitulos/001-o-poco.odt', ['A Ruiva desceu ao poço.']);
    writeOdtStub('$dir/notas/ana-ruiz.odt', ['Ana mora no poço.']);
    writeOdtWithContent(
      '$dir/notas/teo.odt',
      '<office:document-content><office:body><office:text>'
          '<text:p>Irmão de <text:a xlink:href="quill:nota/n1">Ana</text:a>.</text:p>'
          '</office:text></office:body></office:document-content>',
    );
    writeOdtStub('$dir/notas/cronologia.odt', ['x']);
    writeBook(
      dir,
      Book(
        title: 'Dustland',
        nodes: [
          BookNode(
            id: 'c1',
            kind: BookNodeKind.chapter,
            title: 'O Poço',
            file: 'capitulos/001-o-poco.odt',
          ),
        ],
        notes: [
          BookNote(
            id: 'n1',
            name: 'Ana Ruiz',
            aliases: const ['a Ruiva'],
            file: 'notas/ana-ruiz.odt',
          ),
          BookNote(id: 'n2', name: 'Teo', file: 'notas/teo.odt'),
          BookNote(
            id: 'n3',
            name: 'Cronologia',
            kind: NoteKind.timeline,
            file: 'notas/cronologia.odt',
          ),
        ],
      ),
    );
    await tester.runAsync(() => h.workspace.openPath(dir));
    await tester.pumpAndSettle();
    return dir;
  }

  Future<void> realWait(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Finder inSheet(Finder f) =>
      find.descendant(of: find.byType(NoteSheetPanel), matching: f);

  testWidgets('Quando abro uma nota, então ela abre numa aba com o ícone do '
      'tipo, e a Ficha aparece ao lado', (tester) async {
    final h = current = await pumpBookApp(tester);
    final dir = await openBook(tester, h);
    commandsOf(tester).run(BookCommandIds.notes);
    await tester.pumpAndSettle();
    expect(find.byType(NotesPanel), findsOneWidget);
    // Agrupadas pelo tipo.
    expect(
      find.descendant(
        of: find.byType(NotesPanel),
        matching: find.text('Personagens'),
      ),
      findsNWidgets(2), // o filtro e o grupo,
    );
    await tester.tap(
      find.descendant(of: find.byType(NotesPanel), matching: find.text('Teo')),
    );
    await tester.pumpAndSettle();
    expect(h.doc.path, '$dir/notas/teo.odt');
    expect(find.byType(NoteSheetPanel), findsOneWidget);
    final nameField = tester.widget<WTextField>(
      inSheet(
        find.byWidgetPredicate((w) => w is WTextField && w.label == 'Nome'),
      ),
    );
    expect(nameField.controller!.text, 'Teo');
    // A aba com o ícone da pessoa (o tipo da nota).
    final tabIcons = find.descendant(
      of: find.byType(DocTabStrip),
      matching: find.byIcon(noteKindIcon(NoteKind.character)),
    );
    expect(tabIcons, findsOneWidget);
    // "Citada por": a Ana não liga ao Teo; o Teo liga à Ana.
    await realWait(tester);
    expect(
      inSheet(find.text('Nenhuma nota ou referência liga a esta.')),
      findsOneWidget,
    );
  });

  testWidgets('Quando mudo o nome na Ficha, então o título da aba e a lista '
      'mudam, e o arquivo não (D-082)', (tester) async {
    final h = current = await pumpBookApp(tester);
    final dir = await openBook(tester, h);
    h.workspace.openNote(h.workspace.book.noteById('n2')!);
    await tester.pumpAndSettle();
    final field = inSheet(
      find.byWidgetPredicate((w) => w is WTextField && w.label == 'Nome'),
    );
    await tester.enterText(field, 'Teodoro');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(readBook(dir).notes.firstWhere((n) => n.id == 'n2').name, 'Teodoro');
    expect(
      readBook(dir).notes.firstWhere((n) => n.id == 'n2').file,
      'notas/teo.odt',
    );
    expect(
      find.descendant(
        of: find.byType(DocTabStrip),
        matching: find.text('Teodoro'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Dado "Aparece em" e "Citada por" na Ficha da Ana, então o '
      'capítulo que cita o apelido e a nota que liga a ela aparecem', (
    tester,
  ) async {
    final h = current = await pumpBookApp(tester);
    await openBook(tester, h);
    h.workspace.openNote(h.workspace.book.noteById('n1')!);
    await tester.pumpAndSettle();
    await realWait(tester);
    expect(inSheet(find.text('O Poço')), findsOneWidget);
    expect(inSheet(find.text('Teo')), findsOneWidget);
    // O clique abre o capítulo.
    await tester.tap(inSheet(find.text('O Poço')));
    await tester.pumpAndSettle();
    expect(h.doc.path, endsWith('capitulos/001-o-poco.odt'));
  });

  testWidgets('Dado o cursor numa ligação, quando dou Ctrl+clique, então a '
      'nota abre numa aba, sem pergunta; uma nota apagada avisa e nada abre', (
    tester,
  ) async {
    final h = current = await pumpBookApp(tester);
    final dir = await openBook(tester, h);
    h.doc.onLinkClicked!(const DocLink('Teo', 'quill:nota/n2'));
    await tester.pumpAndSettle();
    expect(find.text('Abrir o link?'), findsNothing);
    expect(h.doc.path, '$dir/notas/teo.odt');
    final tabs = h.doc.tabs.length;
    h.doc.onLinkClicked!(const DocLink('Sumiu', 'quill:nota/sumiu'));
    await tester.pumpAndSettle();
    expect(h.doc.tabs.length, tabs);
    expect(find.text('A nota não existe mais.'), findsOneWidget);
  });

  testWidgets('A nota não conta no livro nem na meta; a barra de estado diz '
      '"Nota · N palavras"', (tester) async {
    final h = current = await pumpBookApp(tester);
    await openBook(tester, h);
    h.workspace.openNote(h.workspace.book.noteById('n2')!);
    await tester.pumpAndSettle();
    h.kit.emit(
      const CommandStateChanged(
        '.uno:StateWordCount',
        '214 palavras, 1000 caracteres',
      ),
    );
    await tester.pumpAndSettle();
    final bar = find.byType(StatusBar);
    expect(
      find.descendant(of: bar, matching: find.textContaining('Nota · 214')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: bar, matching: find.text('Fora da meta')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: bar, matching: find.textContaining('no livro')),
      findsNothing,
    );
  });

  testWidgets('Uma nota nova pelo painel: o nome da busca e o tipo do filtro, '
      'aberta numa aba', (tester) async {
    final h = current = await pumpBookApp(tester);
    h.kit.onConvert = fakeConvertToOdt;
    final dir = await openBook(tester, h);
    commandsOf(tester).run(BookCommandIds.notes);
    await tester.pumpAndSettle();
    final panel = find.byType(NotesPanel);
    await tester.tap(
      find.descendant(of: panel, matching: find.text('Lugares')),
    );
    await tester.enterText(
      find.descendant(of: panel, matching: find.byType(TextField)),
      'Poço Fundo',
    );
    await tester.pump();
    await tester.tap(
      find.descendant(of: panel, matching: find.bySemanticsLabel('Nova nota')),
    );
    await realWait(tester);
    await tester.pumpAndSettle();
    final poco = readBook(dir).notes.firstWhere((n) => n.name == 'Poço Fundo');
    expect(poco.kind, NoteKind.place);
    expect(poco.file, 'notas/poco-fundo.odt');
    expect(h.doc.path, '$dir/notas/poco-fundo.odt');
  });

  testWidgets('A busca nas notas acha pelo apelido e pelo texto do ODT', (
    tester,
  ) async {
    final h = current = await pumpBookApp(tester);
    await openBook(tester, h);
    commandsOf(tester).run(BookCommandIds.notes);
    await tester.pumpAndSettle();
    final panel = find.byType(NotesPanel);
    Finder row(String name) =>
        find.descendant(of: panel, matching: find.text(name));
    await tester.enterText(
      find.descendant(of: panel, matching: find.byType(TextField)),
      'ruiva',
    );
    await tester.pump();
    expect(row('Ana Ruiz'), findsOneWidget);
    expect(row('Teo'), findsNothing);
    await tester.enterText(
      find.descendant(of: panel, matching: find.byType(TextField)),
      'irmão',
    );
    await tester.pump(const Duration(milliseconds: 350));
    await realWait(tester);
    expect(row('Teo'), findsOneWidget);
    expect(row('Ana Ruiz'), findsNothing);
  });

  test('O Clássico 97: o menu Livro tem as notas, e o Inserir tem "Ligação a '
      'uma nota…"', () {
    final menus = editorMenus(AppLocalizationsPt());
    final book = menus.firstWhere(
      (m) => m.items.contains(BookCommandIds.newChapter),
    );
    expect(
      book.items,
      containsAll([BookCommandIds.notes, BookCommandIds.newNote]),
    );
    expect(
      menus.any((m) => m.items.contains(PlanCommandIds.insertNoteLink)),
      isTrue,
    );
  });
}
