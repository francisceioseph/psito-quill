// O colar que mescla (D-151): do HTML fica só o texto, os parágrafos e as
// marcas (negrito, itálico, sublinhado, riscado). A fonte, o tamanho, a cor e
// o estilo são os de onde a pessoa está. Puro, sem o motor.
//
// Um leitor pequeno, e não uma dependência: a área traz o HTML de um
// navegador, do Google Docs, do Word ou do LibreOffice, e daqui só saem
// parágrafos e marcas. Nada do HTML chega ao motor.

/// As marcas de um trecho, nos bits da macro `PorTrechos`.
const mergeBold = 1, mergeItalic = 2, mergeUnderline = 4, mergeStrike = 8;

/// Um pedaço de parágrafo com as mesmas marcas. Uma quebra de linha é `\n`.
typedef MergeRun = ({String text, int marks});

/// O que sai com tudo o que tem dentro: código, CSS, o título da página, e a
/// nota de rodapé do LibreOffice (o número no texto e o bloco no fim).
final _dropped = RegExp(
  r'<(script|style|title|template|noscript|svg|iframe|object)\b[\s\S]*?</\1\s*>'
  r'|<a\b[^>]*\bsd(?:foot|end)note(?:anc|sym)\b[^>]*>[\s\S]*?</a\s*>'
  r'|<div\b[^>]*\bid="sd(?:foot|end)note\d+"[^>]*>[\s\S]*?</div\s*>',
  caseSensitive: false,
);

/// Um comentário, uma tag (com os valores entre aspas inteiros) ou um texto.
final _token = RegExp(
  '<!--[\\s\\S]*?-->|<[!?][^>]*>'
  '|<(/?)([a-zA-Z][a-zA-Z0-9]*)((?:[^>"\']|"[^"]*"|\'[^\']*\')*)>'
  '|[^<]+|<',
);
final _styleAttribute = RegExp(
  '\\sstyle\\s*=\\s*("[^"]*"|\'[^\']*\')',
  caseSensitive: false,
);
final _spaces = RegExp('[ \t\r\n\f]+');

/// Os controles que sobram (o motor usa alguns como marca de campo).
final _controls = RegExp('[\x00-\x08\x0b\x0e-\x1f]');
final _entity = RegExp('&(#[xX][0-9a-fA-F]+|#[0-9]+|[a-zA-Z][a-zA-Z0-9]*);');

const _blocks = {
  'p', 'div', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'li', 'ul', 'ol', //
  'blockquote', 'pre', 'table', 'tr', 'td', 'th', 'dt', 'dd', 'section',
  'article', 'header', 'footer', 'body', 'html', 'head', 'hr', 'figure',
};

/// As que não têm fim: não entram na pilha.
const _void = {'br', 'img', 'hr', 'meta', 'link', 'input', 'col', 'wbr'};

const _tagMarks = {
  'b': mergeBold,
  'strong': mergeBold,
  'i': mergeItalic,
  'em': mergeItalic,
  'cite': mergeItalic,
  'u': mergeUnderline,
  'ins': mergeUnderline,
  's': mergeStrike,
  'strike': mergeStrike,
  'del': mergeStrike,
};

/// Os parágrafos de [html] com as marcas. Vazio: não há texto (só uma
/// imagem, por exemplo).
List<List<MergeRun>> mergeParagraphs(String html) {
  final reader = _Reader();
  for (final m in _token.allMatches(html.replaceAll(_dropped, ''))) {
    final name = m[2]?.toLowerCase();
    if (name != null) {
      m[1]!.isEmpty ? reader.open(name, m[3]!) : reader.close(name);
    } else if (!m[0]!.startsWith('<') || m[0] == '<') {
      reader.text(m[0]!);
    }
  }
  reader.endParagraph();
  final out = reader.paragraphs;
  return out.any((p) => p.isNotEmpty) ? out : const [];
}

class _Reader {
  final paragraphs = <List<MergeRun>>[];
  final _stack = <(String, int)>[];
  var _runs = <MergeRun>[];

  /// Um `<p>` aberto com só um `<br>` é um parágrafo vazio de propósito; um
  /// `<br>` solto entre dois parágrafos (o Google Docs) não é nada.
  bool _inParagraph = false;

  int get _marks => _stack.isEmpty ? 0 : _stack.last.$2;

  void open(String name, String attributes) {
    if (name == 'br') {
      if (_runs.isNotEmpty || _inParagraph) _add('\n');
      return;
    }
    if (_blocks.contains(name)) {
      endParagraph();
      _inParagraph = name == 'p' || name == 'div';
    }
    if (_void.contains(name) || attributes.endsWith('/')) return;
    _stack.add((name, _marksOf(name, attributes, _marks)));
  }

  void close(String name) {
    if (_blocks.contains(name)) endParagraph();
    final at = _stack.lastIndexWhere((e) => e.$1 == name);
    if (at >= 0) _stack.removeRange(at, _stack.length);
  }

  void text(String raw) {
    // Os espaços e as quebras do código viram um espaço, como na tela.
    var s = _unescape(raw.replaceAll(_spaces, ' ').replaceAll(_controls, ''));
    if (s.startsWith(' ') &&
        (_runs.isEmpty || RegExp(r'[ \n]$').hasMatch(_runs.last.text))) {
      s = s.substring(1);
    }
    if (s.isNotEmpty) _add(s);
  }

  void _add(String s) {
    if (_runs.isNotEmpty && _runs.last.marks == _marks) {
      _runs.last = (text: _runs.last.text + s, marks: _marks);
    } else {
      _runs.add((text: s, marks: _marks));
    }
  }

  void endParagraph() {
    final any = _runs.isNotEmpty;
    // O espaço e a quebra do fim não se veem no HTML.
    while (_runs.isNotEmpty) {
      final last = _runs.removeLast();
      final s = last.text.replaceFirst(RegExp(r'[ \n]+$'), '');
      if (s.isEmpty) continue;
      _runs.add((text: s, marks: last.marks));
      break;
    }
    if (any) paragraphs.add(_runs);
    _runs = [];
    _inParagraph = false;
  }
}

/// As marcas dentro de um elemento: as de fora, a da tag, e o que o `style`
/// dele diz (o Google Docs embrulha tudo num `<b>` de peso normal).
int _marksOf(String tag, String attributes, int outer) {
  var marks = outer | (_tagMarks[tag] ?? 0);
  final style = _styleAttribute.firstMatch(attributes)?[1];
  if (style == null) return marks;
  void set(int mark, bool on) => marks = on ? marks | mark : marks & ~mark;
  final css = _unescape(style.substring(1, style.length - 1)).toLowerCase();
  for (final declaration in css.split(';')) {
    final colon = declaration.indexOf(':');
    if (colon < 0) continue;
    final value = declaration
        .substring(colon + 1)
        .replaceAll('!important', '')
        .trim();
    switch (declaration.substring(0, colon).trim()) {
      case 'font-weight':
        final n = int.tryParse(value);
        if (n != null) {
          set(mergeBold, n >= 600);
        } else if (value.startsWith('bold')) {
          set(mergeBold, true);
        } else if (value == 'normal') {
          set(mergeBold, false);
        }
      case 'font-style':
        if (value == 'normal') set(mergeItalic, false);
        if (value.startsWith('italic') || value.startsWith('oblique')) {
          set(mergeItalic, true);
        }
      // O "none" não apaga a linha de quem está em volta (o CSS é assim).
      case 'text-decoration' || 'text-decoration-line':
        if (value.contains('underline')) set(mergeUnderline, true);
        if (value.contains('line-through')) set(mergeStrike, true);
    }
  }
  return marks;
}

String _unescape(String s) => !s.contains('&')
    ? s
    : s.replaceAllMapped(_entity, (m) {
        final e = m[1]!;
        if (!e.startsWith('#')) return _named[e] ?? m[0]!;
        final code = e.startsWith(RegExp('#[xX]'))
            ? int.tryParse(e.substring(2), radix: 16)
            : int.tryParse(e.substring(1));
        if (code == 9 || code == 10 || code == 13) return ' ';
        // Um controle ou um número fora do Unicode não entra no texto.
        return code == null ||
                code < 0x20 ||
                code > 0x10ffff ||
                (code >= 0xd800 && code < 0xe000)
            ? ''
            : String.fromCharCode(code);
      });

/// As entidades com nome: as do HTML 4 para o Latin-1 (de U+00A0 a U+00FF,
/// na ordem) e a pontuação.
final Map<String, String> _named = {
  for (final (i, n)
      in ('nbsp iexcl cent pound curren yen brvbar sect uml copy ordf laquo '
              'not shy reg macr deg plusmn sup2 sup3 acute micro para middot '
              'cedil sup1 ordm raquo frac14 frac12 frac34 iquest Agrave Aacute '
              'Acirc Atilde Auml Aring AElig Ccedil Egrave Eacute Ecirc Euml '
              'Igrave Iacute Icirc Iuml ETH Ntilde Ograve Oacute Ocirc Otilde '
              'Ouml times Oslash Ugrave Uacute Ucirc Uuml Yacute THORN szlig '
              'agrave aacute acirc atilde auml aring aelig ccedil egrave '
              'eacute ecirc euml igrave iacute icirc iuml eth ntilde ograve '
              'oacute ocirc otilde ouml divide oslash ugrave uacute ucirc uuml '
              'yacute thorn yuml')
          .split(' ')
          .indexed)
    n: String.fromCharCode(0xa0 + i),
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
  'ndash': '\u2013',
  'mdash': '\u2014',
  'lsquo': '\u2018',
  'rsquo': '\u2019',
  'sbquo': '\u201a',
  'ldquo': '\u201c',
  'rdquo': '\u201d',
  'bdquo': '\u201e',
  'hellip': '\u2026',
  'bull': '\u2022',
  'lsaquo': '\u2039',
  'rsaquo': '\u203a',
  'dagger': '\u2020',
  'euro': '\u20ac',
  'trade': '\u2122',
  'ensp': '\u2002',
  'emsp': '\u2003',
  'thinsp': '\u2009',
  'zwnj': '\u200c',
  'zwj': '\u200d',
  'oelig': '\u0153',
  'OElig': '\u0152',
};
