// A junção do telefone com o computador (D-132, D-133): a tabela 4.4 do
// BOLSO-PLANO.md e edições sorteadas.
import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/paragraphs.dart';

PlanBeat beat(String id, [String? text, bool done = false]) =>
    (id: id, text: text ?? id, done: done);
NodePlan plan(List<PlanBeat> beats, {String synopsis = ''}) =>
    NodePlan(beats: beats, synopsis: synopsis);

Para p(String text) => Para('Text body', [ParaRun(text)]);
List<Para> ps(String s) => [for (final t in s.split(' ')) p(t)];
Para lock(String text) => Para.locked('text:p,text:note|$text', text);

/// A versão do telefone: "0 1 x 3" são os da base 0, 1 e 3 e um novo "x";
/// "2=y" é o da base 2 com o texto "y".
TextEdit edit(List<Para> base, String s) => TextEdit(base, [
  for (final t in s.split(' ').where((t) => t.isNotEmpty))
    if (int.tryParse(t) case final i?)
      (origin: i, para: base[i])
    else if (t.contains('='))
      (origin: int.parse(t.split('=')[0]), para: p(t.split('=')[1]))
    else
      (origin: null, para: p(t)),
]);

String merged(TextEdit e, List<Para> computer) =>
    mergeText(e, computer).expected(computer).map((x) => x.para.text).join(' ');

void main() {
  group('o plano', () {
    final base = plan([beat('a'), beat('b'), beat('c')], synopsis: 's');

    test('Dado que só o telefone mudou, então vale o telefone', () {
      final phone = plan([
        beat('c'),
        beat('a', 'A', true),
        beat('n'),
      ], synopsis: 't').copyWith(status: ChapterStatus.done);
      final r = mergePlan(base, phone, base);
      expect(r.plan.sameAs(phone), isTrue);
      expect(r.lost, isEmpty);
    });

    test('Dado que só o computador mudou, então vale o computador', () {
      final mine = plan([beat('b'), beat('x')], synopsis: 'm');
      final r = mergePlan(base, base, mine);
      expect(r.plan.sameAs(mine), isTrue);
      expect(r.lost, isEmpty);
    });

    test('Dadas mudanças em batidas diferentes, então valem as duas', () {
      final r = mergePlan(
        base,
        plan([beat('a', 'A'), beat('b'), beat('tel'), beat('c')]),
        plan([beat('a'), beat('b', 'b', true), beat('c'), beat('pc')]),
      );
      expect(r.plan.beats, [
        beat('a', 'A'),
        beat('b', 'b', true),
        beat('tel'),
        beat('c'),
        beat('pc'),
      ]);
    });

    test('Dada a mesma batida e a mesma sinopse mexidas nos dois, então fica a '
        'do computador, e a do telefone volta no aviso', () {
      final r = mergePlan(
        base,
        plan([beat('a', 'tel'), beat('b'), beat('c')], synopsis: 'tel'),
        plan([beat('a', 'pc'), beat('b'), beat('c')], synopsis: 'pc'),
      );
      expect(r.plan.synopsis, 'pc');
      expect(r.plan.beats.first.text, 'pc');
      expect(r.lost, [
        (ConflictKind.synopsis, 'tel'),
        (ConflictKind.beat, 'tel'),
      ]);
    });

    test('Dada uma batida apagada num lado e reescrita no outro, então o texto '
        'não some', () {
      final phoneDeleted = mergePlan(
        base,
        plan([beat('b'), beat('c')], synopsis: 's'),
        plan([beat('a', 'novo'), beat('b'), beat('c')], synopsis: 's'),
      );
      expect(phoneDeleted.plan.beats.first.text, 'novo');
      final computerDeleted = mergePlan(
        base,
        plan([beat('a', 'novo'), beat('b'), beat('c')], synopsis: 's'),
        plan([beat('b'), beat('c')], synopsis: 's'),
      );
      expect(computerDeleted.plan.beats, [beat('b'), beat('c')]);
      expect(computerDeleted.lost, [(ConflictKind.beat, 'novo')]);
    });

    test('Dado o mesmo pacote duas vezes, então a segunda não muda nada', () {
      final r = Random(7);
      for (var i = 0; i < 2000; i++) {
        NodePlan shake(NodePlan x) {
          final l = [...x.beats];
          for (var k = r.nextInt(4); k > 0; k--) {
            final at = l.isEmpty ? 0 : r.nextInt(l.length);
            switch (r.nextInt(4)) {
              case 0:
                l.insert(at, beat('n${r.nextInt(1 << 30)}'));
              case 1 when l.isNotEmpty:
                l.removeAt(at);
              case 2 when l.isNotEmpty:
                l[at] = beat(l[at].id, 't${r.nextInt(99)}', r.nextBool());
              case 3 when l.isNotEmpty:
                l.insert(r.nextInt(l.length), l.removeAt(at));
            }
          }
          return plan(
            l,
            synopsis: r.nextBool() ? x.synopsis : 'z${r.nextInt(9)}',
          );
        }

        final phone = shake(base), mine = shake(base);
        final once = mergePlan(base, phone, mine);
        final ids = [for (final b in once.plan.beats) b.id];
        expect(ids.toSet().length, ids.length);
        // Todo texto novo do telefone está no livro ou no aviso.
        for (final b in phone.beats) {
          if (base.beats.contains(b)) continue;
          final was = base.beats.where((x) => x.id == b.id).firstOrNull;
          if (was?.text == b.text) continue;
          expect(
            once.plan.beats.any((x) => x.text == b.text) ||
                once.lost.any((x) => x.$2 == b.text),
            isTrue,
          );
        }
        if (once.lost.isEmpty) {
          final twice = mergePlan(base, phone, once.plan);
          expect(twice.lost, isEmpty);
          expect(
            twice.plan.beats.toSet(),
            once.plan.beats.toSet(),
            reason: 'rodada $i',
          );
        }
      }
    });

    test('Dado um plano que veio da rede, então o inválido é recusado', () {
      expect(
        NodePlan.fromJson(jsonDecode(jsonEncode(base.toJson()))).sameAs(base),
        isTrue,
      );
      for (final bad in [
        null,
        <String, Object?>{},
        {'sinopse': 's', 'status': 'x', 'batidas': <Object?>[]},
        {
          'sinopse': 's',
          'status': 'draft',
          'batidas': [
            {'id': 'a', 'texto': 't', 'feita': true},
            {'id': 'a', 'texto': 't', 'feita': true},
          ],
        },
      ]) {
        expect(() => NodePlan.fromJson(bad), throwsFormatException);
      }
    });
  });

  group('o texto', () {
    final base = ps('a b c d e');

    test('Dadas mudanças em parágrafos diferentes, então valem as duas', () {
      expect(merged(edit(base, '0 1=B 2 3 4'), ps('a b c D e')), 'a B c D e');
      // Vizinhos também.
      expect(merged(edit(base, '0 1=B 2 3 4'), ps('a b C d e')), 'a B C d e');
      expect(
        merged(edit(base, '0 1 n1 n2 2 4'), ps('z a b c d e')),
        'z a b n1 n2 c e',
      );
    });

    test('Dado um parágrafo novo em cada lado no mesmo ponto, então entram os '
        'dois', () {
      expect(
        merged(edit(base, '0 tel 1 2 3 4'), ps('a pc b c d e')),
        'a pc tel b c d e',
      );
    });

    test('Dado o mesmo parágrafo mexido nos dois, então fica o do computador, '
        'com o conflito', () {
      final r = mergeText(edit(base, '0 1=T 2 3 4'), ps('a P c d e'));
      expect(r.ops, isEmpty);
      expect(r.conflict, isTrue);
    });

    test('Dado um parágrafo dividido no telefone e mexido no computador, então '
        'nada entra pela metade', () {
      final r = mergeText(edit(base, '0 1=b1 b2 2 3 4'), ps('a P c d e'));
      expect(r.ops, isEmpty);
      expect(r.conflict, isTrue);
    });

    test('Dados dois juntados no telefone, então o segundo só sai se o '
        'primeiro mudou', () {
      expect(merged(edit(base, '0 1=bc 3 4'), base), 'a bc d e');
      final r = mergeText(edit(base, '0 1=bc 3 4'), ps('a b C d e'));
      expect(r.ops, isEmpty);
      expect(r.conflict, isTrue);
    });

    test('Dado um travado no meio, então ele serve de âncora e não muda', () {
      final b = [p('a'), lock('nota'), p('a')];
      final e = edit(b, '0 1 2=z');
      expect(merged(e, [p('novo'), ...b]), 'novo a nota z');
      // Só dividir o capítulo tira um travado, e o pacote diz isso (D-147).
      final cut = jsonDecode(
        jsonEncode(edit(b, '0 2').toJson()),
      ) as Map<String, Object?>;
      expect(TextEdit.fromJson(cut).now, hasLength(2));
      expect(
        () => TextEdit.fromJson(cut..remove('corte')),
        throwsFormatException,
      );
    });

    test('Dadas falas iguais, então muda a certa', () {
      final b = ps('Sim a Sim b Sim');
      expect(merged(edit(b, '0 1 2=Não 3 4'), b), 'Sim a Não b Sim');
    });

    test('Dado o documento vazio ou apagado, então a junção não quebra', () {
      expect(merged(edit([p('')], '0=oi x'), [p('')]), 'oi x');
      expect(merged(edit(base, 'x'), base), 'x');
      expect(mergeText(edit(base, '0=A 1 2 3 4'), []).conflict, isTrue);
    });

    test('Dadas edições sorteadas, então nenhum texto some, e repetir não muda '
        'nada', () {
      final r = Random(11);
      var serial = 0;
      for (var round = 0; round < 6000; round++) {
        final b = [
          for (var i = r.nextInt(12); i >= 0; i--)
            r.nextInt(8) == 0 ? lock('n${r.nextInt(3)}') : p('${r.nextInt(6)}'),
        ];
        final now = <EditedPara>[
          for (var i = 0; i < b.length; i++) (origin: i, para: b[i]),
        ];
        for (var k = r.nextInt(5); k > 0; k--) {
          final at = r.nextInt(now.length + 1);
          final here = at < now.length ? now[at] : null;
          if (r.nextInt(3) == 0 || here == null || here.para.locked) {
            now.insert(at, (origin: null, para: p('T${serial++}')));
          } else if (r.nextBool()) {
            now[at] = (origin: here.origin, para: p('T${serial++}'));
          } else {
            now.removeAt(at);
          }
        }
        final e = TextEdit.fromJson(
          jsonDecode(jsonEncode(TextEdit(b, now).toJson())),
        );
        expect(e.paras, TextEdit(b, now).paras);

        // Só o telefone mexeu: sai exatamente o dele.
        final alone = mergeText(e, b);
        expect(alone.conflict, isFalse);
        expect(alone.expected(b).map((x) => x.para), e.paras);
        expect(
          mergeText(
            TextEdit(b, [
              for (var i = 0; i < b.length; i++) (origin: i, para: b[i]),
            ]),
            b,
          ).ops,
          isEmpty,
        );

        final mine = [...b];
        for (var k = r.nextInt(5); k > 0; k--) {
          final at = r.nextInt(mine.length + 1);
          if (r.nextInt(3) == 0 || at == mine.length) {
            mine.insert(at, p('P${serial++}'));
          } else if (r.nextBool()) {
            mine[at] = p('P${serial++}');
          } else {
            mine.removeAt(at);
          }
        }
        final m = mergeText(e, mine);
        final out = [for (final x in m.expected(mine)) x.para];
        final reason =
            'base ${b.map((x) => x.text)} tel '
            '${now.map((x) => x.para.text)} pc ${mine.map((x) => x.text)} '
            'saiu ${out.map((x) => x.text)}';
        // O que o computador escreveu fica sempre.
        for (final x in mine.where((x) => x.text.startsWith('P'))) {
          expect(out, contains(x), reason: reason);
        }
        if (!m.conflict) {
          for (final x in now.where((x) => x.para.text.startsWith('T'))) {
            expect(out, contains(x.para), reason: reason);
          }
          // Repetir sem o registro do pacote é uma segunda defesa. Com
          // falas iguais apagadas ao lado, a posição é ambígua, e quem
          // segura a repetição é o registro.
          if (b.toSet().length != b.length) continue;
          final again = mergeText(e, out);
          for (final o in again.ops) {
            expect(
              o.para?.text.startsWith('T') ?? false,
              isFalse,
              reason: '$reason de novo',
            );
          }
        }
      }
    });
  });

  group('ler os parágrafos', () {
    String doc(String body, {String before = ''}) =>
        '<office:document-content><office:automatic-styles>'
        '<style:style style:name="P1" style:family="paragraph" '
        'style:parent-style-name="Text_20_body">'
        '<style:text-properties fo:font-style="italic" officeooo:rsid="1"/>'
        '</style:style>'
        '<style:style style:name="T1" style:family="text">'
        '<style:text-properties fo:font-weight="bold" '
        'style:font-weight-asian="bold"/></style:style>'
        '<style:style style:name="T2" style:family="text">'
        '<style:text-properties officeooo:rsid="9"/></style:style>'
        '<style:style style:name="T3" style:family="text">'
        '<style:text-properties fo:color="#ff0000"/></style:style>'
        '</office:automatic-styles><office:body><office:text>$before'
        '<text:sequence-decls><text:sequence-decl text:name="x"/>'
        '</text:sequence-decls>$body</office:text></office:body>'
        '</office:document-content>';
    const t = 'text:p text:style-name="Text_20_body"';

    test('Dado o texto comum, então vem o estilo, o negrito e o itálico', () {
      final d = parseParagraphs(
        doc(
          '<text:h text:style-name="Heading_20_1">Um</text:h>'
          '<$t>A <text:span text:style-name="T1">b</text:span>'
          '<text:span text:style-name="T2"> &amp;c</text:span>'
          '<text:s text:c="2"/><text:line-break/>d</text:p>'
          '<text:p text:style-name="P1">tudo</text:p><$t/>',
        ),
      );
      expect(d.tracked, isFalse);
      expect(d.paras, [
        Para('Heading 1', [const ParaRun('Um')]),
        Para('Text body', [
          const ParaRun('A '),
          const ParaRun('b', bold: true),
          const ParaRun(' &c  \nd'),
        ]),
        Para('Text body', [const ParaRun('tudo', italic: true)]),
        Para('Text body', []),
      ]);
    });

    test('Dado algo que o telefone não edita, então o parágrafo trava, e os '
        'de dentro não contam', () {
      final d = parseParagraphs(
        doc(
          '<$t>com nota<text:note><text:note-body><text:p>pé</text:p>'
          '</text:note-body></text:note> aqui</text:p>'
          '<$t><text:span text:style-name="T3">cor</text:span></text:p>'
          '<text:list><text:list-item><text:p>um</text:p></text:list-item>'
          '<text:list-item><text:p>dois</text:p></text:list-item></text:list>'
          '<table:table><table:table-cell><text:p>célula</text:p>'
          '</table:table-cell></table:table><$t>fim</text:p>',
        ),
      );
      expect(
        [for (final x in d.paras) x.locked],
        [
          true, true, true, true, true, false, //
        ],
      );
      expect(d.paras.first.text, 'com nota aqui');
      expect(d.paras[4].text, 'célula');
      expect(d.paras.last.text, 'fim');
    });

    test('Dada a Revisão com alterações, então o documento é só para ler', () {
      const changes =
          '<text:tracked-changes><text:changed-region>'
          '<text:deletion><text:p>foi</text:p></text:deletion>'
          '</text:changed-region></text:tracked-changes>';
      final d = parseParagraphs(doc('<$t>a</text:p>', before: changes));
      expect(d.tracked, isTrue);
      expect(d.paras.single.text, 'a');
      expect(
        parseParagraphs(
          doc('', before: '<text:tracked-changes text:track-changes="false"/>'),
        ).tracked,
        isFalse,
      );
    });

    test('Dado o mesmo texto regravado com outros nomes, então a assinatura é '
        'a mesma', () {
      final a = doc(
        '<$t>x<text:span text:style-name="T2">y</text:span></text:p>'
        '<text:p text:style-name="P1">z</text:p>',
      );
      final b = a
          .replaceAll('"P1"', '"P7"')
          .replaceAll('rsid="9"', 'rsid="55"')
          .replaceAll('"T2"', '"T8"');
      expect(parseParagraphs(b).signatures, parseParagraphs(a).signatures);
      // O alinhamento, esse, é uma mudança de verdade.
      final other = a.replaceFirst(
        '<style:text-properties fo:font-style="italic"',
        '<style:paragraph-properties fo:text-align="center"/>'
            '<style:text-properties fo:font-style="italic"',
      );
      expect(other, isNot(a));
      expect(
        parseParagraphs(other).signatures[1],
        isNot(parseParagraphs(a).signatures[1]),
      );
    });
  });
}
