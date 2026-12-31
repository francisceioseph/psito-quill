// O fichário em seções e o rascunho na tela (Etapa 13, D-113).
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/commands/commands_plan.dart';
import 'package:psito_quill/src/ui/molecules/info_banner.dart';
import 'package:psito_quill/src/ui/organisms/binder_panel.dart';
import 'package:psito_quill/src/ui/organisms/binder_section.dart';
import 'package:psito_quill/src/ui/organisms/doc_tabs.dart';

import '../support/harness.dart';
import 'beats_panel_test.dart' show commandsOf, pumpBookApp;

void main() {
  Harness? current;
  tearDown(() {
    current?.dispose();
    current = null;
  });

  String makeBook(Harness h) {
    final dir = '${h.dir.path}/Dustland.psitobook';
    createBookDir(dir);
    Directory('$dir/rascunhos').createSync();
    Directory('$dir/referencia').createSync();
    final odt = File('test/fixtures/capitulo-curto.odt');
    odt.copySync('$dir/capitulos/001-o-poco.odt');
    odt.copySync('$dir/rascunhos/o-fim-na-torre.odt');
    odt.copySync('$dir/referencia/biblia.odt');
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
        drafts: [
          BookNode(
            id: 'r1',
            kind: BookNodeKind.chapter,
            title: 'O fim na torre',
            file: 'rascunhos/o-fim-na-torre.odt',
          ),
        ],
        references: [
          BookNode(
            id: 'f1',
            kind: BookNodeKind.chapter,
            title: 'Bíblia',
            file: 'referencia/biblia.odt',
          ),
        ],
        notes: [
          BookNote(id: 'n1', name: 'Ana Ruiz', file: 'notas/ana-ruiz.odt'),
        ],
      ),
    );
    return dir;
  }

  Finder inBinder(Finder f) =>
      find.descendant(of: find.byType(BinderPanel), matching: f);

  for (final (theme, upper) in [('claro', true), ('classico97', false)]) {
    testWidgets('Dado o fichário ($theme), então há as seções Manuscrito, '
        'Rascunhos, Referência e Notas', (tester) async {
      final h = Harness()
        ..settings.useTheme(theme)
        ..settings.binderClosed = {};
      current = h;
      await pumpBookApp(tester, harness: h);
      await tester.runAsync(() => h.workspace.openPath(makeBook(h)));
      await tester.pumpAndSettle();
      String label(String s) => upper ? s.toUpperCase() : s;
      for (final s in ['Manuscrito', 'Rascunhos', 'Referência', 'Notas']) {
        expect(inBinder(find.text(label(s))), findsOneWidget, reason: s);
      }
      expect(inBinder(find.text('O fim na torre')), findsOneWidget);
      expect(inBinder(find.text('Bíblia')), findsOneWidget);
      expect(inBinder(find.text('1 nota')), findsOneWidget);
    });
  }

  testWidgets('Dada a sanfona do fichário, quando fecho os Rascunhos, então '
      'a lista some, o leitor de tela diz fechada, e a escolha fica nas '
      'preferências', (tester) async {
    final h = current = await pumpBookApp(tester);
    h.settings.binderClosed = {};
    await tester.runAsync(() => h.workspace.openPath(makeBook(h)));
    await tester.pumpAndSettle();
    final header = inBinder(find.text('RASCUNHOS'));
    expect(
      tester.getSemantics(header),
      isSemantics(isHeader: true, hasExpandedState: true, isExpanded: true),
    );
    await tester.tap(header);
    await tester.pumpAndSettle();
    expect(inBinder(find.text('O fim na torre')), findsNothing);
    expect(inBinder(find.text('Bíblia')), findsOneWidget);
    expect(h.settings.binderClosed, {BinderSectionIds.drafts});
    expect(
      tester.getSemantics(header),
      isSemantics(isHeader: true, hasExpandedState: true, isExpanded: false),
    );
    // O ícone do item fica embaixo do nome da seção (a mesma grade).
    final iconX = tester
        .getTopLeft(inBinder(find.byIcon(Symbols.auto_stories_rounded)))
        .dx;
    final titleX = tester.getTopLeft(inBinder(find.text('REFERÊNCIA'))).dx;
    expect(iconX, titleX);
  });

  testWidgets('Dada uma sinopse comprida, então ela não toma o lugar dos '
      'capítulos; fechados os Detalhes, a altura é da árvore (D-167)', (
    tester,
  ) async {
    final h = current = await pumpBookApp(tester);
    await tester.runAsync(() => h.workspace.openPath(makeBook(h)));
    final id = h.workspace.book.book!.chapters.first.id;
    h.workspace.book.setSynopsis(id, List.filled(40, 'uma linha').join(' '));
    await tester.pumpAndSettle();
    await tester.tap(inBinder(find.text('O Poço')));
    await tester.pumpAndSettle();
    final field = inBinder(find.byType(TextField));
    double tree() =>
        tester.getSize(inBinder(find.byType(ReorderableListView))).height;
    final resting = tester.getSize(field).height, before = tree();
    // Escrevendo, ela cresce; ao sair, volta.
    await tester.tap(field);
    await tester.pumpAndSettle();
    expect(tester.getSize(field).height, greaterThan(resting));
    await tester.enterText(field, List.filled(40, 'outra linha').join(' '));
    // Fechar no meio da escrita não perde o texto.
    await tester.tap(inBinder(find.text('DETALHES')));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(field, findsNothing);
    expect(tree(), greaterThan(before + 100));
    expect(
      h.workspace.book.book!.find(id)!.$1.synopsis,
      startsWith('outra linha'),
    );
    expect(h.settings.binderClosed, contains(BinderSectionIds.details));
    await tester.tap(inBinder(find.text('DETALHES')));
    await tester.pumpAndSettle();
    expect(tester.getSize(field).height, resting);
  });

  testWidgets('Dado o Manuscrito fechado, então as outras seções sobem logo '
      'abaixo dele, sem buraco (D-116)', (tester) async {
    // No Linux, a barra de rolagem põe a rolagem numa Row que a centra.
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    final h = Harness()..settings.useTheme('classico97');
    current = h;
    await pumpBookApp(tester, harness: h);
    await tester.runAsync(() => h.workspace.openPath(makeBook(h)));
    await tester.pumpAndSettle();
    await tester.tap(inBinder(find.text('Manuscrito')));
    await tester.pumpAndSettle();
    final top = tester.getTopLeft(inBinder(find.text('Manuscrito'))).dy;
    final next = tester.getTopLeft(inBinder(find.text('Rascunhos'))).dy;
    debugDefaultTargetPlatformOverride = null;
    expect(next - top, lessThan(60));
  });

  testWidgets('Dadas as ações de uma seção, então elas só aparecem com o '
      'mouse em cima, e o teclado as alcança', (tester) async {
    final h = current = await pumpBookApp(tester);
    await tester.runAsync(() => h.workspace.openPath(makeBook(h)));
    await tester.pumpAndSettle();
    bool shown() => tester
        .widget<Visibility>(
          find
              .descendant(
                of: find.byType(BinderPanel),
                matching: find.byKey(const ValueKey('binder-actions')),
              )
              .at(1),
        )
        .visible;
    expect(shown(), isFalse);
    // Escondida, a ação segue para o leitor de tela.
    expect(find.bySemanticsLabel('Novo rascunho'), findsOneWidget);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(inBinder(find.text('RASCUNHOS'))));
    await tester.pump();
    expect(shown(), isTrue);
  });

  testWidgets('Quando crio um rascunho, então ele abre numa aba em itálico, '
      'com a faixa', (tester) async {
    final h = current = await pumpBookApp(tester);
    final dir = makeBook(h);
    await tester.runAsync(() => h.workspace.openPath(dir));
    await tester.pumpAndSettle();
    commandsOf(tester).run(PlanCommandIds.newDraft);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(readBook(dir).drafts.last.file, 'rascunhos/novo-rascunho.odt');
    final tab = find.descendant(
      of: find.byType(DocTabStrip),
      matching: find.text('Rascunho · Novo rascunho'),
    );
    expect(tab, findsOneWidget);
    expect(tester.widget<Text>(tab).style?.fontStyle, FontStyle.italic);
    expect(
      find.descendant(
        of: find.byType(InfoBanner),
        matching: find.textContaining('fora do manuscrito'),
      ),
      findsOneWidget,
    );
    expect(find.text('Fora da meta'), findsOneWidget);
  });

  testWidgets('Dado o nó "Versões antigas" no fichário, quando o abro, então '
      'os instantâneos aparecem, com a escolha entre todos os documentos', (
    tester,
  ) async {
    final h = current = await pumpBookApp(tester);
    h.settings.binderClosed = {};
    await tester.runAsync(() => h.workspace.openPath(makeBook(h)));
    await tester.pumpAndSettle();
    await tester.tap(inBinder(find.text('Os instantâneos dos capítulos')));
    await tester.pumpAndSettle();
    expect(find.text('Instantâneos de O Poço'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Os instantâneos de')), findsWidgets);
  });
}
