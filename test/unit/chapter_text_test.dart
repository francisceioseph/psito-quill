// O leitor de capítulos do Quill de bolso (D-128): o que o telefone mostra.
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill_book/chapter_text.dart';

ChapterText _read(String body, {String automatic = '', String styles = ''}) =>
    parseChapterText(
      '<office:document-content><office:automatic-styles>$automatic'
      '</office:automatic-styles><office:body><office:text>$body'
      '</office:text></office:body></office:document-content>',
      stylesXml: styles,
    );

String _style(
  String name, {
  String family = 'text',
  String? parent,
  String text = '',
  String para = '',
}) =>
    '<style:style style:name="$name" style:family="$family"'
    '${parent == null ? '' : ' style:parent-style-name="$parent"'}>'
    '${para.isEmpty ? '' : '<style:paragraph-properties $para/>'}'
    '${text.isEmpty ? '' : '<style:text-properties $text/>'}</style:style>';

/// "texto" ou "texto[bi]", para ler o que falhou.
List<String> _runs(TextBlock b) => [
  for (final r in b.runs)
    '${r.text}${[if (r.bold) 'b', if (r.italic) 'i', if (r.underline) 'u', if (r.strike) 's', if (r.note != null) 'n${r.note}'].join().replaceFirstMapped(RegExp(r'.+'), (m) => '[${m[0]}]')}',
];

void main() {
  test('Dado um ODT gravado pelo LibreOffice, quando leio, então saem os '
      'títulos, a nota, a lista e a imagem', () {
    final c = readChapterText('test/fixtures/capitulo-curto.odt')!;
    expect(
      [for (final b in c.blocks) b.kind],
      [
        BlockKind.paragraph,
        BlockKind.heading,
        BlockKind.heading,
        for (var i = 0; i < 7; i++) BlockKind.paragraph,
        BlockKind.listItem,
        BlockKind.listItem,
        BlockKind.image,
      ],
    );
    expect((c.blocks[1].level, c.blocks[1].text), (1, 'Capítulo 1: A poeira'));
    expect(c.blocks[2].level, 2);
    expect(_runs(c.blocks[9]), [
      'Com nota',
      '1[n0]',
      ' e marcador começa aqui.',
    ]);
    expect(c.notes.single.single.text, 'A nota de rodapé.');
  });

  test('Dado um arquivo que não existe, quando leio, então vem null', () {
    expect(readChapterText('test/fixtures/nao-existe.odt'), isNull);
  });

  test('Dado negrito e itálico aninhados, quando leio, então cada trecho tem '
      'o seu, e os iguais vizinhos se juntam', () {
    final c = _read(
      '<text:p>Era <text:span text:style-name="T1">muito '
      '<text:span text:style-name="T2">tarde</text:span></text:span>'
      '<text:span text:style-name="T3"> já</text:span>.</text:p>',
      automatic:
          _style('T1', text: 'fo:font-style="italic"') +
          _style('T2', text: 'fo:font-weight="bold"') +
          _style('T3', text: 'officeooo:rsid="001"'),
    );
    expect(_runs(c.blocks.single), ['Era ', 'muito [i]', 'tarde[bi]', ' já.']);
  });

  test('Dado um parágrafo em itálico pelo estilo do livro, quando um trecho '
      'volta ao normal, então o trecho não é itálico', () {
    final c = _read(
      '<text:p text:style-name="P1">Pensou: <text:span text:style-name="T1">'
      'não</text:span></text:p>',
      automatic:
          _style('P1', family: 'paragraph', parent: 'Pensamento') +
          _style('T1', text: 'fo:font-style="normal"'),
      styles: _style(
        'Pensamento',
        family: 'paragraph',
        text: 'fo:font-style="italic"',
      ),
    );
    expect(_runs(c.blocks.single), ['Pensou: [i]', 'não']);
  });

  test('Dado um comentário e um trecho apagado na Revisão, quando leio, então '
      'nenhum dos dois entra no texto', () {
    final c = _read(
      '<text:tracked-changes><text:changed-region><text:deletion>'
      '<text:p>APAGADO</text:p></text:deletion></text:changed-region>'
      '</text:tracked-changes>'
      '<text:p>Antes<office:annotation office:name="1"><dc:creator>Ana'
      '</dc:creator><text:p>COMENTÁRIO</text:p></office:annotation> depois'
      '<office:annotation-end office:name="1"/>.</text:p>',
    );
    expect(c.blocks.single.text, 'Antes depois.');
  });

  test('Dado uma nota de dois parágrafos no meio de um itálico, quando leio, '
      'então o parágrafo segue depois dela, ainda em itálico', () {
    final c = _read(
      '<text:p><text:span text:style-name="T1">Um<text:note>'
      '<text:note-citation>3</text:note-citation><text:note-body>'
      '<text:p>A</text:p><text:p>B</text:p></text:note-body></text:note>'
      ' dois</text:span></text:p>',
      automatic: _style('T1', text: 'fo:font-style="italic"'),
    );
    expect(_runs(c.blocks.single), ['Um[i]', '3[n0]', ' dois[i]']);
    expect(c.notes.single.map((r) => r.text).join(), 'A\nB');
  });

  test('Dado um separador no estilo Cena e um parágrafo centralizado, quando '
      'leio, então só o separador é cena', () {
    final c = _read(
      '<text:p text:style-name="P1">* * *</text:p>'
      '<text:p text:style-name="P2">FIM</text:p>',
      automatic:
          _style('P1', family: 'paragraph', parent: 'Cena') +
          _style('P2', family: 'paragraph', para: 'fo:text-align="center"'),
    );
    expect(c.blocks.first.kind, BlockKind.scene);
    expect(c.blocks.last.kind, BlockKind.paragraph);
    expect(c.blocks.last.align, BlockAlign.center);
  });

  test('Dado uma lista numerada com outra dentro, quando leio, então cada '
      'item tem o marcador do nível dele, uma vez só', () {
    final c = _read(
      '<text:list text:style-name="L1"><text:list-item><text:p>um</text:p>'
      '<text:p>ainda um</text:p><text:list><text:list-item><text:p>dentro'
      '</text:p></text:list-item></text:list></text:list-item>'
      '<text:list-item><text:p>dois</text:p></text:list-item></text:list>',
      automatic:
          '<text:list-style style:name="L1">'
          '<text:list-level-style-number text:level="1" style:num-format="1"/>'
          '<text:list-level-style-bullet text:level="2" text:bullet-char="-"/>'
          '</text:list-style>',
    );
    expect(
      [for (final b in c.blocks) (b.marker, b.level, b.text)],
      [
        ('1.', 1, 'um'),
        ('', 1, 'ainda um'),
        ('•', 2, 'dentro'),
        ('2.', 1, 'dois'),
      ],
    );
  });

  test('Dado espaços do ODF, quebras, entidades e um link, quando leio, então '
      'o texto sai certo, e o link guarda o destino', () {
    final c = _read(
      '<text:p>a<text:s text:c="3"/>b<text:line-break/>c &amp;lt; '
      '<text:a xlink:type="simple" xlink:href="quill:nota/n1">Ana</text:a>'
      '</text:p><text:p/><text:p>  </text:p>',
    );
    expect(c.blocks.single.text, 'a   b\nc &lt; Ana');
    expect(c.blocks.single.runs.last.href, 'quill:nota/n1');
  });

  test('Dado recuos, quando leio, então a primeira linha e o parágrafo '
      'inteiro se distinguem', () {
    final c = _read(
      '<text:p text:style-name="P1">a</text:p>'
      '<text:p text:style-name="P2">b</text:p>',
      automatic:
          _style('P1', family: 'paragraph', para: 'fo:text-indent="1.25cm"') +
          _style('P2', family: 'paragraph', para: 'fo:margin-left="0.5in"'),
    );
    expect(
      [for (final b in c.blocks) (b.firstLineIndent, b.inset)],
      [(true, false), (false, true)],
    );
  });

  test(
    'Dado um XML cortado no meio, quando leio, então não trava nem lança',
    () {
      const whole =
          '<office:text><text:p>a<text:span text:style-name="T">b</text:span>'
          '<text:note><text:note-citation>1</text:note-citation></text:note>'
          '</text:p></office:text>';
      for (var i = 0; i < whole.length; i++) {
        parseChapterText(whole.substring(0, i));
      }
    },
  );

  test('o estilo é o que tem nome, e não o automático da formatação', () {
    final t = parseChapterText(
      '<office:document><office:styles>'
      '<style:style style:name="Text_20_body" style:family="paragraph"/>'
      '<style:style style:name="Carta" style:family="paragraph" '
      'style:parent-style-name="Text_20_body"/></office:styles>'
      '<office:automatic-styles>'
      '<style:style style:name="P1" style:family="paragraph" '
      'style:parent-style-name="Text_20_body"/></office:automatic-styles>'
      '<office:body><office:text>'
      '<text:p text:style-name="P1">a</text:p>'
      '<text:p text:style-name="Carta">b</text:p>'
      '<text:h text:style-name="Heading_20_1">c</text:h>'
      '<text:p>d</text:p></office:text></office:body></office:document>',
    );
    expect(
      [for (final b in t.blocks) b.style],
      ['Text body', 'Carta', 'Heading 1', ''],
    );
  });
}
