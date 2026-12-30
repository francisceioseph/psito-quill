// Os comentários lidos do arquivo, e o que o telefone muda neles (D-142).
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_sync/packet.dart';

String note(
  String text, {
  String who = 'Bia',
  String at = '2026-12-20T10:00:00.123',
  String attrs = '',
}) =>
    '<office:annotation $attrs><dc:creator>$who</dc:creator>'
    '<dc:date>$at</dc:date>$text</office:annotation>';
String xml(String body) =>
    '<office:document-content><office:body><office:text>$body'
    '</office:text></office:body></office:document-content>';

final doc = xml(
  '<text:p>Um.</text:p>'
  '<text:p>Ana olhou ${note('<text:p>Qual &amp; onde?</text:p><text:p>Diga.</text:p>', attrs: 'office:name="a" loext:resolved="false"')}'
  'o <text:span text:style-name="T">poço</text:span>'
  '<office:annotation-end office:name="a"/>'
  '${note('<text:p>O de casa.</text:p>', who: 'Eu', attrs: 'loext:parent-name="a"')} seco.</text:p>'
  '<table:table><table:table-row><table:table-cell><text:p>'
  '${note('<text:p text:style-name="C">Ponto</text:p>', attrs: 'loext:resolved="true"')}x'
  '</text:p></table:table-cell></table:table-row></table:table>'
  '<text:p>${note('<text:p/>', attrs: 'loext:parent-name="sumiu"')}Fim.</text:p>',
);

CommentChange change(
  BookThread t,
  CommentAction action, {
  String text = '',
  String when = '2026-12-26T09:00:00',
}) => (
  id: 'k1',
  doc: 'c1',
  at: t.root.key,
  action: action,
  text: text,
  when: when,
  anchor: null,
);

void main() {
  test('Dado um capítulo com comentários, então vêm as conversas na ordem, com '
      'o parágrafo, o trecho e as respostas', () {
    final t = parseThreads(doc);
    expect(t.map((x) => x.para), [1, 2, 3]);
    expect(t[0].root.key, (
      author: 'Bia',
      date: '2026-12-20T10:00:00',
      text: 'Qual & onde?\nDiga.',
    ));
    expect(t[0].root.quote, 'o poço');
    expect(t[0].replies.single.key.text, 'O de casa.');
    expect(t.map((x) => x.resolved), [false, true, false]);
    expect(t[1].root.quote, isEmpty);
    expect(parseThreads(xml('<text:p>Nada.</text:p>')), isEmpty);
  });

  test('Dadas respostas em círculo, então a leitura acaba', () {
    final t = parseThreads(
      xml(
        '<text:p>${note('<text:p>1</text:p>', attrs: 'office:name="a" loext:parent-name="b"')}'
        '${note('<text:p>2</text:p>', attrs: 'office:name="b" loext:parent-name="a"')}</text:p>',
      ),
    );
    expect(t.length, lessThanOrEqualTo(2));
  });

  test('Dado o que se fez no telefone, então as conversas o mostram, e o mesmo '
      'de novo não se repete', () {
    final t = parseThreads(doc);
    final all = [
      change(t[0], CommentAction.reply, text: 'Sim.'),
      change(t[0], CommentAction.resolve),
      change(t[1], CommentAction.reopen),
    ];
    final now = withChanges(t, all, 'Eu');
    expect(now[0].replies.last.key, (
      author: 'Eu',
      date: '2026-12-26T09:00:00',
      text: 'Sim.',
    ));
    expect(now.map((x) => x.resolved), [true, false, false]);
    expect(withChanges(now, all, 'Eu')[0].replies, hasLength(2));
  });

  test('Dado um pacote com comentários, então ele vai e volta inteiro; um '
      'torto se recusa', () {
    final c = change(
      parseThreads(doc).first,
      CommentAction.reply,
      text: 'Sim.',
    );
    final j = ChangePacket('p1', comments: [c]).toJson();
    expect(ChangePacket.fromJson(j).comments.single, c);
    for (final (key, bad) in [
      ('acao', 'sumir'),
      ('em', 'ontem'),
      ('doc', '../x'),
      ('resposta', '  '),
      ('texto', 3),
    ]) {
      final raw = {...(j['comentarios']! as List).single as Map, key: bad};
      expect(
        () => ChangePacket.fromJson({
          ...j,
          'comentarios': [raw],
        }),
        throwsFormatException,
        reason: key,
      );
    }
  });
}
