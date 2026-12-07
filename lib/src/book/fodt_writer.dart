// O escritor de FODT (Etapa 13, D-114): o Markdown simples das notas e do
// importador de projetos (D-115) vira um ODT plano, que o motor converte em
// ODT (`pqk_convert`). O Dart nunca escreve ODT.
//
// Padrão Builder: o `_FodtBuilder` junta o corpo bloco a bloco (o título, o
// parágrafo, a lista), e o `build` põe o cabeçalho com os estilos.
//
// O que entende do Markdown, e só isso (o que as notas e os projetos usam):
//   - os títulos `#`, `##`, `###` (e mais, como 3);
//   - os parágrafos (as linhas seguidas juntam; uma linha vazia separa);
//   - as listas `-`, `*`, `+` e `1.` (um nível; `- [x]` perde a caixa);
//   - o negrito `**x**`, o itálico `*x*` ou `_x_`, e os dois `***x***`;
//   - os `[[Nome]]`, que viram um link `quill:` pelo [link] (o caminho (a)
//     da sonda e13-link) ou ficam como texto.
// O resto (tabelas, imagens, código) fica como texto.
//
// A sonda e13-md: um estilo com nome que o FODT não declara vira o
// "Standard" na conversão. Por isso o cabeçalho declara os que o corpo usa,
// com o pai de fábrica, e o motor os casa com os dele.

/// O link `quill:` de um `[[Nome]]`, ou null para deixar o texto.
typedef LinkOf = String? Function(String name);

/// [md] em FODT. [link] resolve os `[[Nome]]`.
String markdownToFodt(String md, {LinkOf? link}) {
  final b = _FodtBuilder(link ?? (_) => null);
  final lines = md.replaceAll('\r\n', '\n').split('\n');
  final para = <String>[];
  void flushPara() {
    if (para.isEmpty) return;
    b.paragraph(para.join(' '));
    para.clear();
  }

  for (final raw in lines) {
    final line = raw.trimRight();
    if (line.trim().isEmpty) {
      flushPara();
      b.endList();
      continue;
    }
    final h = _heading.firstMatch(line);
    if (h != null) {
      flushPara();
      b.endList();
      b.heading(h[1]!.length.clamp(1, 3), h[2]!);
      continue;
    }
    final item = _item.firstMatch(line);
    if (item != null) {
      flushPara();
      b.listItem(item[2]!, numbered: item[1]!.contains(RegExp(r'\d')));
      continue;
    }
    b.endList();
    para.add(line.trim());
  }
  flushPara();
  b.endList();
  return b.build();
}

/// O texto puro (um `.txt`) em FODT: cada bloco entre linhas vazias é um
/// parágrafo, sem marcas.
String plainTextToFodt(String text) {
  final b = _FodtBuilder((_) => null);
  for (final block in text.replaceAll('\r\n', '\n').split(RegExp(r'\n\s*\n'))) {
    final t = block.split('\n').map((l) => l.trim()).join(' ').trim();
    if (t.isNotEmpty) b.plainParagraph(t);
  }
  return b.build();
}

/// Uma nota nova e vazia, só com o [title] como título.
String titledFodt(String title) {
  final b = _FodtBuilder((_) => null);
  if (title.trim().isNotEmpty) b.heading(1, title.trim());
  return b.build();
}

final _heading = RegExp(r'^(#{1,6})\s+(.+?)\s*#*$');
final _item = RegExp(r'^\s*([-*+]|\d+[.)])\s+(?:\[[ xX]\]\s+)?(.+)$');

/// O XML de um texto: os cinco caracteres reservados.
String escapeXml(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

class _FodtBuilder {
  _FodtBuilder(this.link);

  final LinkOf link;
  final _body = StringBuffer();

  /// A lista aberta: null fora de uma; true numerada.
  bool? _list;
  bool _usedNumbers = false;

  void heading(int level, String text) => _body.write(
    '<text:h text:style-name="Heading_20_$level" '
    'text:outline-level="$level">${_inline(text)}</text:h>',
  );

  void paragraph(String text) => _body.write(
    '<text:p text:style-name="Text_20_body">${_inline(text)}</text:p>',
  );

  void plainParagraph(String text) => _body.write(
    '<text:p text:style-name="Text_20_body">${escapeXml(text)}</text:p>',
  );

  void listItem(String text, {required bool numbered}) {
    if (_list != numbered) {
      endList();
      _list = numbered;
      if (numbered) _usedNumbers = true;
      _body.write(
        '<text:list text:style-name="${numbered ? 'QuillNumeros' : 'QuillLista'}">',
      );
    }
    _body.write(
      '<text:list-item><text:p text:style-name="List_20_Bullet">'
      '${_inline(text)}</text:p></text:list-item>',
    );
  }

  void endList() {
    if (_list == null) return;
    _body.write('</text:list>');
    _list = null;
  }

  /// O negrito, o itálico e as ligações de uma linha, com o XML escapado.
  String _inline(String text) {
    final out = StringBuffer();
    var i = 0;
    for (final m in _inlineMark.allMatches(text)) {
      out.write(escapeXml(text.substring(i, m.start)));
      if (m[1] != null) {
        final name = m[1]!.trim();
        final href = link(name);
        out.write(
          href == null
              ? escapeXml(m[0]!)
              : '<text:a xlink:type="simple" xlink:href="${escapeXml(href)}">'
                    '${escapeXml(name)}</text:a>',
        );
      } else {
        final (style, inner) = m[2] != null
            ? ('QuillNegritoItalico', m[2]!)
            : m[3] != null
            ? ('QuillNegrito', m[3]!)
            : ('QuillItalico', m[4] ?? m[5]!);
        // Dentro do negrito e do itálico, as ligações valem (**[[Teo]]**).
        out.write(
          '<text:span text:style-name="$style">${_inline(inner)}</text:span>',
        );
      }
      i = m.end;
    }
    out.write(escapeXml(text.substring(i)));
    return out.toString();
  }

  static final _inlineMark = RegExp(
    r'\[\[([^\[\]\n]+)\]\]'
    r'|\*\*\*(.+?)\*\*\*'
    r'|\*\*(.+?)\*\*'
    r'|(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?![\w*])'
    r'|(?<![\w_])_(?!\s)(.+?)(?<!\s)_(?![\w_])',
  );

  String build() {
    final numbers = _usedNumbers
        ? '<text:list-style style:name="QuillNumeros">'
              '<text:list-level-style-number text:level="1" style:num-suffix="." style:num-format="1">'
              '<style:list-level-properties text:list-level-position-and-space-mode="label-alignment">'
              '<style:list-level-label-alignment text:label-followed-by="listtab" '
              'text:list-tab-stop-position="0.635cm" fo:text-indent="-0.635cm" fo:margin-left="0.635cm"/>'
              '</style:list-level-properties></text:list-level-style-number></text:list-style>'
        : '';
    return '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<office:document '
        'xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" '
        'xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0" '
        'xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" '
        'xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0" '
        'xmlns:xlink="http://www.w3.org/1999/xlink" '
        'office:version="1.3" '
        'office:mimetype="application/vnd.oasis.opendocument.text">'
        '<office:styles>'
        '${_named('Heading_20_1', 'Heading 1', 'Heading', outline: 1)}'
        '${_named('Heading_20_2', 'Heading 2', 'Heading', outline: 2)}'
        '${_named('Heading_20_3', 'Heading 3', 'Heading', outline: 3)}'
        '${_named('Text_20_body', 'Text body', 'Standard')}'
        '${_named('List_20_Bullet', 'List Bullet', 'Text_20_body', list: true)}'
        '</office:styles>'
        '<office:automatic-styles>'
        '<style:style style:name="QuillNegrito" style:family="text">'
        '<style:text-properties fo:font-weight="bold" style:font-weight-asian="bold" style:font-weight-complex="bold"/></style:style>'
        '<style:style style:name="QuillItalico" style:family="text">'
        '<style:text-properties fo:font-style="italic" style:font-style-asian="italic" style:font-style-complex="italic"/></style:style>'
        '<style:style style:name="QuillNegritoItalico" style:family="text">'
        '<style:text-properties fo:font-weight="bold" fo:font-style="italic"/></style:style>'
        '<text:list-style style:name="QuillLista">'
        '<text:list-level-style-bullet text:level="1" text:bullet-char="•">'
        '<style:list-level-properties text:list-level-position-and-space-mode="label-alignment">'
        '<style:list-level-label-alignment text:label-followed-by="listtab" '
        'text:list-tab-stop-position="0.635cm" fo:text-indent="-0.635cm" fo:margin-left="0.635cm"/>'
        '</style:list-level-properties></text:list-level-style-bullet></text:list-style>'
        '$numbers'
        '</office:automatic-styles>'
        '<office:body><office:text>$_body</office:text></office:body>'
        '</office:document>\n';
  }

  /// Um estilo de parágrafo com nome, declarado com o pai de fábrica.
  static String _named(
    String name,
    String display,
    String parent, {
    int? outline,
    bool list = false,
  }) =>
      '<style:style style:name="$name" style:display-name="$display" '
      'style:family="paragraph" style:parent-style-name="$parent"'
      '${outline == null ? '' : ' style:next-style-name="Text_20_body" style:default-outline-level="$outline"'}'
      ' style:class="${list ? 'list' : 'text'}"/>';
}
