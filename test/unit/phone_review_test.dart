// O que o telefone decide na Revisão (D-161), sem o motor: quem é cada
// sugestão, o texto com as decisões por cima, o pacote, e o lugar de um
// comentário novo.
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/document/suggestions.dart' show PendingDoc;
import 'package:psito_quill/src/document/phone_review.dart';
import 'package:psito_quill_book/chapter_text.dart';
import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_book/review.dart';
import 'package:psito_quill_book/review_view.dart';
import 'package:psito_quill_sync/packet.dart';

import '../support/tracked.dart';

String _xml(String body) =>
    '<office:document-content><office:automatic-styles/><office:body>'
    '<office:text>$body</office:text></office:body></office:document-content>';

ReviewKey _key(int nth, int of, {String was = 'a'}) => (
  kind: 'swap',
  author: 'IA (Claude)',
  date: '2026-12-29T21:57:00',
  was: was,
  now: 'b',
  nth: nth,
  of: of,
);

void main() {
  final t = Tracked();
  final body =
      '<text:p>Lá embaixo, ${t.del('uma luz', why: 'Mais claro.')}'
      '${t.ins('um clarão', why: 'Mais claro.')} se mexeu.</text:p>'
      '<text:p>Não disse ${t.del('absolutamente ')}nada.</text:p>'
      '<text:p>Era ${t.del('tarde')}, era ${t.del('tarde')}.</text:p>';
  final xml = _xml(t.around(body));
  final all = suggestionsOn(xml);

  test('Dado um capítulo com sugestões, então cada uma tem a sua chave, e as '
      'iguais se contam', () {
    expect(
      [for (final s in all) (s.item.kind, s.key.was, s.key.now)],
      [
        (ReviewKind.swap, 'uma luz', 'um clarão'),
        (ReviewKind.delete, 'absolutamente ', ''),
        (ReviewKind.delete, 'tarde', ''),
        (ReviewKind.delete, 'tarde', ''),
      ],
    );
    expect(
      [for (final s in all) (s.key.nth, s.key.of)],
      [(1, 1), (1, 1), (1, 2), (2, 2)],
    );
    expect([for (final s in all) s.editable], [true, false, false, false]);
    expect(all.first.item.comment, 'Mais claro.');
  });

  group('o texto com as decisões por cima', () {
    final text = parseChapterText(xml, review: true);
    final kinds = {
      for (final s in all)
        for (final (i, c) in s.item.changes.indexed) s.ids[i]: c.kind,
    };
    String show(Decided d, {required bool marks}) => [
      for (final b in reviewedBlocks(text.blocks, d, kinds, marks: marks))
        [
          for (final r in b.runs)
            r.changes.isEmpty
                ? r.text
                : r.gone
                ? '[-${r.text}]'
                : '[+${r.text}]',
        ].join(),
    ].join('\n');
    Decided on(int i, Verdict v, [String text = '']) => {
      for (final id in all[i].ids) id: (verdict: v, text: text),
    };

    test('Sem decisão, as marcas; sem elas, como fica', () {
      expect(
        show(const {}, marks: true),
        'Lá embaixo, [-uma luz][+um clarão] se mexeu.\n'
        'Não disse [-absolutamente ]nada.\nEra [-tarde], era [-tarde].',
      );
      expect(
        show(const {}, marks: false),
        'Lá embaixo, um clarão se mexeu.\nNão disse nada.\nEra , era .',
      );
    });

    test('Aceitar, rejeitar e editar aparecem feitos', () {
      expect(
        show(on(0, Verdict.accept), marks: true),
        startsWith('Lá embaixo, um clarão se mexeu.\n'),
      );
      expect(
        show(on(0, Verdict.reject), marks: false),
        startsWith('Lá embaixo, uma luz se mexeu.\n'),
      );
      expect(
        show(on(0, Verdict.edit, 'uma centelha'), marks: true),
        startsWith('Lá embaixo, uma centelha se mexeu.\n'),
      );
      expect(
        show(on(1, Verdict.reject), marks: false),
        contains('Não disse absolutamente nada.'),
      );
    });
  });

  test('Decidida uma das iguais, a chave da outra anda; outra sugestão não '
      'conta', () {
    expect(keyAfter(_key(2, 3), [_key(1, 3)]), _key(1, 2));
    expect(keyAfter(_key(1, 3), [_key(3, 3)]), _key(1, 2));
    expect(keyAfter(_key(1, 1), [_key(1, 1, was: 'c')]), _key(1, 1));
  });

  test('Dado um pacote com decisões e um comentário novo, então ele vai e '
      'volta inteiro; um torto se recusa', () {
    final r = (
      id: 'r1',
      doc: 'c1',
      at: all.first.key,
      verdict: Verdict.edit,
      text: 'uma centelha',
    );
    const c = (
      id: 'k1',
      doc: 'c1',
      at: (author: '', date: '2026-12-30T10:00:00', text: 'E aqui?'),
      action: CommentAction.create,
      text: 'E aqui?',
      when: '2026-12-30T10:00:00',
      anchor: (para: 1, text: 'Não disse nada.', quote: 'nada', offset: 10),
    );
    final j = ChangePacket('p1', reviews: [r], comments: [c]).toJson();
    final back = ChangePacket.fromJson(j);
    expect(back.reviews.single, r);
    expect(back.comments.single, c);
    void refuses(String list, String key, Object? bad) {
      final raw = {...(j[list]! as List).single as Map, key: bad};
      expect(
        () => ChangePacket.fromJson({
          ...j,
          list: [raw],
        }),
        throwsFormatException,
        reason: '$list.$key = $bad',
      );
    }

    for (final (key, bad) in <(String, Object?)>[
      ('decisao', 'apagar tudo'),
      ('decisao', 'aceitar'),
      ('texto', 'dois\nparágrafos'),
      ('texto', ' '),
      ('doc', '../x'),
      ('vez', 0),
      ('vez', 2),
      ('sai', null),
    ]) {
      refuses('revisoes', key, bad);
    }
    for (final (key, bad) in <(String, Object?)>[
      ('lugar', null),
      ('lugar', {'para': -1, 'texto': '', 'trecho': '', 'em': 0}),
      ('resposta', ' '),
      ('acao', 'sumir'),
    ]) {
      refuses('comentarios', key, bad);
    }
  });

  group('o lugar de um comentário novo', () {
    final doc = PendingDoc.parse(
      _xml(
        '<text:p>Um.</text:p><text:p>A corda era curta, e a corda era velha.'
        '</text:p><text:p>Teo sabia disso desde a véspera.</text:p>',
      ),
    );
    ({int para, int start, int length})? at(
      int para,
      String text,
      String quote, [
      int offset = 0,
    ]) => placeOf(doc, (para: para, text: text, quote: quote, offset: offset));

    test('O parágrafo igual vale, mesmo se andou; o trecho repetido, o mais '
        'perto', () {
      const text = 'A corda era curta, e a corda era velha.';
      final first = at(1, text, 'corda', 2)!,
          second = at(7, text, 'corda', 22)!;
      expect((first.start, first.length), (2, 5));
      expect((second.start, second.length), (23, 5));
      expect(first.para, second.para);
    });

    test('Mudado, vale o que ainda tem o trecho, ou o mais parecido; sem '
        'nenhum, não há lugar', () {
      expect(
        at(2, 'Teo sabia, desde a véspera.', 'desde a véspera')!.length,
        15,
      );
      final near = at(2, 'Teo sabia disso desde a manhã.', 'a manhã')!;
      expect(near.length, 0, reason: 'o parágrafo inteiro');
      expect(at(0, 'Outra coisa completamente nova.', 'coisa'), isNull);
    });
  });

  test('Editar só vale se o texto novo está no lugar do de antes, num '
      'parágrafo só', () {
    ParaDoc d(List<String> t) => ParaDoc(
      [
        for (final x in t) Para('Text body', [ParaRun(x)]),
      ],
      [for (final _ in t) ''],
      tracked: false,
    );
    final want = d(['Um clarão ali.', 'Fim.']);
    expect(
      editedTo(want, d(['Uma luz ali.', 'Fim.']), 'Um clarão', 'Uma luz'),
      isTrue,
    );
    expect(
      editedTo(want, d(['Uma luz.', 'Fim.']), 'Um clarão', 'Uma luz'),
      isFalse,
    );
    expect(
      editedTo(want, d(['Uma luz ali.', 'Fim']), 'Um clarão', 'Uma luz'),
      isFalse,
    );
    expect(editedTo(want, want, 'Um clarão', 'Uma luz'), isFalse);
  });
}
