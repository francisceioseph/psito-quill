// "Propostas da IA" (D-165): o antes e o depois, aceitar, desfazer e a que não
// vale mais.
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ai/ai_proposals.dart';

import '../support/harness.dart';
import '../support/screens.dart';

void main() {
  final screen = inventoryScreens.firstWhere(
    (s) => s.name == 'diálogo Propostas da IA',
  );

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.tap(f);
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  testWidgets('Dadas propostas à espera, então vejo o motivo e o antes e o '
      'depois; aceito uma, desfaço, e recuso outra', (tester) async {
    final h = Harness();
    addTearDown(h.dispose);
    final d = await pumpScreen(tester, h, screen, theme: 'claro');
    final box = d.harness.workspace.ai!.proposals;
    expect(box.waiting, 3);
    expect(find.text('Reorganizar o livro'), findsOneWidget);
    expect(find.text('Antes'), findsOneWidget);
    expect(
      find.textContaining('um capítulo vazio com 1 batida'),
      findsOneWidget,
    );
    expect(find.textContaining('em dois: “O vento”'), findsOneWidget);
    // A barra diz quantas.
    expect(find.text('3 propostas da IA'), findsOneWidget);

    // As batidas: a segunda.
    final beats = box.all[1];
    final id = (beats.body! as BeatsProposal).chapter;
    int count() => d.harness.workspace.book.book!.find(id)!.$1.beats.length;
    final was = count();
    await tap(tester, find.text('Aceitar').at(1));
    expect((beats.state, count()), (ProposalState.accepted, was + 2));
    await tap(tester, find.text('Desfazer').last);
    expect((beats.state, count()), (ProposalState.undone, was));
    await tap(tester, find.text('Recusar').first);
    expect(box.waiting, 1);
  });

  testWidgets(
    'Dado que o livro mudou, então a proposta diz que não vale mais, e '
    'não se aceita',
    (tester) async {
      final h = Harness();
      addTearDown(h.dispose);
      final d = await pumpScreen(tester, h, screen, theme: 'claro');
      final books = d.harness.workspace.book;
      final id = books.book!.chapters.last.id;
      books.replaceTree(
        books.book!..find(id)!.$2.removeWhere((n) => n.id == id),
      );
      await d.settle();
      expect(find.textContaining('não vale mais'), findsWidgets);
    },
  );
}
