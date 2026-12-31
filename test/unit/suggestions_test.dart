// As contas das sugestões da IA (D-157): o que muda, em que lugar, e o que se
// recusa. O que o motor faz com elas está no `integration_test/ai_test.dart`.
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ai/ai_pending.dart';
import 'package:psito_quill/src/ai/ai_reading.dart';
import 'package:psito_quill/src/document/suggestions.dart';
import 'package:psito_quill/src/kit/lok/quill_macros.dart' show basicHex;
import 'package:psito_quill_book/paragraphs.dart';

String _xml(String body, {String changes = ''}) =>
    '<office:automatic-styles>'
    '<style:style style:name="I" style:family="text"><style:text-properties fo:font-style="italic"/></style:style>'
    '<style:style style:name="U" style:family="text"><style:text-properties style:text-underline-style="solid"/></style:style>'
    '<style:style style:name="PB" style:family="paragraph" style:parent-style-name="Standard"><style:paragraph-properties fo:break-before="page"/></style:style>'
    '</office:automatic-styles><office:body><office:text>'
    '<text:tracked-changes text:track-changes="false">$changes</text:tracked-changes>'
    '$body</office:text></office:body>';

PendingDoc _doc(List<String> paras) => PendingDoc.parse(
  _xml([for (final p in paras) '<text:p>$p</text:p>'].join()),
);

List<ParaRun> _r(String s) => aiRuns(s);

void main() {
  test('o que a IA lê volta igual, com as marcas e os asteriscos', () {
    for (final runs in [
      [const ParaRun('Um *, dois ** e a \\ barra\nnova linha')],
      [
        const ParaRun('Ela viu o '),
        const ParaRun('poço', italic: true),
        const ParaRun(', o '),
        const ParaRun('sal', bold: true),
        const ParaRun(' e '),
        const ParaRun('os dois', bold: true, italic: true),
        const ParaRun('.'),
      ],
    ]) {
      expect(aiRuns(aiMarkup(runs)), runs);
    }
    // Uma marca que não fecha é um asterisco.
    expect(_r('2 * 3'), [const ParaRun('2 * 3')]);
  });

  test('Dada uma palavra trocada, então só ela muda', () {
    final h = wordHunks(_r('O sol caiu tarde.'), _r('O sol desceu tarde.'));
    expect(h, hasLength(1));
    expect((h.single.start, h.single.length), (6, 4));
    expect(h.single.runs, [const ParaRun('desceu')]);
    expect(wordHunks(_r('Igual.'), _r('Igual.')), isEmpty);
  });

  test('Dadas duas trocas longe, então são duas; coladas, uma só', () {
    final far = wordHunks(
      _r('O sol caiu sobre a poeira da estrada velha.'),
      _r('A lua caiu sobre a poeira da estrada nova.'),
    );
    expect([for (final h in far) aiMarkup(h.runs)], ['A lua', 'nova']);
  });

  test('os lugares contam caracteres, não unidades do Dart', () {
    final h = wordHunks(_r('😀😀 sol alto'), _r('😀😀 sol baixo'));
    expect((h.single.start, h.single.length), (7, 4));
  });

  test('uma palavra nova no começo leva a seguinte junto, que dá a cara', () {
    final old = _r('*Ela* viu.');
    final h = wordHunks(old, _r('Hoje *Ela* viu.'));
    expect((h.first.start, h.first.length > 0), (0, true));
    expect(withHunks(old, h), _r('Hoje *Ela* viu.'));
  });

  test('o sublinhado, que a IA não vê, fica no que ela não mudou', () {
    final d = _doc([
      '<text:span text:style-name="U">Capa dura</text:span> e o sol caiu',
    ]);
    final plan = planSuggestions(d, const [SuggestEdit(1, 'sol', 'mar')]);
    expect(plan.merge.ops.single.para!.runs, [
      const ParaRun('Capa dura', underline: true),
      const ParaRun(' e o mar caiu'),
    ]);
  });

  test('os pedidos viram linhas de trás para a frente', () {
    final d = _doc(['Um.', 'Dois três.', 'Quatro.', 'Cinco.']);
    final plan = planSuggestions(d, const [
      SuggestEdit(2, 'três', 'seis'),
      SuggestDelete(3, 'Quatro.'),
      SuggestInsert(4, 'Novo.\nOutro.', null),
    ]);
    final style = basicHex('Standard');
    expect(plan.ops.split('|'), [
      'I;3;$style;00:${basicHex('Novo.')}',
      'I;3;$style;00:${basicHex('Outro.')}',
      'D;2;2;c',
      'E;1;5;4;00:${basicHex('seis')}',
    ]);
    expect(plan.count, 4);
    expect(
      [for (final e in plan.merge.expected(d.doc.paras)) e.para.text],
      ['Um.', 'Dois seis.', 'Cinco.', 'Novo.', 'Outro.'],
    );
  });

  test('um novo no meio dos apagados entra fora deles', () {
    final d = _doc(['Um.', 'Dois.', 'Três.', 'Quatro.']);
    final plan = planSuggestions(d, const [
      SuggestDelete(2, 'Dois.'),
      SuggestDelete(3, 'Três.'),
      SuggestInsert(2, 'Novo.', null),
    ]);
    expect(plan.ops, startsWith('D;1;2;c|I;2;'));
    expect(
      [for (final e in plan.merge.expected(d.doc.paras)) e.para.text],
      ['Um.', 'Novo.', 'Quatro.'],
    );
  });

  test('o que não vale é recusado, com o parágrafo e o motivo', () {
    final d = PendingDoc.parse(
      _xml(
        '<text:p>Um sol e outro sol.</text:p>'
        '<text:p>Com nota<text:note><text:note-body><text:p>n</text:p></text:note-body></text:note></text:p>'
        '<text:p/>'
        '<text:p text:style-name="PB">Só.</text:p>'
        '<text:p>Fim.</text:p>',
      ),
    );
    RefusedWhy why(List<Suggestion> s) {
      try {
        planSuggestions(d, s);
      } on SuggestionRefused catch (e) {
        expect(e.at, s.last.at);
        return e.why;
      }
      fail('passou');
    }

    expect(why(const [SuggestEdit(9, 'x', 'y')]), RefusedWhy.missing);
    expect(why(const [SuggestEdit(0, 'x', 'y')]), RefusedWhy.missing);
    expect(why(const [SuggestInsert(-3, 'x', null)]), RefusedWhy.missing);
    expect(why(const [SuggestEdit(2, 'Com', 'Sem')]), RefusedWhy.locked);
    expect(why(const [SuggestInsert(2, 'x', null)]), RefusedWhy.locked);
    expect(why(const [SuggestEdit(1, 'lua', 'mar')]), RefusedWhy.notFound);
    expect(why(const [SuggestDelete(1, '')]), RefusedWhy.notFound);
    expect(why(const [SuggestEdit(1, 'sol', 'mar')]), RefusedWhy.ambiguous);
    expect(
      why(const [SuggestEdit(1, 'Um', 'Um\nDois')]),
      RefusedWhy.severalParagraphs,
    );
    expect(why(const [SuggestInsert(1, 'x', 'Outro')]), RefusedWhy.style);
    expect(why(const [SuggestEdit(3, '', 'x')]), RefusedWhy.empty);
    expect(why(const [SuggestRestyle(4, 'Só', 'Outro')]), RefusedWhy.style);
    expect(why(const [SuggestRestyle(4, 'Fim', 'Cena')]), RefusedWhy.style);
    expect(
      why(const [SuggestEdit(1, 'Um', 'O'), SuggestDelete(1, 'Um')]),
      RefusedWhy.twice,
    );
  });

  test('Dado o que espera resposta, então só ele espera, e não o vizinho; e o '
      'índice do motor conta o parágrafo apagado', () {
    String region(String id, String what) =>
        '<text:changed-region xml:id="$id" text:id="$id">$what</text:changed-region>';
    final d = PendingDoc.parse(
      _xml(
        '<text:p>Um.<text:change text:change-id="a"/></text:p>'
        '<text:p>Dois.<text:change-start text:change-id="b"/></text:p>'
        '<text:p>Novo do meio.</text:p>'
        '<text:p>Fim do novo.<text:change-end text:change-id="b"/></text:p>'
        '<text:p>Livre.</text:p>',
        changes:
            region(
              'a',
              '<text:deletion><text:p/><text:p>Apagado.</text:p></text:deletion>',
            ) +
            region('b', '<text:insertion></text:insertion>'),
      ),
    );
    expect(d.pending, [false, false, true, true, false]);
    expect(
      [for (var i = 0; i < 5; i++) d.touched(i)],
      [true, true, false, false, false],
    );
    expect([for (var i = 0; i < 5; i++) d.engineAt(i)], [1, 2, 3, 4, 5]);
    expect(
      planSuggestions(d, const [SuggestEdit(5, 'Livre', 'Solto')]).ops,
      startsWith('E;5;0;5;'),
    );
    expect(
      () => planSuggestions(d, const [SuggestEdit(3, 'meio', 'fim')]),
      throwsA(
        isA<SuggestionRefused>().having(
          (e) => e.why,
          'why',
          RefusedWhy.pending,
        ),
      ),
    );
    // Um novo cabe depois de um que espera.
    expect(
      planSuggestions(d, const [SuggestInsert(1, 'Mais.', null)]).ops,
      startsWith('I;1;'),
    );
  });

  test('rejeitar tem de devolver o texto e o estilo; a marca de uma vírgula '
      'passa', () {
    ParaDoc p(String body) => parseParagraphs(_xml(body));
    final was = p(
      '<text:p>O <text:span text:style-name="I">poço</text:span>, seco.</text:p>',
    );
    expect(rejectsTo(was, was), isTrue);
    expect(
      rejectsTo(
        was,
        p(
          '<text:p>O <text:span text:style-name="I">poço,</text:span> seco.</text:p>',
        ),
      ),
      isTrue,
    );
    for (final other in [
      '<text:p>O <text:span text:style-name="I">poço, s</text:span>eco.</text:p>',
      '<text:p>O <text:span text:style-name="I">poço</text:span>, secco.</text:p>',
      '<text:p text:style-name="PB">O <text:span text:style-name="I">poço</text:span>, seco.</text:p>',
      '<text:p>O <text:span text:style-name="I">poço</text:span>, seco.</text:p><text:p/>',
    ]) {
      expect(rejectsTo(was, p(other)), isFalse, reason: other);
    }
  });

  group('D-158', () {
    // Como a cópia do motor traz a tela: o apagado fica no meio do texto.
    String region(String id, String kind) =>
        '<text:changed-region xml:id="$id" text:id="$id"><text:$kind><office:change-info/></text:$kind></text:changed-region>';
    String start(String id) => '<text:change-start text:change-id="$id"/>';
    String end(String id) => '<text:change-end text:change-id="$id"/>';

    test('o apagado não vai misturado com o novo', () {
      final d = PendingDoc.parse(
        _xml(
          '<text:p>Sem entender, vi ${start('a')}<text:span text:style-name="I">papai dar${end('a')}</text:span>${start('b')}Papai deu${end('b')} um passo.</text:p>'
          '<text:p>Outro.${start('c')}</text:p><text:p>Sai.${end('c')}</text:p>'
          '<text:p>Fim.</text:p>',
          changes:
              '${region('a', 'deletion')}${region('b', 'insertion')}${region('c', 'deletion')}',
        ),
      );
      expect(
        [for (final p in d.doc.paras) p.text],
        ['Sem entender, vi Papai deu um passo.', 'Outro.', 'Fim.'],
      );
      expect(d.pending, [true, false, false]);
    });

    test('um título com os alvos do sumário não vem travado, e o do comentário '
        'conta no lugar', () {
      final d = _doc([
        '<text:bookmark-start text:name="_Toc1"/>O sal<text:bookmark-end text:name="_Toc1"/>',
        'O <office:annotation office:name="x"><dc:creator>Eu</dc:creator><text:p>nota</text:p></office:annotation>sol<office:annotation-end office:name="x"/> caiu tarde.',
      ]);
      expect([for (final p in d.doc.paras) p.locked], [false, false]);
      expect(d.doc.paras[1].text, 'O sol caiu tarde.');
      expect((d.hasMark(0), d.hasOpenComment(1)), (true, true));
      // O telefone regrava o parágrafo inteiro: para ele, travado.
      expect(
        parseParagraphs(
          _xml('<text:p><text:bookmark text:name="a"/>O</text:p>'),
        ).paras.single.locked,
        isTrue,
      );
      final ops = planSuggestions(d, const [
        SuggestEdit(2, 'tarde', 'cedo', why: 'hora'),
      ]).ops;
      expect(ops, 'M;${basicHex('hora')}|E;1;12;5;00:${basicHex('cedo')}');
      Matcher refused(RefusedWhy why) =>
          throwsA(isA<SuggestionRefused>().having((e) => e.why, 'why', why));
      // O comentário fica: o texto sai em volta dele (D-159).
      expect(
        planSuggestions(d, const [SuggestEdit(2, 'sol caiu', 'mar')]).ops,
        contains('E;1;2;3:5;'),
      );
      expect(
        () => planSuggestions(d, const [SuggestDelete(2, 'O sol')]),
        refused(RefusedWhy.comment),
      );
    });

    test('mover leva inteiro, conta como uma mudança só, e não vai para onde '
        'já está', () {
      final d = _doc(['Um.', 'Dois *x*.', 'Três.', 'Quatro.']);
      final plan = planSuggestions(d, const [SuggestMove(1, 2, 3, 'Um')]);
      expect(plan.count, 2);
      expect(
        [for (final w in plan.merge.expected(d.doc.paras)) w.para.text],
        ['Três.', 'Um.', 'Dois *x*.', 'Quatro.'],
      );
      for (final to in [0, 1, 2]) {
        expect(
          () => planSuggestions(d, [SuggestMove(1, 2, to, 'Um')]),
          throwsA(
            isA<SuggestionRefused>().having(
              (e) => e.why,
              'why',
              RefusedWhy.place,
            ),
          ),
        );
      }
    });

    test('diz o que a pessoa decidiu', () {
      final d = _doc(['O sol.', 'Sai.', 'Fica.']);
      final asked = planSuggestions(d, const [
        SuggestEdit(1, 'sol', 'mar'),
        SuggestDelete(2, 'Sai.'),
        SuggestInsert(3, 'Novo.', null),
      ]).asked;
      List<(AskedKind, Decision)> now(String xml) {
        final got = decisionsOn(xml, asked);
        return [for (final (i, a) in asked.indexed) (a.kind, got[i])]
          ..sort((a, b) => a.$1.index - b.$1.index);
      }

      List<(AskedKind, Decision)> all(Decision d) => [
        (AskedKind.edit, d),
        (AskedKind.delete, d),
        (AskedKind.insert, d),
      ];
      String text(List<String> p) =>
          _xml([for (final t in p) '<text:p>$t</text:p>'].join());
      expect(now(text(['O mar.', 'Fica.', 'Novo.'])), all(Decision.accepted));
      expect(now(text(['O sol.', 'Sai.', 'Fica.'])), all(Decision.rejected));
      expect(
        now(
          _xml(
            '<text:p>O ${start('a')}sol${end('a')}${start('b')}mar${end('b')}.${start('c')}</text:p>'
            '<text:p>Sai.${end('c')}</text:p><text:p>Fica.${start('d')}</text:p>'
            '<text:p>Novo.${end('d')}</text:p>',
            changes:
                '${region('a', 'deletion')}${region('b', 'insertion')}${region('c', 'deletion')}${region('d', 'insertion')}',
          ),
        ),
        all(Decision.waiting),
      );
    });

    test('acha os parágrafos da seleção, se ela só cabe num lugar', () {
      final d = _doc(['Um poço seco.', 'Dois.', 'Dois.', 'Fim.']);
      expect(whereIs(d, 'poço seco.\nDois.'), (1, 2));
      expect(whereIs(d, 'Dois.'), isNull);
      expect(whereIs(d, 'nada'), isNull);
    });
  });

  group('D-159', () {
    String region(String id, String what) =>
        '<text:changed-region xml:id="$id" text:id="$id">$what</text:changed-region>';
    // O motivo é um parágrafo no arquivo, e não no texto.
    const info =
        '<office:change-info><dc:creator>IA (Claude)</dc:creator><dc:date>2026-12-30T10:00:00</dc:date><text:p>[artigos] falta</text:p><text:p/></office:change-info>';
    PendingDoc edited() => PendingDoc.parse(
      _xml(
        '<text:p>Vi <text:change text:change-id="a"/><text:change-start text:change-id="b"/>o sol<text:change-end text:change-id="b"/> cair bem tarde.</text:p>'
        '<text:p>Livre.</text:p>',
        changes:
            region(
              'a',
              '<text:deletion>$info<text:p>sol</text:p></text:deletion>',
            ) +
            region('b', '<text:insertion>$info</text:insertion>'),
      ),
    );
    Matcher refused(RefusedWhy why, {int? at, int? which}) => throwsA(
      isA<SuggestionRefused>()
          .having((e) => e.why, 'why', why)
          .having((e) => e.at, 'at', at ?? anything)
          .having((e) => e.which, 'which', which ?? anything),
    );

    test(
      'Dada uma exclusão com motivo, então ele não conta como parágrafo',
      () {
        final d = edited();
        expect(d.pending, [true, false]);
        expect([d.engineAt(0), d.engineAt(1)], [0, 1]);
      },
    );

    test('outra no mesmo parágrafo vale longe da primeira, e conta o texto '
        'apagado', () {
      final d = edited();
      // "Vi " + "sol" apagado + "o sol" + " cair bem ".
      expect(
        planSuggestions(d, const [SuggestEdit(1, 'tarde', 'cedo')]).ops,
        'E;0;21;5;00:${basicHex('cedo')}',
      );
      expect(
        () => planSuggestions(d, const [SuggestEdit(1, 'o sol', 'a lua')]),
        refused(RefusedWhy.pending, at: 1, which: 1),
      );
      expect(
        planSuggestions(d, const [
          SuggestEdit(1, 'sol cair', 'sol sair'),
        ]).count,
        1,
      );
      expect(
        () => planSuggestions(d, const [SuggestDelete(1, 'Vi')]),
        refused(RefusedWhy.pending),
      );
      expect(
        planRemarks(d, const [(at: 1, quote: 'Vi o sol', text: 'x')]),
        '0;0;11;${basicHex('x')}',
      );
    });

    test('só o comentário aberto segura o parágrafo; o resolvido vai junto', () {
      PendingDoc d(String resolved) => _doc([
        'Um.',
        'O <office:annotation office:name="x" loext:resolved="$resolved"><dc:creator>Eu</dc:creator><text:p>n</text:p></office:annotation>sol<office:annotation-end office:name="x"/>'
            '<office:annotation office:name="y" loext:parent-name="x"><dc:creator>Eu</dc:creator><text:p>r</text:p></office:annotation> caiu.',
      ]);
      expect(
        () => planSuggestions(d('false'), const [SuggestDelete(2, 'O sol')]),
        refused(RefusedWhy.comment),
      );
      final plan = planSuggestions(d('true'), const [
        SuggestDelete(2, 'O sol'),
      ]);
      expect(plan.lost, 2);
    });

    test('entre dois de outra cara, saem as duas quebras; o estilo muda sem o '
        'texto', () {
      final d = PendingDoc.parse(
        _xml(
          '<text:p>Um.</text:p><text:p text:style-name="PB">*</text:p><text:p>Dois.</text:p>',
        ),
      );
      expect(
        planSuggestions(d, const [SuggestDelete(2, r'\*')]).ops,
        'D;1;1;d',
      );
      final plan = planSuggestions(
        d,
        const [SuggestRestyle(2, r'\*', 'Cena', why: '→ Cena')],
        styles: {'Cena'},
      );
      expect(plan.count, 1);
      expect(plan.ops, contains('D;1;1;d|I;0;${basicHex('Cena')};'));
      expect(
        [
          for (final e in plan.merge.expected(d.doc.paras))
            (e.para.style, e.para.text),
        ],
        [('Standard', 'Um.'), ('Cena', '*'), ('Standard', 'Dois.')],
      );
    });

    test('o vizinho com algo por aceitar no meio não impede; na ponta, sim', () {
      PendingDoc d(String after) => PendingDoc.parse(
        _xml(
          '<text:p>Vi <text:change-start text:change-id="b"/>o sol<text:change-end text:change-id="b"/>$after</text:p>'
          '<text:p>Dois.</text:p><text:p text:style-name="PB">Três.</text:p>',
          changes: region('b', '<text:insertion>$info</text:insertion>'),
        ),
      );
      const drop = [SuggestDelete(2, 'Dois.')];
      expect(planSuggestions(d(' cair.'), drop).ops, 'D;1;1;c');
      expect(
        () => planSuggestions(d(''), drop),
        refused(RefusedWhy.neighbours),
      );
    });

    test('o motivo diz a formatação que muda, depois do lote', () {
      const names = (
        italic: 'itálico',
        bold: 'negrito',
        noItalic: 'sem itálico',
        noBold: 'sem negrito',
      );
      String why(String para, String was, String now, String why) {
        final plan = planSuggestions(_doc([para]), [
          SuggestEdit(1, was, now, why: why),
        ], names: names);
        final hex = RegExp('M;([0-9a-f]*)').allMatches(plan.ops).last[1]!;
        return String.fromCharCodes([
          for (var i = 0; i < hex.length; i += 4)
            int.parse(hex.substring(i, i + 4), radix: 16),
        ]);
      }

      expect(why('A Ensign.', 'Ensign', '*Ensign*', ''), '→ itálico');
      expect(
        why('A Ensign.', 'Ensign', '**Ensign**', '[capas] é título'),
        '[capas] → negrito · é título',
      );
      expect(
        why(
          'A <text:span text:style-name="I">Ensign</text:span>.',
          '*Ensign*',
          'Ensign',
          'x',
        ),
        '→ sem itálico · x',
      );
      // O texto muda junto: é uma troca.
      expect(why('A Ensign.', 'Ensign', '*Life*', 'x'), 'x');
    });

    test('a decisão de uma mudança só de formatação sai das marcas', () {
      final asked = planSuggestions(_doc(['A Ensign.']), const [
        SuggestEdit(1, 'Ensign', '*Ensign*'),
      ]).asked;
      String para(String s) => _xml('<text:p>$s</text:p>');
      expect(
        decisionsOn(
          para('A <text:span text:style-name="I">Ensign</text:span>.'),
          asked,
        ),
        [Decision.accepted],
      );
      expect(decisionsOn(para('A Ensign.'), asked), [Decision.rejected]);
    });

    test('Dadas várias que não valem, então diz cada uma', () {
      final d = _doc(['Um.', 'Dois.', 'Três.']);
      try {
        refusingAll(const <Suggestion>[
          SuggestEdit(1, 'Um', 'Hum'),
          SuggestEdit(2, 'nada', 'x'),
          SuggestDelete(9, 'x'),
        ], (some) => planSuggestions(d, some));
        fail('passou');
      } on SuggestionRefused catch (e) {
        expect(
          [
            for (final r in [e, ...e.others]) (r.which, r.at, r.why),
          ],
          [(2, 2, RefusedWhy.notFound), (3, 9, RefusedWhy.missing)],
        );
      }
    });

    test('o que espera sai do arquivo, com o lote, o motivo e um id que não '
        'muda', () {
      String doc(String more) => _xml(
        '<text:p>$more</text:p><text:p>Vi <text:change text:change-id="a"/><text:change-start text:change-id="b"/>o sol<text:change-end text:change-id="b"/>.</text:p>',
        changes:
            region(
              'a',
              '<text:deletion>$info<text:p>sol</text:p></text:deletion>',
            ) +
            region('b', '<text:insertion>$info</text:insertion>'),
      );
      final w = waitingOn(doc('Um.')).single;
      expect(
        (w.paragraph, w.item.lot, w.item.comment),
        (2, 'artigos', 'falta'),
      );
      expect((w.item.removed, w.item.added), ('sol', 'o sol'));
      expect(waitingOn(doc('Outro.')).single.id, w.id);
      expect(changesBeside(doc('Um.'), {0, 1}), isEmpty);
    });

    test('mostra só o que mudou, em palavras inteiras', () {
      final long = 'palavra ' * 20;
      final (was, now) = changedPart(
        '${long}a casa azul $long',
        '${long}a casa verde $long',
      );
      expect(was, startsWith('…palavra'));
      expect(was, contains('casa azul'));
      expect(now, contains('casa verde'));
      expect(now.length, lessThan(90));
      expect(changedPart('sol', 'mar'), ('sol', 'mar'));
    });

    test('separa a fala da narração', () {
      List<String> said(String t) => [
        for (final (a, b) in speechIn(t)) t.substring(a, b).trim(),
      ];
      expect(said('— Vamos — disse ela. — Agora.'), ['— Vamos', '— Agora.']);
      expect(said('Ela disse “vamos” e saiu — depressa — dali.'), isEmpty);
      expect(said('O guarda-chuva caiu.'), isEmpty);
    });
  });

  test('Dado um título com dois marcadores no mesmo ponto, quando o motor os '
      'troca de ordem, então a conferência aceita; um fora do lugar, não', () {
    ParaDoc title(String inner) => parseParagraphs(
      '<office:document-content><office:automatic-styles/><office:body>'
      '<office:text><text:h text:outline-level="1">$inner</text:h>'
      '</office:text></office:body></office:document-content>',
    );
    String on(String name) => '<text:bookmark-start text:name="$name"/>';
    String off(String name) => '<text:bookmark-end text:name="$name"/>';
    final was = title(
      '${on('_Toc3')}${on('ref')}Dois${off('_Toc3')}${off('ref')}',
    );
    final swapped = title(
      '${on('ref')}${on('_Toc3')}Dois${off('ref')}${off('_Toc3')}',
    );
    expect(rejectsTo(was, swapped), isTrue);
    final moved = title(
      '${on('_Toc3')}D${on('ref')}ois${off('_Toc3')}${off('ref')}',
    );
    expect(rejectsTo(was, moved), isFalse);
    expect(rejectsTo(was, title('${on('ref')}Dois${off('ref')}')), isFalse);
  });

  test('D-164 o espaço em itálico não é uma mudança, e o de um trecho pedido '
      'vai com ele', () {
    const old = [
      ParaRun('Leu '),
      ParaRun('a Ensign ', italic: true),
      ParaRun('na sala.'),
    ];
    final hunks = wordHunks(
      old,
      aiRuns(aiMarkup(old).replaceFirst('sala', 'cozinha')),
    );
    expect(hunks.single.runs.single.text, 'cozinha');
    expect(
      withHunks(const [
        ParaRun('um dois'),
      ], wordHunks(const [ParaRun('um dois')], aiRuns('*um dois*'))),
      const [ParaRun('um dois', italic: true)],
    );
    // O resto de um que já tem um trecho assim: os espaços vão junto.
    const some = [
      ParaRun('Você '),
      ParaRun('não', italic: true),
      ParaRun(' vê.'),
    ];
    expect(withHunks(some, wordHunks(some, aiRuns('*Você não vê.*'))), const [
      ParaRun('Você não vê.', italic: true),
    ]);
  });

  test('D-164 cada mudança leva só o motivo dela; as que se misturam, os dois, '
      'com o lote uma vez', () {
    List<(String, String)> of(String text, List<SuggestEdit> edits) {
      var now = text;
      for (final e in edits) {
        now = now.replaceFirst(e.was, e.now);
      }
      return [
        for (final (h, why) in hunksOf([ParaRun(text)], now, edits))
          (h.runs.map((r) => r.text).join(), why),
      ];
    }

    expect(
      of('O sino tocou e o gato fugiu.', const [
        SuggestEdit(1, 'gato', 'cão', why: '[a] dois'),
        SuggestEdit(1, 'sino', 'relógio', why: '[a] um'),
      ]),
      [('relógio', '[a] um'), ('cão', '[a] dois')],
    );
    // Vizinhas, com um espaço no meio: duas decisões.
    expect(
      of('O sino tocou.', const [
        SuggestEdit(1, 'sino', 'relógio', why: 'um'),
        SuggestEdit(1, 'tocou', 'soou', why: 'dois'),
      ]),
      [('relógio', 'um'), ('soou', 'dois')],
    );
    // A segunda muda o que a primeira pôs.
    expect(
      of('O sino tocou.', const [
        SuggestEdit(1, 'sino', 'relógio velho', why: '[a] um'),
        SuggestEdit(1, 'velho', 'novo', why: '[a] dois'),
      ]),
      [('relógio novo', '[a] um; dois')],
    );
  });
}
