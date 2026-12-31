// A página "Propostas da IA" (D-166): o motivo, o que muda, e a resposta.
import 'package:bolso/src/library.dart';
import 'package:bolso/src/sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill_book/proposals.dart';
import 'package:psito_quill_sync/packet.dart';

import 'support.dart';

const _folder = 'Terra.psitobook';

Proposal _of(String id, ProposalBody body, {String why = 'O ritmo pede.'}) =>
    Proposal(
      id: id,
      kind: body.kind,
      program: 'claude-ai',
      at: DateTime(2026, 12, 31, 9),
      why: why,
      body: body,
    );

void main() {
  Future<Library> open(WidgetTester tester, List<Proposal> all) async {
    final phone = FakePhone(tempRoot());
    writeSmallBook('${phone.root}/livros/$_folder');
    final library = await pumpBolso(
      tester,
      phone,
      sync: (l) => PhoneSync(phone, l, phone.root)
        ..computer = (Computer(
          key: 'k',
          fingerprint: List.filled(32, 1),
          hosts: const [],
          port: 1,
        )..books['l1'] = _folder),
    );
    library.proposals.keep(_folder, all);
    await tester.pumpAndSettle();
    return library;
  }

  FilledButton accept(WidgetTester tester) =>
      tester.widget(find.widgetWithText(FilledButton, 'Aceitar'));

  testWidgets('Dada uma reorganização, então a página mostra o que muda; '
      'aceita, ela diz o que falta, e dá para voltar atrás', (tester) async {
    final library = await open(tester, [
      _of(
        'p1',
        StructureProposal([
          {'acao': 'fundir', 'capitulo': 'c1', 'com': 'c2'},
          {'acao': 'criar_capitulo', 'titulo': 'A volta', 'depois_de': 'c1'},
        ]),
      ),
    ]);
    await tester.tap(find.text('1 proposta da IA'));
    await tester.pumpAndSettle();
    expect(find.text('Reorganizar o livro'), findsOneWidget);
    expect(find.textContaining('IA (Claude)'), findsOneWidget);
    expect(find.text('O ritmo pede.'), findsOneWidget);
    expect(find.text('Junta “O poço” no fim de “A poeira”'), findsOneWidget);
    expect(find.text('−  2. O poço'), findsOneWidget);
    expect(find.text('+  2. A volta'), findsOneWidget);
    expect(find.bySemanticsLabel('Sai: 2. O poço'), findsOneWidget);

    await tester.tap(find.text('Aceitar'));
    await tester.pumpAndSettle();
    expect(library.proposals.answerOf(_folder, 'p1'), isTrue);
    expect(find.textContaining('Aceita. O computador muda'), findsOneWidget);
    // Nada muda aqui: quem aplica é o computador.
    expect(library.open(library.dirOf(_folder)!)!.chapters.length, 2);
    await tester.tap(find.text('Voltar atrás'));
    await tester.pumpAndSettle();
    expect(library.proposals.hasAnswers(_folder), isFalse);

    library.proposals
      ..answer(_folder, 'p1', true)
      ..settle(_folder, 'p1', true, (
        outcome: ProposalOutcome.tracked,
        title: 'O poço',
      ));
    await tester.pumpAndSettle();
    expect(find.textContaining('“O poço” tem alterações'), findsOneWidget);
    expect(accept(tester).onPressed, isNotNull);
    library.proposals.keep(_folder, const []);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Nenhuma proposta por enquanto'),
      findsOneWidget,
    );
  });

  testWidgets('Dada uma que não vale mais, então só se recusa; as batidas e a '
      'ficha dizem o que entra', (tester) async {
    tester.view
      ..physicalSize = const Size(1200, 6000)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await open(tester, [
      _of('p1', const BeatsProposal('sumiu', ['x'])),
    ]);
    await tester.tap(find.text('1 proposta da IA'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ela não vale mais'), findsOneWidget);
    expect(accept(tester).onPressed, isNull);

    final long = List.filled(40, 'Fala pouco e olha muito.').join(' ');
    await tester.pumpWidget(const SizedBox());
    await open(tester, [
      _of('p2', const BeatsProposal('c1', ['A volta'])),
      _of('p3', NoteProposal(note: 'n1', aliases: const ['Téo'], text: long)),
    ]);
    await tester.tap(find.text('2 propostas da IA'));
    await tester.pumpAndSettle();
    expect(find.text('Batidas para “A poeira”'), findsOneWidget);
    expect(find.text('No fim das que já há:'), findsOneWidget);
    expect(find.text('Teo · Personagem'), findsOneWidget);
    expect(find.text('Apelidos: Téo'), findsOneWidget);
    expect(find.text('Mostrar tudo'), findsOneWidget);
    await tester.tap(find.text('Mostrar tudo'));
    await tester.pumpAndSettle();
    expect(find.text('Mostrar menos'), findsOneWidget);
  });
}
