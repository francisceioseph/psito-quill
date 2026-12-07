// O Roteiro (Etapa 13, D-112): as batidas do livro, uma coluna por capítulo.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/commands/commands_plan.dart';
import 'package:psito_quill/src/ui/organisms/document_view.dart';
import 'package:psito_quill/src/ui/organisms/roteiro_view.dart';

import '../support/harness.dart';
import 'beats_panel_test.dart'
    show commandsOf, makePlannedBook, pumpBookApp, savedBeats;

void main() {
  Harness? current;
  tearDown(() {
    current?.dispose();
    current = null;
  });

  Finder inRoteiro(Finder f) =>
      find.descendant(of: find.byType(RoteiroView), matching: f);

  Future<String> openRoteiro(WidgetTester tester, Harness h) async {
    final dir = makePlannedBook(h);
    await tester.runAsync(() => h.workspace.openPath(dir));
    await tester.pumpAndSettle();
    commandsOf(tester).run(PlanCommandIds.roteiro);
    await tester.pumpAndSettle();
    expect(find.byType(RoteiroView), findsOneWidget);
    expect(find.byType(DocumentView), findsNothing, reason: 'a página sai');
    return dir;
  }

  testWidgets('Dado o Roteiro, quando arrasto uma batida do 6 para o 7, então '
      'ela sai do 6 e entra no 7, na posição solta', (tester) async {
    final h = current = await pumpBookApp(tester);
    final dir = await openRoteiro(tester, h);
    final drag = await tester.startGesture(
      tester.getCenter(inRoteiro(find.text('A travessia'))),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await drag.moveBy(const Offset(20, 0));
    await tester.pump();
    await drag.moveTo(tester.getCenter(inRoteiro(find.text('Teo confessa'))));
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();
    expect(savedBeats(dir, 'c6'), ['A Poeira no rio']);
    expect(savedBeats(dir, 'c7').take(3), [
      'Chegam à boca do poço ✓',
      'A travessia',
      'Teo confessa ✓',
    ]);
  });

  testWidgets('Dado o Roteiro, quando uso "Mover para o capítulo…" pelo '
      'teclado, então dá o mesmo', (tester) async {
    final h = current = await pumpBookApp(tester);
    final dir = await openRoteiro(tester, h);
    // O foco no cartão da batida, e o Shift+F10 abre a escolha.
    Focus.of(tester.element(inRoteiro(find.text('A travessia'))))
        .requestFocus();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.f10);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(find.text('Mover para o capítulo'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('O poço').last);
    await tester.pumpAndSettle();
    expect(savedBeats(dir, 'c6'), ['A Poeira no rio']);
    expect(savedBeats(dir, 'c7').last, 'A travessia');
  });

  testWidgets('Dado o Roteiro com o filtro "Poeira", então só as batidas com '
      '"Poeira" aparecem, e as colunas vazias somem', (tester) async {
    final h = current = await pumpBookApp(tester);
    final dir = await openRoteiro(tester, h);
    // Um terceiro capítulo, sem nada com Poeira.
    final b = readBook(dir);
    b.nodes.add(
      BookNode(
        id: 'c8',
        kind: BookNodeKind.chapter,
        title: 'Quem desce sozinho',
        file: 'capitulos/007-o-poco.odt',
        beats: [Beat('Ana desce')],
      ),
    );
    h.workspace.book.book!.nodes.add(b.nodes.last);
    await tester.enterText(inRoteiro(find.byType(TextField)), 'poeira');
    await tester.pumpAndSettle();
    expect(inRoteiro(find.text('A Poeira no rio')), findsOneWidget);
    expect(
      inRoteiro(find.text('A descida: 40 nós, sem Poeira')),
      findsOneWidget,
    );
    expect(inRoteiro(find.text('A travessia')), findsNothing);
    expect(inRoteiro(find.text('Teo confessa')), findsNothing);
    expect(inRoteiro(find.text('Quem desce sozinho')), findsNothing);
    // "Por fazer" tira a feita.
    await tester.tap(inRoteiro(find.text('Por fazer')));
    await tester.pumpAndSettle();
    expect(inRoteiro(find.text('A descida: 40 nós, sem Poeira')), findsNothing);
    expect(inRoteiro(find.text('O poço')), findsNothing);
    expect(inRoteiro(find.text('A Poeira no rio')), findsOneWidget);
    // O Esc volta à página.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(RoteiroView), findsNothing);
  });
}
