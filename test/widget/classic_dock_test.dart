// As docas do Clássico 97 (D-160): trocar de painel num clique, dos dois
// lados da página, numa tira só de ícones.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ui/atoms/w_button.dart';
import 'package:psito_quill/src/ui/organisms/beats_panel.dart';
import 'package:psito_quill/src/ui/organisms/binder_panel.dart';
import 'package:psito_quill/src/ui/organisms/changes_panel.dart';
import 'package:psito_quill/src/ui/organisms/find_panel.dart';
import 'package:psito_quill/src/ui/organisms/inspector.dart';
import 'package:psito_quill/src/ui/organisms/nav_rail.dart';
import 'package:psito_quill/src/ui/organisms/note_sheet_panel.dart';

import '../support/harness.dart';
import '../support/writer_book.dart';
import 'beats_panel_test.dart' show pumpBookApp;

void main() {
  Harness? current;
  tearDown(() {
    current?.dispose();
    current = null;
  });

  Future<Harness> open(
    WidgetTester tester, {
    String theme = 'classico97',
  }) async {
    final h = current = await pumpBookApp(tester);
    h.settings
      ..useTheme(theme)
      ..inspector = true;
    final dir = writeWriterBook(h.dir.path);
    await tester.runAsync(() => h.workspace.openPath(dir));
    await tester.pumpAndSettle();
    return h;
  }

  Finder dock(String label) =>
      find.byWidgetPredicate((w) => w is NavRail && w.label == label);
  final left = dock('Painéis'), right = dock('Painéis da direita');
  Finder button(Finder dock, String label) => find.descendant(
    of: dock,
    matching: find.byWidgetPredicate((w) => w is WToggle && w.label == label),
  );
  Future<void> tap(WidgetTester tester, Finder dock, String label) async {
    await tester.tap(button(dock, label));
    await tester.pumpAndSettle();
  }

  List<String> names(WidgetTester tester, Finder dock) => [
    for (final i in tester.widget<NavRail<Object?>>(dock).items) i.label,
  ];
  List<String> on(WidgetTester tester, Finder dock) => [
    for (final e
        in find.descendant(of: dock, matching: find.byType(WToggle)).evaluate())
      if (e.widget case final WToggle b when b.value) b.label,
  ];

  for (final theme in ['classico97', 'classico97Escuro']) {
    testWidgets('Dado o $theme com um capítulo, então há uma doca estreita de '
        'cada lado, com os mesmos painéis do moderno', (tester) async {
      await open(tester, theme: theme);
      expect(names(tester, left), [
        'Fichário',
        'Notas',
        'Estrutura',
        'Localizar',
        'Estilos',
        'Comentários',
        'Alterações',
      ]);
      expect(names(tester, right), ['Texto', 'Parágrafo', 'Página', 'Batidas']);
      expect(tester.getRect(left).left, 0);
      expect(tester.getRect(right).right, 1500, reason: 'a borda da janela');
      for (final d in [left, right]) {
        expect(tester.getSize(d).width, NavRail.dockWidth);
      }
      // Só ícones: o nome fica na dica e no leitor de tela.
      expect(
        find.descendant(of: left, matching: find.text('Notas')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Quando clico num painel da esquerda, então ele abre no lugar '
      'do outro; clicar no aberto fecha', (tester) async {
    await open(tester);
    expect(on(tester, left), ['Fichário']);

    await tap(tester, left, 'Alterações');
    expect(find.byType(ChangesPanel), findsOneWidget);
    expect(find.byType(BinderPanel), findsNothing);
    expect(on(tester, left), ['Alterações']);

    await tap(tester, left, 'Localizar');
    expect(find.byType(FindPanel), findsOneWidget);
    expect(on(tester, left), ['Localizar']);
    await tap(tester, left, 'Localizar');
    expect(find.byType(FindPanel), findsNothing);

    await tap(tester, left, 'Fichário');
    await tap(tester, left, 'Fichário');
    expect(find.byType(BinderPanel), findsNothing);
    expect(on(tester, left), isEmpty);
  });

  testWidgets('Quando clico nas seções da direita, então o Formatar troca de '
      'seção e fecha na aberta; as Batidas tomam o lugar dele', (tester) async {
    final h = await open(tester);
    InspectorPart part() =>
        tester.widget<Inspector>(find.byType(Inspector)).shownPart;
    expect(part(), InspectorPart.text);

    await tap(tester, right, 'Página');
    expect(part(), InspectorPart.page);
    expect(on(tester, right), ['Página']);

    await tap(tester, right, 'Batidas');
    expect(find.byType(BeatsPanel), findsOneWidget);
    expect(find.byType(Inspector), findsNothing);
    expect(on(tester, right), ['Batidas']);

    await tap(tester, right, 'Parágrafo');
    expect(find.byType(BeatsPanel), findsNothing);
    expect(part(), InspectorPart.paragraph);

    await tap(tester, right, 'Parágrafo');
    expect(find.byType(Inspector), findsNothing);
    expect(h.settings.inspector, isFalse);
    expect(on(tester, right), isEmpty);
  });

  testWidgets('Dada uma nota na tela, então a doca da direita tem a Ficha, '
      'que vai e volta com o Formatar', (tester) async {
    final h = await open(tester);
    h.workspace.openNote(h.workspace.book.noteById('n1')!);
    await tester.pumpAndSettle();
    expect(names(tester, right), ['Texto', 'Parágrafo', 'Página', 'Ficha']);
    expect(on(tester, right), ['Ficha']);

    await tap(tester, right, 'Texto');
    expect(find.byType(NoteSheetPanel), findsNothing);
    expect(find.byType(Inspector), findsOneWidget);
    await tap(tester, right, 'Ficha');
    expect(find.byType(NoteSheetPanel), findsOneWidget);
  });

  testWidgets('Dada uma imagem escolhida, então a Imagem entra na doca', (
    tester,
  ) async {
    final h = await open(tester);
    h.doc.insertImage('/fotos/capa.png');
    await tester.pumpAndSettle();
    expect(names(tester, right), contains('Imagem'));
  });

  testWidgets('Dada uma janela baixa, então a doca rola em vez de estourar', (
    tester,
  ) async {
    await open(tester);
    tester.view.physicalSize = const Size(1366, 360);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(button(left, 'Alterações'));
    await tap(tester, left, 'Alterações');
    expect(find.byType(ChangesPanel), findsOneWidget);
  });
}
