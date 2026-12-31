// O plano de reorganização (D-165): os passos sobre uma cópia, o que se recusa,
// e o antes e o depois.
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ai/ai_diagnosis.dart';
import 'package:psito_quill/src/ai/ai_planning.dart' show versionDiff;
import 'package:psito_quill/src/ai/ai_proposals.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/structure_plan.dart';
import 'package:psito_quill_book/paragraphs.dart';

BookNode ch(String id, {List<String> beats = const []}) => BookNode(
  id: id,
  kind: BookNodeKind.chapter,
  title: id.toUpperCase(),
  file: 'capitulos/$id.odt',
  words: 10,
  beats: [for (final b in beats) Beat(b)],
);

void main() {
  late Book book;
  setUp(
    () => book = Book(
      title: 'T',
      nodes: [
        BookNode(
          id: 'p1',
          kind: BookNodeKind.part,
          title: 'Um',
          children: [
            ch('a', beats: ['x']),
            ch('b', beats: ['y']),
            ch('c'),
          ],
        ),
        BookNode(
          id: 'p2',
          kind: BookNodeKind.part,
          title: 'Dois',
          children: [ch('d')],
        ),
      ],
    ),
  );

  Planned plan(List<Map<String, Object?>> steps) {
    var n = 0;
    return planBook(book, PlanStep.parse(steps), newId: (_) => 'n${++n}');
  }

  String tree(Book b) => [
    for (final n in b.nodes)
      n.isPart ? '${n.title}(${n.children.map((c) => c.id).join(' ')})' : n.id,
  ].join(' ');

  test(
    'Dados vários passos, então cada um vale sobre o que o anterior deixou, e '
    'o livro de agora não muda',
    () {
      final p = plan([
        {'acao': 'mover', 'id': 'c', 'antes_de': 'a'},
        {
          'acao': 'criar_parte',
          'titulo': 'Meio',
          'ref': 'meio',
          'depois_de': 'p1',
          'capitulos': ['b'],
        },
        {
          'acao': 'criar_capitulo',
          'titulo': 'Ponte',
          'ref': 'ponte',
          'parte': 'meio',
          'batidas': ['chega', 'parte'],
        },
        {'acao': 'mover', 'id': 'd', 'depois_de': 'ponte'},
        {'acao': 'renomear', 'id': 'a', 'titulo': 'Alfa'},
        {'acao': 'desfazer_parte', 'id': 'p2'},
      ]);
      expect(tree(p.book), 'Um(c a) Meio(b n2 d)');
      expect(p.book.find('a')!.$1.title, 'Alfa');
      expect(p.book.find('n2')!.$1.beats.map((b) => b.text), [
        'chega',
        'parte',
      ]);
      expect(p.work.single, isA<CreateWork>());
      expect(tree(book), 'Um(a b c) Dois(d)');
    },
  );

  test('Quando desfaço uma parte com capítulos, então eles ficam no lugar', () {
    final p = plan([
      {'acao': 'desfazer_parte', 'id': 'p1'},
    ]);
    expect(tree(p.book), 'a b c Dois(d)');
  });

  test('Dado partir, fundir e mandar para os rascunhos, então o trabalho dos '
      'arquivos sai na ordem, e as batidas vão junto', () {
    final p = plan([
      {
        'acao': 'partir',
        'capitulo': 'a',
        'paragrafo': 4,
        'antes': 'Era',
        'titulo': 'A2',
        'ref': 'a2',
      },
      {'acao': 'mover', 'id': 'a2', 'depois_de': 'b'},
      {'acao': 'fundir', 'capitulo': 'a', 'com': 'b'},
      {'acao': 'para_rascunhos', 'id': 'c'},
    ]);
    expect(tree(p.book), 'Um(a n1) Dois(d)');
    expect(p.book.drafts.single.id, 'c');
    expect(p.book.find('a')!.$1.beats.map((b) => b.text), ['x', 'y']);
    expect(p.work.map((w) => w.runtimeType), [SplitWork, MergeWork, DraftWork]);
  });

  test('Dado um passo que não vale, então o plano inteiro é recusado, e diz '
      'qual', () {
    for (final (step, steps) in [
      (
        1,
        [
          {'acao': 'apagar', 'id': 'a'},
        ],
      ),
      (
        1,
        [
          {'acao': 'mover', 'id': 'a'},
        ],
      ),
      (
        1,
        [
          {'acao': 'mover', 'id': 'zz', 'parte': 'p2'},
        ],
      ),
      (
        1,
        [
          {'acao': 'mover', 'id': 'p1', 'parte': 'p2'},
        ],
      ),
      (
        1,
        [
          {'acao': 'mover', 'id': 'p1', 'depois_de': 'd'},
        ],
      ),
      (
        1,
        [
          {'acao': 'mover', 'id': 'a', 'depois_de': 'a'},
        ],
      ),
      (
        1,
        [
          {'acao': 'mover', 'id': 'a', 'parte': 'p2', 'antes_de': 'd'},
        ],
      ),
      (
        1,
        [
          {'acao': 'fundir', 'capitulo': 'a', 'com': 'c'},
        ],
      ),
      (
        1,
        [
          {'acao': 'fundir', 'capitulo': 'b', 'com': 'a'},
        ],
      ),
      (
        1,
        [
          {
            'acao': 'partir',
            'capitulo': 'a',
            'paragrafo': 1,
            'antes': 'x',
            'titulo': 't',
          },
        ],
      ),
      (
        1,
        [
          {'acao': 'partir', 'capitulo': 'a', 'paragrafo': 3, 'titulo': 't'},
        ],
      ),
      (
        1,
        [
          {'acao': 'para_rascunhos', 'id': 'p1'},
        ],
      ),
      (
        1,
        [
          {'acao': 'criar_capitulo', 'titulo': 'x' * 201},
        ],
      ),
      (
        2,
        [
          {'acao': 'para_rascunhos', 'id': 'a'},
          {'acao': 'renomear', 'id': 'a', 'titulo': 'Z'},
        ],
      ),
      (
        2,
        [
          {'acao': 'criar_capitulo', 'titulo': 'x', 'ref': 'a1'},
          {'acao': 'criar_capitulo', 'titulo': 'y', 'ref': 'a1'},
        ],
      ),
      (
        4,
        [
          for (final id in ['a', 'b', 'c', 'd'])
            {'acao': 'para_rascunhos', 'id': id},
        ],
      ),
    ]) {
      expect(
        () => plan(steps),
        throwsA(isA<PlanRefused>().having((e) => e.step, 'passo', step)),
        reason: '$steps',
      );
    }
  });

  test(
    'Dado um capítulo que muda de lugar, então só ele aparece como mudança, e '
    'não os que mudaram de número',
    () {
      final p = plan([
        {'acao': 'mover', 'id': 'a', 'parte': 'p2'},
      ]);
      final rows = treeDiff(book, p.book);
      final changed = [
        for (final r in rows)
          if (r.was == null || r.now == null) r,
      ];
      expect(changed, hasLength(2));
      expect((changed[0].was?.id, changed[0].was?.number), ('a', 1));
      expect((changed[1].now?.id, changed[1].now?.part), ('a', 'p2'));
      expect(changed[1].now?.number, 4);
    },
  );

  test('Dadas batidas no lugar das de agora, então uma igual continua feita; e '
      'se a pessoa mexeu na lista, a proposta não vale', () {
    final now = [Beat('x', done: true), Beat('y')];
    const b = BeatsProposal('a', ['z', 'x'], replaces: ['x', 'y']);
    final next = b.over(now)!;
    expect(
      [for (final n in next) (n.text, n.done)],
      [('z', false), ('x', true)],
    );
    expect(next[1].id, now[0].id);
    expect(b.over([Beat('x')]), isNull);
    expect(const BeatsProposal('a', ['z']).over(now), hasLength(3));
  });

  test('As contas: a frase longa, a fala e a palavra repetida de perto', () {
    final d = diagnose([
      'O deserto engoliu o deserto. Outro deserto veio.',
      '— Vamos embora agora mesmo — disse ela.',
      List.filled(45, 'pó').join(' '),
      '',
    ]);
    expect(d.paragraphs, 3);
    expect(d.long, 1);
    expect(d.longest.single.paragraph, 3);
    expect(d.close.single.word, 'deserto');
    expect(d.close.single.count, 3);
    // "disse ela" é do narrador.
    expect(d.spoken, 4);
    expect(d.often, isEmpty);
    expect(diagnose(const []).words, 0);
  });

  test(
    'A comparação de versões diz o que mudou, entrou e saiu, com o número de '
    'agora',
    () {
      Para p(String s, [bool it = false]) =>
          Para('Text body', [ParaRun(s, italic: it)]);
      final said = versionDiff(
        [p('Um dia longo de sol.'), p('Some daqui.'), p('Igual.'), p('Forma.')],
        [p('Um dia curto de sol.'), p('Igual.'), p('Forma.', true), p('Novo.')],
        5000,
      );
      expect(said, startsWith('Mudaram 2, entraram 1, saíram 1.'));
      expect(said, contains('[1] «'));
      expect(said, contains('saiu: «Some daqui.»'));
      expect(said, contains('[3] mudou só a formatação'));
      expect(said, contains('[4] entrou: «Novo.»'));
      expect(versionDiff([p('a')], [p('a')], 100), '');
    },
  );
}
