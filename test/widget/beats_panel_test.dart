// O painel Batidas (Etapa 13, D-112): o plano do capítulo da tela, à direita.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/l10n/gen/app_localizations_pt.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/commands/command_registry.dart';
import 'package:psito_quill/src/commands/commands_book.dart';
import 'package:psito_quill/src/commands/commands_plan.dart';
import 'package:psito_quill/src/commands/menus.dart';
import 'package:psito_quill/src/ui/atoms/w_checkbox.dart';
import 'package:psito_quill/src/ui/organisms/beats_panel.dart';
import 'package:psito_quill/src/ui/organisms/binder_panel.dart';
import 'package:psito_quill/src/ui/organisms/classic_bars.dart';
import 'package:psito_quill/src/ui/organisms/corkboard.dart';
import 'package:psito_quill/src/ui/organisms/ribbon.dart';
import 'package:psito_quill/src/ui/organisms/status_bar.dart';

import '../support/harness.dart';

/// Um livro com o capítulo 7 e 5 batidas, 3 feitas; o 6 sem batidas.
String makePlannedBook(Harness h) {
  final dir = '${h.dir.path}/Dustland.psitobook';
  createBookDir(dir);
  for (final f in ['006-a-balsa', '007-o-poco']) {
    File('test/fixtures/capitulo-curto.odt').copySync('$dir/capitulos/$f.odt');
  }
  writeBook(
    dir,
    Book(
      title: 'Dustland',
      nodes: [
        BookNode(
          id: 'c6',
          kind: BookNodeKind.chapter,
          title: 'A balsa',
          file: 'capitulos/006-a-balsa.odt',
          beats: [Beat('A travessia'), Beat('A Poeira no rio')],
        ),
        BookNode(
          id: 'c7',
          kind: BookNodeKind.chapter,
          title: 'O poço',
          file: 'capitulos/007-o-poco.odt',
          beats: [
            Beat('Chegam à boca do poço', done: true),
            Beat('Teo confessa', done: true),
            Beat('A descida: 40 nós, sem Poeira', done: true),
            Beat('No fundo, a pedra trabalhada'),
            Beat('A corda é cortada'),
          ],
        ),
      ],
    ),
  );
  return dir;
}

Future<Harness> pumpBookApp(WidgetTester tester, {Harness? harness}) async {
  await tester.binding.setSurfaceSize(const Size(1500, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  final h = harness ?? Harness();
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

/// Abre o livro e o capítulo [id] na tela.
Future<String> openChapter(WidgetTester tester, Harness h, String id) async {
  final dir = makePlannedBook(h);
  await tester.runAsync(() => h.workspace.openPath(dir));
  await tester.pump();
  final node = h.workspace.book.book!.findAny(id)!;
  h.workspace.openChapter(node);
  await tester.pumpAndSettle();
  return dir;
}

/// O registro da página, pela barra do tema.
CommandRegistry commandsOf(WidgetTester tester) {
  final bar = tester.widget(
    find.byWidgetPredicate((w) => w is Ribbon || w is ClassicMenuBar),
  );
  return (bar as dynamic).commands as CommandRegistry;
}

List<String> savedBeats(String dir, String id) => [
  for (final b in readBook(dir).findAny(id)!.beats)
    '${b.text}${b.done ? ' ✓' : ''}',
];

void main() {
  Harness? current;
  tearDown(() {
    current?.dispose();
    current = null;
  });

  Finder inPanel(Finder f) =>
      find.descendant(of: find.byType(BeatsPanel), matching: f);

  Future<void> openBeats(WidgetTester tester, Harness h) async {
    commandsOf(tester).run(PlanCommandIds.beats);
    await tester.pumpAndSettle();
    expect(find.byType(BeatsPanel), findsOneWidget);
  }

  testWidgets('Dado o capítulo 7 na tela, quando abro o painel Batidas, então '
      'vejo as 5 batidas e "3 de 5"', (tester) async {
    final h = current = await pumpBookApp(tester);
    await openChapter(tester, h, 'c7');
    await openBeats(tester, h);
    expect(inPanel(find.text('3 de 5')), findsOneWidget);
    for (final t in [
      'Chegam à boca do poço',
      'Teo confessa',
      'A descida: 40 nós, sem Poeira',
      'No fundo, a pedra trabalhada',
      'A corda é cortada',
    ]) {
      expect(inPanel(find.text(t)), findsOneWidget);
    }
    // A caixa de marcar tem o nome da batida para o leitor de tela.
    expect(
      tester.getSemantics(inPanel(find.text('Teo confessa'))),
      matchesSemantics(
        label: 'Teo confessa',
        isChecked: true,
        hasCheckedState: true,
        hasTapAction: true,
        hasFocusAction: true,
        isFocusable: true,
        hasEnabledState: true,
        isEnabled: true,
      ),
    );
  });

  testWidgets('Quando escrevo no "Nova batida" e aperto Enter, então a batida '
      'entra no fim e o livro.json é gravado', (tester) async {
    final h = current = await pumpBookApp(tester);
    final dir = await openChapter(tester, h, 'c7');
    await openBeats(tester, h);
    await tester.enterText(inPanel(find.byType(TextField)), 'Ana sobe sozinha');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(savedBeats(dir, 'c7').last, 'Ana sobe sozinha');
    expect(inPanel(find.text('3 de 6')), findsOneWidget);
  });

  testWidgets('Quando marco uma batida, então o fichário, o cartão da cortiça '
      'e a barra de estado dizem "4/5"', (tester) async {
    final h = current = await pumpBookApp(tester);
    final dir = await openChapter(tester, h, 'c7');
    await openBeats(tester, h);
    await tester.tap(inPanel(find.text('No fundo, a pedra trabalhada')));
    await tester.pumpAndSettle();
    expect(savedBeats(dir, 'c7')[3], 'No fundo, a pedra trabalhada ✓');
    expect(
      find.descendant(
        of: find.byType(StatusBar),
        matching: find.text('Batidas 4/5'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byType(BinderPanel), matching: find.text('4/5')),
      findsOneWidget,
    );
    commandsOf(tester).run(BookCommandIds.corkboard);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(Corkboard),
        matching: find.textContaining('Batidas 4/5'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Quando removo uma batida e aperto "Desfazer", então ela volta '
      'no mesmo lugar', (tester) async {
    final h = current = await pumpBookApp(tester);
    final dir = await openChapter(tester, h, 'c7');
    await openBeats(tester, h);
    await tester.tap(
      inPanel(find.bySemanticsLabel('Remover a batida: Teo confessa')),
    );
    await tester.pumpAndSettle();
    expect(savedBeats(dir, 'c7'), isNot(contains('Teo confessa ✓')));
    expect(find.text('Batida removida.'), findsOneWidget);
    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();
    expect(savedBeats(dir, 'c7')[1], 'Teo confessa ✓');
  });

  testWidgets('Dada uma batida com foco, quando aperto Alt+↓, então ela desce '
      'uma posição (sem arrastar, WCAG 2.5.7)', (tester) async {
    final h = current = await pumpBookApp(tester);
    final dir = await openChapter(tester, h, 'c7');
    await openBeats(tester, h);
    // O foco na caixa da primeira batida, pelo Tab a partir do título.
    final box = find.descendant(
      of: inPanel(find.byType(WCheckbox)).first,
      matching: find.byType(Focus),
    );
    final node = tester.widget<Focus>(box.first).focusNode;
    if (node != null) {
      node.requestFocus();
    } else {
      Focus.of(tester.element(find.text('Chegam à boca do poço')))
          .requestFocus();
    }
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<WCheckbox>()
          ?.label,
      'Chegam à boca do poço',
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(savedBeats(dir, 'c7').take(2), [
      'Teo confessa ✓',
      'Chegam à boca do poço ✓',
    ]);
    // O foco foi junto: mais um Alt+↓ a desce de novo.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(savedBeats(dir, 'c7')[2], 'Chegam à boca do poço ✓');
  });

  testWidgets('Dado "Neste capítulo", então aparecem as notas cujo nome ou '
      'apelido está no texto do capítulo', (tester) async {
    final h = current = await pumpBookApp(tester);
    final dir = await openChapter(tester, h, 'c7');
    // O texto do capítulo, pela cópia do motor (o falso).
    h.kit.bodyParagraphs = ['A Poeira cobria a boca do poço.'];
    final b = h.workspace.book.book!;
    b.notes.addAll([
      BookNote(id: 'n1', name: 'A Poeira', file: 'notas/a-poeira.odt'),
      BookNote(id: 'n2', name: 'Ninguém Aqui', file: 'notas/x.odt'),
    ]);
    writeBook(dir, b);
    await openBeats(tester, h);
    // A cópia do motor (o falso) e o isolate: tempo de verdade, com quadros.
    for (
      var i = 0;
      i < 10 && inPanel(find.text('A Poeira')).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(inPanel(find.text('Neste capítulo')), findsOneWidget);
    expect(inPanel(find.text('A Poeira')), findsOneWidget);
    expect(inPanel(find.text('Ninguém Aqui')), findsNothing);
  });

  test('Dado o Clássico 97, então o menu Livro tem "Batidas do capítulo" e '
      '"Roteiro do livro" (o classic_parity_test)', () {
    final menu = editorMenus(AppLocalizationsPt())
        .firstWhere((m) => m.items.contains(BookCommandIds.newChapter));
    expect(
      menu.items,
      containsAll([PlanCommandIds.beats, PlanCommandIds.roteiro]),
    );
    expect(AppLocalizationsPt().commandBeats, 'Batidas do capítulo');
    expect(AppLocalizationsPt().commandRoteiro, 'Roteiro do livro');
  });
}
