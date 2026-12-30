// As contas das sugestões da IA (D-157): o que muda, em que lugar, e o que se
// recusa. O que o motor faz com elas está no `integration_test/ai_test.dart`.
import 'package:flutter_test/flutter_test.dart';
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
    expect(why(const [SuggestDelete(4, 'Só.')]), RefusedWhy.neighbours);
    expect(
      why(const [SuggestEdit(1, 'Um', 'O'), SuggestDelete(1, 'Um')]),
      RefusedWhy.twice,
    );
  });

  test('Dado o que espera resposta, então ele trava, e o índice do motor conta '
      'o parágrafo apagado', () {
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
    expect(d.pending, [true, true, true, true, false]);
    expect([for (final p in d.doc.paras) p.locked], d.pending);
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
}
