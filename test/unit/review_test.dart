// As alterações como a pessoa as decide (D-158): o texto inteiro da cópia que
// a 24.2 gravou, casado com a lista que ela mandou na mesma sonda.
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/document/review.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';

TrackedChange change(
  int index,
  TrackedChangeKind kind,
  String description, {
  List<Rect> range = const [],
  String author = 'IA',
}) => TrackedChange(
  index: index,
  kind: kind,
  author: author,
  description: description,
  range: range,
);

const insert = TrackedChangeKind.insert, delete = TrackedChangeKind.delete;

/// A lista da sonda: os trechos cortados e o começo fora de ordem.
final engine = [
  change(6, insert, 'Inserir “ Texto n...meco. ”'),
  change(
    1,
    insert,
    'Inserir “ Ele se ...escuro.”',
    range: const [
      Rect.fromLTWH(1417, 1970, 6998, 275),
      Rect.fromLTWH(4917, 1694, 6139, 275),
    ],
  ),
  change(2, delete, 'Excluir “ Ele se ...escuro.”'),
  change(
    3,
    delete,
    'Excluir “Depois d...idade, ”',
    range: const [Rect.fromLTWH(1418, 2798, 2619, 275)],
  ),
  change(
    4,
    insert,
    'Inserir “A chave girou, e ”',
    range: const [Rect.fromLTWH(4037, 2798, 1633, 275)],
  ),
  change(5, TrackedChangeKind.format, 'Atributos modificados'),
];

void main() {
  final copy = File('test/fixtures/revisao-24.2.xml').readAsStringSync();
  final texts = parseReviewTexts(copy);

  test('a cópia da 24.2 dá o texto inteiro de cada alteração', () {
    expect(texts.map((t) => t.kind), engine.map((c) => c.kind));
    expect(texts[0].text, '\nTexto novo no comeco. ');
    expect(texts[1].text, startsWith('\nEle se levantou, puxou a calça'));
    expect(texts[1].moveId, isNotNull);
    expect(texts[2].moveId, texts[1].moveId);
    expect(texts[3].text, 'Depois de uma eternidade, ');
    expect(texts[4].touches, isTrue, reason: 'colada na exclusão');
    expect(texts[5].text, 'muito');
    expect(texts[5].touches, isFalse);
  });

  test('junta a troca e as duas pontas do movido', () {
    expect(reviewNeedsCopy(engine, texts), isFalse);
    final items = reviewItems(engine, texts);
    expect(items.map((i) => i.kind), [
      ReviewKind.insert,
      ReviewKind.move,
      ReviewKind.swap,
      ReviewKind.format,
    ]);
    expect(items[1].changes.map((c) => c.index), [1, 2]);
    expect(items[1].words, 15);
    expect(items[2].removed, 'Depois de uma eternidade, ');
    expect(items[2].added, 'A chave girou, e ');
    expect(items[3].added, 'muito');
    expect(items[3].note, 'Atributos modificados');
    // O começo é a linha de cima, que o motor não manda primeiro.
    expect(startOf(items[1].lead.range)!.top, 1694);
  });

  test('sem a cópia, vale o trecho do motor, e a troca sai pela posição', () {
    expect(reviewNeedsCopy(engine, const []), isTrue);
    final items = reviewItems(engine, const []);
    expect(items.map((i) => i.kind), [
      ReviewKind.insert,
      ReviewKind.insert,
      ReviewKind.delete,
      ReviewKind.swap,
      ReviewKind.format,
    ]);
    expect(items[1].added, ' Ele se …escuro.');
    expect(items[3].removed, 'Depois d…idade, ');
  });

  test(
    'uma já decidida some da lista, e as outras casam com a cópia velha',
    () {
      final items = reviewItems([engine[0], ...engine.skip(3)], texts);
      expect(items[1].removed, 'Depois de uma eternidade, ');
      expect(items[2].added, 'muito');
    },
  );

  test('autores diferentes não fazem uma troca', () {
    final items = reviewItems([
      change(
        1,
        delete,
        'Excluir “a”',
        range: const [Rect.fromLTWH(0, 0, 100, 275)],
      ),
      change(
        2,
        insert,
        'Inserir “b”',
        author: 'Ana',
        range: const [Rect.fromLTWH(100, 0, 100, 275)],
      ),
    ], const []);
    expect(items, hasLength(2));
  });

  test('o texto apagado na região, uma nota no meio e um trecho enorme', () {
    final long = List.filled(300, 'palavra').join(' ');
    final t = parseReviewTexts(
      '<office:text><text:tracked-changes>'
      '<text:changed-region text:id="a"><text:deletion><office:change-info>'
      '<dc:creator>Ana</dc:creator></office:change-info><text:p>fim</text:p>'
      '<text:p>come&amp;ço</text:p></text:deletion></text:changed-region>'
      '<text:changed-region text:id="b"><text:insertion/></text:changed-region>'
      '</text:tracked-changes><text:p>x<text:change text:change-id="a"/>'
      '<text:change-start text:change-id="b"/>$long<text:note><text:p>nota'
      '</text:p></text:note><text:s text:c="2"/>z'
      '<text:change-end text:change-id="b"/></text:p></office:text>',
    );
    expect(t[0].text, 'fim\ncome&ço');
    expect(t[1].touches, isTrue);
    expect(t[1].text.length, ReviewText.limit);
    expect(t[1].cut, isTrue);
    expect(t[1].words, 301);
    expect(t[1].tail, endsWith('palavra  z'));
  });

  test('sem alterações, ou com o XML pela metade, a lista é vazia', () {
    expect(parseReviewTexts('<office:text><text:p>a</text:p>'), isEmpty);
    expect(parseReviewTexts('<text:tracked-changes><text:p'), isEmpty);
  });

  test('o nome do programa é o que a pessoa conhece', () {
    expect(aiProgramName('local-agent-mode-psito-quill-teste'), 'Claude');
    expect(aiProgramName('claude-ai'), 'Claude');
    expect(aiProgramName('claude-code'), 'Claude Code');
    expect(aiProgramName('Cursor'), 'Cursor');
    expect(reviewAuthor('IA (local-agent-mode-x)'), 'IA (Claude)');
    expect(reviewAuthor('Francisca (tia)'), 'Francisca (tia)');
  });

  test('dois parágrafos movidos juntos são um cartão só, com a quebra que '
      'sobra; aceitar manda todas as partes', () {
    final moved = parseReviewTexts(
      File('test/fixtures/movidos-24.2.xml').readAsStringSync(),
    );
    final list = [
      change(9, insert, 'Inserir “ de Boral”'),
      change(10, delete, 'Excluir “ ”'),
      change(11, delete, 'Excluir “Curto aqui. ”'),
      change(12, delete, 'Excluir “O segund...nhecer.”'),
      change(13, insert, 'Inserir “ Curto aqui.”'),
      change(14, insert, 'Inserir “ O segun...nhecer.”'),
    ];
    final items = reviewItems(list, moved);
    expect(items.map((r) => r.kind), [ReviewKind.insert, ReviewKind.move]);
    expect({for (final c in items[1].changes) c.index}, {10, 11, 12, 13, 14});
    expect(items[1].added.trim(), startsWith('Curto aqui.\n'));
    expect(items[1].added, contains('O segundo parágrafo'));
  });

  test('um parágrafo curto que o motor não disse ser movido também casa', () {
    String region(String id, String kind) =>
        '<text:changed-region text:id="$id"><text:$kind><office:change-info/>'
        '</text:$kind></text:changed-region>';
    String mark(String id, String text) =>
        '<text:change-start text:change-id="$id"/>$text'
        '<text:change-end text:change-id="$id"/>';
    final texts = parseReviewTexts(
      '<office:text><text:tracked-changes>${region('a', 'deletion')}'
      '${region('b', 'insertion')}</text:tracked-changes><text:p>'
      '${mark('a', 'Curto aqui.')} meio ${mark('b', 'Curto aqui.')}</text:p>'
      '</office:text>',
    );
    final list = [
      change(1, delete, 'Excluir “Curto aqui.”'),
      change(2, insert, 'Inserir “Curto aqui.”'),
    ];
    expect(reviewItems(list, texts).single.kind, ReviewKind.move);
    // De outra pessoa, são duas decisões.
    expect(
      reviewItems([
        list[0],
        change(2, insert, 'Inserir “Curto aqui.”', author: 'Ana'),
      ], texts),
      hasLength(2),
    );
  });

  test('D-159 o apagar em pedaços, a quebra que fica e a troca de estilo são '
      'um cartão cada', () {
    String region(String id, String kind) =>
        '<text:changed-region text:id="$id"><text:$kind><office:change-info/>'
        '</text:$kind></text:changed-region>';
    String mark(String id, String text) =>
        '<text:change-start text:change-id="$id"/>$text'
        '<text:change-end text:change-id="$id"/>';
    List<ReviewItem> items(List<(String, String)> parts) => reviewItems(
      [
        for (final (i, (kind, text)) in parts.indexed)
          change(i, kind == 'deletion' ? delete : insert, '“$text”'),
      ],
      parseReviewTexts(
        '<office:text><text:tracked-changes>'
        '${[for (final (i, (kind, _)) in parts.indexed) region('r$i', kind)].join()}'
        '</text:tracked-changes><text:p>'
        '${[for (final (i, (_, text)) in parts.indexed) mark('r$i', text)].join()}'
        '</text:p></office:text>',
      ),
    );
    const out = 'deletion', put = 'insertion';
    final style = items([(out, 'Querida Ana,'), (put, 'Querida Ana,')]).single;
    expect((style.kind, style.changes.length), (ReviewKind.format, 2));
    final swap = items([(out, 'um '), (out, 'poço'), (put, 'o lago')]).single;
    expect((swap.kind, swap.removed), (ReviewKind.swap, 'um poço'));
    // Uma troca comum continua a de sempre.
    expect(items([(out, 'a'), (put, 'b')]).single.kind, ReviewKind.swap);
  });

  test('D-159 o lote é só das IAs', () {
    ReviewItem of(String author) => ReviewItem(
      kind: ReviewKind.insert,
      changes: [
        TrackedChange(
          index: 0,
          kind: insert,
          author: author,
          comment: '[a b] c',
        ),
      ],
    );
    expect((of('IA (Claude)').lot, of('IA (Claude)').comment), ('a b', 'c'));
    expect((of('Ana').lot, of('Ana').comment), ('', '[a b] c'));
  });

  test('o motivo vem sem a quebra que o motor acrescenta', () {
    const c = TrackedChange(
      index: 1,
      kind: insert,
      author: 'IA',
      description: 'Inserir “um”',
      comment: 'repete\n',
      range: [],
    );
    expect(reviewItems([c], const []).single.comment, 'repete');
  });
}
