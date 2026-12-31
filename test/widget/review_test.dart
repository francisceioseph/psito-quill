// A revisão redesenhada (D-158): um cartão por decisão, a seleção que liga o
// cartão ao trecho nos dois sentidos, e o cartão sobre o texto.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/document/review.dart';
import 'package:psito_quill/src/ui/molecules/review_card.dart';
import 'package:psito_quill/src/ui/molecules/w_list_row.dart';
import 'package:psito_quill/src/ui/organisms/changes_panel.dart';
import 'package:psito_quill/src/ui/organisms/document_view.dart';
import 'package:psito_quill/src/ui/organisms/review_hover.dart';
import 'package:psito_quill/src/ui/tokens/tokens.dart';

import '../support/harness.dart';
import '../support/screens.dart' show addReviewSample, hoverReview;

void main() {
  late Harness h;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  Future<void> pumpApp(
    WidgetTester tester, {
    bool panel = true,
    String? why,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1500, 900);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    h = Harness();
    addTearDown(h.dispose);
    why == null ? addReviewSample(h) : addReviewSample(h, why: why);
    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
      ),
    );
    h.doc.open('/livro/cap.odt');
    h.kit.emitState('.uno:AcceptAllTrackedChanges', 'enabled');
    await settle(tester);
    if (panel) {
      await tester.tap(find.bySemanticsLabel('Alterações').first);
      await settle(tester);
    }
  }

  Finder inPanel(Finder f) =>
      find.descendant(of: find.byType(ChangesPanel), matching: f);
  Finder inHover(Finder f) =>
      find.descendant(of: find.byType(ReviewHoverLayer), matching: f);

  testWidgets('seis pedaços do motor viram quatro cartões, cada tipo com a '
      'cor dele e o texto inteiro', (tester) async {
    await pumpApp(tester);
    expect(inPanel(find.text('4 alterações')), findsOneWidget);
    for (final kind in ['Inserção', 'Troca', 'Movido', 'Formatação']) {
      expect(inPanel(find.text(kind)), findsOneWidget, reason: kind);
    }
    expect(
      inPanel(find.textContaining('Depois de uma eternidade')),
      findsOneWidget,
    );
    final colors = QuillTokens.of(tester.element(find.byType(ChangesPanel)))
        .colors;
    final rows = tester.widgetList<WListRow>(inPanel(find.byType(WListRow)));
    expect(rows.map((r) => r.accent).toSet(), {
      colors.changeInsert,
      colors.changeSwap,
      colors.changeMove,
      colors.changeFormat,
    });
  });

  testWidgets('clicar no cartão o escolhe e leva ao começo do trecho; clicar '
      'no trecho escolhe o cartão; clicar fora solta', (tester) async {
    await pumpApp(tester);
    h.kit.mice.clear();
    await tester.tap(inPanel(find.text('Movido')));
    await tester.pump();
    expect(h.doc.pickedReview!.kind, ReviewKind.move);
    expect(inPanel(find.text('3 de 4')), findsOneWidget);
    // A linha de cima, e não a primeira que o motor manda.
    expect(h.kit.mice.first.$3, 3140);

    Future<void> click(Offset twips) async {
      final view = find.byType(DocumentView);
      final g = PageGeometry(
        zoom: h.doc.zoom,
        viewSize: tester.getSize(view),
        documentTwips: h.doc.documentSize,
        devicePixelRatio: 1,
      );
      await tester.tapAt(
        tester.getTopLeft(view) + g.toLocal(twips & Size.zero).topLeft,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(const Duration(milliseconds: 600));
    }

    await click(const Offset(4500, 2140));
    expect(h.doc.pickedReview!.kind, ReviewKind.swap);
    final row = tester
        .widgetList<WListRow>(inPanel(find.byType(WListRow)))
        .singleWhere((r) => r.selected!);
    expect(row.semanticLabel, contains('sai: Depois de uma eternidade,'));
    await click(const Offset(4500, 2600));
    expect(h.doc.pickedReview, isNull);
  });

  testWidgets('um motivo comprido abre inteiro no painel, sem escolher o '
      'cartão', (tester) async {
    final why = List.filled(120, 'palavra').join(' ');
    await pumpApp(tester, why: why);
    final text = inPanel(find.text(why));
    final closed = tester.getSize(text).height;
    await tester.tap(inPanel(find.bySemanticsLabel('Mostrar tudo')));
    await tester.pump();
    expect(tester.getSize(text).height, greaterThan(closed));
    expect(h.doc.pickedReview, isNull);
  });

  testWidgets('no cartão sobre o texto, o motivo aberto rola e os botões ficam '
      'à vista', (tester) async {
    final why = List.filled(600, 'palavra').join(' ');
    await pumpApp(tester, panel: false, why: why);
    final mouse = await hoverReview(tester, h, const Offset(2000, 2100));
    addTearDown(mouse.removePointer);
    final accept = inHover(find.bySemanticsLabel('Aceitar'));
    expect(accept, findsOneWidget);
    await tester.tap(inHover(find.bySemanticsLabel('Mostrar tudo')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.widget<Text>(inHover(find.text(why))).maxLines, isNull);
    expect(tester.getRect(accept).bottom, lessThan(900));
    await tester.tap(accept);
    await settle(tester);
    expect(h.kit.changes.map((c) => c.index), isNot(contains(2)));
  });

  testWidgets('as setas do painel andam pelos cartões e dão a volta', (
    tester,
  ) async {
    await pumpApp(tester);
    h.doc.pickReview(h.doc.review.last);
    await tester.pump();
    await tester.tap(inPanel(find.bySemanticsLabel('Próxima alteração')));
    await tester.pump();
    expect(h.doc.pickedReview!.kind, ReviewKind.insert);
    await tester.tap(inPanel(find.bySemanticsLabel('Alteração anterior')));
    await tester.pump();
    expect(h.doc.pickedReview!.kind, ReviewKind.format);
  });

  testWidgets('aceitar uma troca aceita os dois pedaços', (tester) async {
    await pumpApp(tester);
    final card = find.ancestor(
      of: inPanel(find.text('Troca')),
      matching: find.byType(WListRow),
    );
    await tester.tap(
      find.descendant(of: card, matching: find.bySemanticsLabel('Aceitar')),
    );
    await settle(tester);
    expect(h.kit.changes.map((c) => c.index), [1, 4, 5, 6]);
    expect(inPanel(find.text('3 alterações')), findsOneWidget);
  });

  testWidgets('D-159 um lote se rejeita de uma vez, e nenhuma outra alteração '
      'sai junto', (tester) async {
    await pumpApp(tester);
    expect(inPanel(find.text('Lote “repetições”')), findsOneWidget);
    // O nome do lote não se mistura com o motivo.
    expect(
      inPanel(find.text('Repete o “Depois” da linha de cima')),
      findsOneWidget,
    );
    await tester.tap(
      inPanel(find.bySemanticsLabel('Rejeitar o lote “repetições”')),
    );
    await settle(tester);
    expect(h.kit.changes.map((c) => c.index), [1, 4, 5, 6]);
    expect(inPanel(find.textContaining('Lote')), findsNothing);
  });

  testWidgets('com o painel fechado, a lista só é pedida quando o mouse para '
      'no texto; o cartão aceita sem o clique ir ao motor, e o Esc o tira', (
    tester,
  ) async {
    await pumpApp(tester, panel: false);
    expect(h.kit.requestedValues, isNot(contains('.uno:AcceptTrackedChanges')));
    var mouse = await hoverReview(tester, h, const Offset(3000, 3400));
    expect(h.kit.requestedValues, contains('.uno:AcceptTrackedChanges'));
    expect(inHover(find.text('Movido')), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(inHover(find.byType(ReviewSummary)), findsNothing);

    await mouse.removePointer();
    mouse = await hoverReview(tester, h, const Offset(4500, 2140));
    expect(inHover(find.text('Troca')), findsOneWidget);
    h.kit.mice.clear();
    await mouse.moveTo(tester.getCenter(inHover(find.text('Rejeitar'))));
    await tester.pump(const Duration(milliseconds: 600));
    expect(inHover(find.text('Troca')), findsOneWidget, reason: 'fica');
    await mouse.down(tester.getCenter(inHover(find.text('Rejeitar'))));
    await mouse.up();
    await tester.pump(const Duration(milliseconds: 600));
    expect(h.kit.mice, isEmpty);
    expect(h.kit.changes.map((c) => c.index), [1, 4, 5, 6]);
    expect(inHover(find.byType(ReviewSummary)), findsNothing);
    await mouse.removePointer();
  });

  testWidgets('escrever solta a lista velha: o trecho pode ter andado', (
    tester,
  ) async {
    await pumpApp(tester, panel: false);
    final mouse = await hoverReview(tester, h, const Offset(3000, 3400));
    addTearDown(mouse.removePointer);
    expect(h.doc.changes, isNotEmpty);
    h.doc.insertText('x');
    await tester.pump();
    expect(h.doc.changes, isEmpty);
    expect(h.doc.changesFresh, isFalse);
    expect(inHover(find.byType(ReviewSummary)), findsNothing);
  });
}
