// Os parágrafos de um documento do livro como o telefone os edita (a B5 do
// Quill de bolso, D-133): um por elemento do corpo, na mesma ordem em que o
// motor os enumera, para uma troca feita lá cair no parágrafo certo aqui.
//
// Editável é só o texto puro com negrito, itálico, sublinhado, riscado e quebra
// de linha, num estilo com nome e com o alinhamento posto à mão. Uma nota, um link, um campo, uma imagem, uma tabela ou uma
// lista travam o parágrafo: ele se lê, serve de âncora e nunca muda.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'odf_text.dart';
import 'odt_zip.dart';

/// Um trecho de um parágrafo editável.
class ParaRun {
  const ParaRun(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strike = false,
  });
  const ParaRun.of(this.text, int flags)
    : bold = flags & boldFlag != 0,
      italic = flags & italicFlag != 0,
      underline = flags & underlineFlag != 0,
      strike = flags & strikeFlag != 0;
  final String text;
  final bool bold, italic, underline, strike;

  static const boldFlag = 1, italicFlag = 2, underlineFlag = 4, strikeFlag = 8;
  static const allFlags = 15;

  int get flags =>
      (bold ? boldFlag : 0) |
      (italic ? italicFlag : 0) |
      (underline ? underlineFlag : 0) |
      (strike ? strikeFlag : 0);

  @override
  bool operator ==(Object other) =>
      other is ParaRun && other.text == text && other.flags == flags;
  @override
  int get hashCode => Object.hash(text, flags);
}

/// Junta os trechos vizinhos iguais e tira os vazios: dois parágrafos com a
/// mesma cara têm os mesmos trechos.
List<ParaRun> normalRuns(Iterable<ParaRun> runs) {
  final out = <ParaRun>[];
  for (final r in runs) {
    if (r.text.isEmpty) continue;
    if (out.isNotEmpty && out.last.flags == r.flags) {
      final last = out.removeLast();
      out.add(ParaRun.of(last.text + r.text, r.flags));
    } else {
      out.add(r);
    }
  }
  return out;
}

/// O alinhamento posto no parágrafo (D-147): [style] é o do estilo dele.
enum ParaAlign {
  style('estilo'),
  start('inicio'),
  center('centro'),
  end('fim'),
  justify('justificado');

  const ParaAlign(this.key);
  final String key;
}

class Para {
  Para(this.style, Iterable<ParaRun> runs, {this.align})
    : runs = List.unmodifiable(normalRuns(runs)),
      lockedKey = null;

  /// Um travado: [key] é o que ele tem dentro, e [text] é para ler.
  Para.locked(String key, String text)
    : style = '',
      runs = List.unmodifiable([if (text.isNotEmpty) ParaRun(text)]),
      align = null,
      lockedKey = key;

  /// O nome do estilo, como o motor o conhece ("Text body").
  final String style;
  final List<ParaRun> runs;
  final String? lockedKey;

  /// null: não se sabe (um telefone de antes do D-147). Aí ele não conta na
  /// comparação, e o computador deixa o que está lá.
  final ParaAlign? align;

  /// O mesmo parágrafo, com outro texto.
  Para withRuns(Iterable<ParaRun> runs) => Para(style, runs, align: align);

  bool get locked => lockedKey != null;
  String get text => runs.map((r) => r.text).join();

  @override
  bool operator ==(Object other) {
    if (other is! Para || other.lockedKey != lockedKey) return false;
    if (locked) return true;
    if (other.style != style || other.runs.length != runs.length) return false;
    if (align != null && other.align != null && align != other.align) {
      return false;
    }
    for (var i = 0; i < runs.length; i++) {
      if (runs[i] != other.runs[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      locked ? lockedKey.hashCode : Object.hash(style, Object.hashAll(runs));

  Map<String, Object?> toJson() => locked
      ? {'trava': lockedKey, 'texto': text}
      : {
          'estilo': style,
          'alinha': ?align?.key,
          'trechos': [
            for (final r in runs) [r.flags, r.text],
          ],
        };

  /// Lança [FormatException] se não vale.
  static Para fromJson(Object? j) {
    if (j case {'trava': final String key, 'texto': final String text}) {
      return Para.locked(key, text);
    }
    if (j
        case {'estilo': final String style, 'trechos': final List<Object?> runs}
        when style.isNotEmpty && style.length <= 200) {
      final align = (j as Map)['alinha'];
      return Para(
        style,
        [
          for (final r in runs)
            if (r case [final int f, final String t]
                when f >= 0 && f <= ParaRun.allFlags)
              ParaRun.of(cleanText(t), f)
            else
              throw const FormatException('trecho'),
        ],
        align: align == null
            ? null
            : ParaAlign.values.firstWhere(
                (a) => a.key == align,
                orElse: () => throw const FormatException('alinhamento'),
              ),
      );
    }
    throw const FormatException('parágrafo');
  }
}

/// Sem os caracteres que o XML não aceita, nem um fim de parágrafo no meio.
String cleanText(String s) => s
    .replaceAll('\r\n', '\n')
    .replaceAll('\r', '\n')
    .replaceAll(RegExp(r'[\x00-\x08\x0b\x0c\x0e-\x1f\ufffe\uffff]'), '');

/// Um documento lido: os parágrafos e, de cada um, a assinatura com toda a
/// formatação (para conferir que um não tocado ficou igual).
class ParaDoc {
  const ParaDoc(this.paras, this.signatures, {required this.tracked});
  final List<Para> paras;
  final List<String> signatures;

  /// Há alterações na Revisão, ou ela está gravando: o telefone só lê, porque
  /// o texto apagado também conta na ordem do motor.
  final bool tracked;
}

/// Lê o ODT em [path]; null se não se lê. É trabalho para um isolate.
ParaDoc? readParagraphs(String path) {
  try {
    return readParagraphsOf(File(path).readAsBytesSync());
  } on FileSystemException {
    return null;
  }
}

/// O mesmo, com o ODT na memória.
ParaDoc? readParagraphsOf(Uint8List odt) {
  final content = readZipEntry(odt, 'content.xml');
  return content == null
      ? null
      : parseParagraphs(utf8.decode(content, allowMalformed: true));
}

final _style = RegExp(
  r'<style:style\s([^>]*?)(?:/>|>([\s\S]*?)</style:style>)',
);
final _anyTag = RegExp(r'<(/?)([\w:.-]+)((?:\s[^>]*?)?)(/?)>');
final _textProps = RegExp(r'<style:text-properties\s([^>]*?)/?>');
final _paraProps = RegExp(r'<style:paragraph-properties\s([^>]*?)/?>');

/// Tira de [t] o traço [kind] ("underline", "line-through") e diz se ele está
/// ligado; null se não o diz. Um que não é o comum (duplo, ondulado, de outra
/// cor) fica em [t]: o telefone não o faz igual.
bool? _takeLine(Map<String, String> t, String kind) {
  final p = 'style:text-$kind';
  final style = t['$p-style'];
  if (style == null) return null;
  final plain =
      const {null, 'auto'}.contains(t['$p-width']) &&
      const {null, 'font-color'}.contains(t['$p-color']) &&
      const {null, 'single'}.contains(t['$p-type']) &&
      t['$p-text'] == null;
  if (style != 'none' && (style != 'solid' || !plain)) return null;
  t.removeWhere((k, _) => k.startsWith('$p-'));
  return style == 'solid';
}

/// O que o Dart ignora num trecho: a língua e o número da edição não se veem.
final _ignored = RegExp(
  r'rsid|^fo:(language|country)$|^style:(language|country|rfc|script)|-(asian|complex)$',
);

class _Auto {
  _Auto(
    this.parent,
    this.bold,
    this.italic,
    this.other,
    this.signature,
    this.layout, {
    this.underline,
    this.strike,
    this.align = ParaAlign.style,
  });
  final String? parent;
  final bool? bold, italic, underline, strike;
  final ParaAlign align;

  /// Diz mais do que o que os trechos sabem.
  final bool other;
  final String signature;

  /// A assinatura sem o que os trechos já dizem.
  final String layout;
}

Map<String, _Auto> _autoStyles(String xml) {
  final out = <String, _Auto>{};
  final from = xml.indexOf('<office:automatic-styles');
  final to = xml.indexOf('</office:automatic-styles>');
  if (from < 0 || to < from) return out;
  for (final m in _style.allMatches(xml.substring(from, to))) {
    final a = odfAttrs(m[1]!);
    final name = a['style:name'], family = a['style:family'];
    if (name == null || (family != 'text' && family != 'paragraph')) continue;
    final body = m[2] ?? '';
    final t = odfAttrs(_textProps.firstMatch(body)?[1] ?? '')
      ..removeWhere((k, _) => _ignored.hasMatch(k));
    final weight = t.remove('fo:font-weight'),
        slant = t.remove('fo:font-style');
    final before = {...t};
    final underline = _takeLine(t, 'underline'),
        strike = _takeLine(t, 'line-through');
    final said = {
      'fo:font-weight',
      'fo:font-style',
      for (final k in before.keys)
        if (!t.containsKey(k)) k,
    };
    List<String> propsOf({required bool looks}) => [
      for (final p in _anyTag.allMatches(body))
        if (p[1]!.isEmpty)
          if ((odfAttrs(p[3]!)..removeWhere(
                (k, _) => _ignored.hasMatch(k) || (!looks && said.contains(k)),
              ))
              case final attrs when attrs.isNotEmpty)
            '${p[2]}${(attrs.entries.map((e) => '${e.key}=${e.value}').toList()..sort())}',
    ];
    out['$family $name'] = _Auto(
      a['style:parent-style-name'],
      weight == null ? null : weight == 'bold' || weight == '700',
      slant == null ? null : slant != 'normal',
      t.isNotEmpty ||
          (family == 'text' && a['style:parent-style-name'] != null) ||
          (weight != null &&
              !const {'bold', '700', 'normal', '400'}.contains(weight)),
      '${a['style:parent-style-name'] ?? ''}|${propsOf(looks: true)}|${a['style:master-page-name'] ?? ''}',
      '${a['style:parent-style-name'] ?? ''}|${propsOf(looks: false)}|${a['style:master-page-name'] ?? ''}',
      underline: underline,
      strike: strike,
      align: switch (odfAttrs(
        _paraProps.firstMatch(body)?[1] ?? '',
      )['fo:text-align']) {
        'start' || 'left' => ParaAlign.start,
        'center' => ParaAlign.center,
        'end' || 'right' => ParaAlign.end,
        'justify' => ParaAlign.justify,
        _ => ParaAlign.style,
      },
    );
  }
  return out;
}

/// Os que viram negrito e itálico: os estilos de fábrica do LibreOffice.
const _namedLooks = {
  'Strong_20_Emphasis': (true, false),
  'Emphasis': (false, true),
};

const _declarations = {
  'text:sequence-decls',
  'text:variable-decls',
  'text:user-field-decls',
  'text:dde-connection-decls',
  'text:alphabetical-index-auto-mark-file',
  'office:forms',
  'text:tracked-changes',
  'text:soft-page-break',
};

/// Os blocos que só juntam parágrafos: o motor enumera os de dentro.
const _wrappers = {
  'text:list',
  'text:list-item',
  'text:list-header',
  'text:section',
  'text:table-of-content',
  'text:index-body',
  'text:index-title',
  'text:illustration-index',
  'text:table-index',
  'text:alphabetical-index',
  'text:user-index',
  'text:object-index',
  'text:bibliography',
  'text:numbered-paragraph',
};

/// Lê os elementos do corpo de [xml] (um `content.xml`). [spans] recebe onde
/// cada um começa e acaba.
///
/// Com o [marks], um marcador, um comentário ou uma alteração não trava o
/// parágrafo (D-158, D-159):
/// vai para lá o lugar de cada comentário e de cada marca da Revisão, pelo
/// índice do parágrafo. Só para quem troca pedaços: quem regrava o parágrafo
/// inteiro os perderia.
ParaDoc parseParagraphs(
  String xml, {
  List<(int, int)>? spans,
  Map<int, List<ParaMark>>? marks,
}) {
  final body = xml.indexOf('<office:text');
  final open = body < 0 ? -1 : xml.indexOf('>', body);
  final end = xml.lastIndexOf('</office:text>');
  if (open < 0 || end < open) return const ParaDoc([], [], tracked: false);
  final styles = _autoStyles(xml);
  final paras = <Para>[], signatures = <String>[];
  var tracked = false;
  var wrapped = 0;
  var at = open + 1;
  while (at < end) {
    final m = _anyTag.matchAsPrefix(xml, at) ?? _next(xml, at);
    if (m == null || m.start >= end) break;
    final name = m[2]!, closed = m[4]!.isNotEmpty;
    at = m.end;
    if (_wrappers.contains(name)) {
      if (!closed) wrapped += m[1]!.isEmpty ? 1 : -1;
      continue;
    }
    if (m[1]!.isNotEmpty) continue;
    final stop = closed ? m.end : _endOf(xml, name, m.end, end);
    if (_declarations.contains(name)) {
      if (name == 'text:tracked-changes' &&
          (!closed || odfAttrs(m[3]!)['text:track-changes'] != 'false')) {
        tracked = true;
      }
      at = stop;
      continue;
    }
    // As marcas da Revisão entre dois parágrafos, e a fonte de um índice.
    if (name != 'text:p' && name != 'text:h' && name != 'table:table') {
      at = stop;
      continue;
    }
    final inner = closed ? '' : xml.substring(m.end, stop - '</$name>'.length);
    final para = name == 'table:table' || wrapped > 0
        ? null
        : _editable(
            odfAttrs(m[3]!)['text:style-name'],
            inner,
            styles,
            marks == null ? null : (m) => (marks[paras.length] ??= []).add(m),
          );
    // O itálico do parágrafo inteiro mora no parágrafo ou num trecho, conforme
    // o motor o gravou: num editável, quem o diz são os trechos.
    signatures.add(
      para == null
          ? '$name ${_attrs(m[3]!, styles, name)}>${_signature(inner, styles)}'
          : '$name ${_attrs(m[3]!, styles, name, looks: false)}>'
                '${[for (final r in para.runs) '${r.flags}:${r.text}']}',
    );
    paras.add(para ?? _lockedOf(name, inner));
    spans?.add((m.start, stop));
    at = stop;
  }
  return ParaDoc(paras, signatures, tracked: tracked);
}

RegExpMatch? _next(String xml, int at) {
  final it = _anyTag.allMatches(xml, at).iterator;
  return it.moveNext() ? it.current : null;
}

/// Onde acaba o elemento [name] aberto antes de [from] (pode ter outros
/// iguais dentro: a tabela na tabela, o parágrafo na nota).
int _endOf(String xml, String name, int from, int limit) {
  var depth = 1;
  for (final m in _anyTag.allMatches(xml, from)) {
    if (m.start >= limit) break;
    if (m[2] != name || m[4]!.isNotEmpty) continue;
    depth += m[1]!.isEmpty ? 1 : -1;
    if (depth == 0) return m.end;
  }
  return limit;
}

Para _lockedOf(String name, String inner) {
  final tags = [
    name,
    for (final t in _anyTag.allMatches(inner))
      if (t[1]!.isEmpty &&
          t[2] != 'text:span' &&
          t[2] != 'text:soft-page-break')
        t[2]!,
  ].join(',');
  final text = odfParagraphText(
    odfWithoutNotes(inner)
        .replaceAll(
          RegExp(r'<office:annotation\b[\s\S]*?</office:annotation>'),
          '',
        )
        .replaceAll(RegExp(r'</text:(p|h)>'), '\n'),
  ).trim();
  return Para.locked('$tags|${odfParagraphText(inner)}', text);
}

/// O que está no meio do texto e não é texto: um comentário ([commentMark]) ou
/// uma marca da Revisão (a etiqueta dela, com o [id]). O [at] conta caracteres
/// do parágrafo, sem as marcas.
typedef ParaMark = ({int at, String tag, String id});
const commentMark = 'office:annotation';

/// O negrito, o itálico, o sublinhado e o riscado; null é o de fora.
typedef _Marks = (bool?, bool?, bool?, bool?);

final _annotation = RegExp(
  r'<office:annotation\s([^>]*[^/>])>[\s\S]*?</office:annotation>',
);

/// O parágrafo editável; null se tem algo que o telefone não edita.
Para? _editable(
  String? style,
  String source,
  Map<String, _Auto> styles,
  void Function(ParaMark mark)? mark,
) {
  // Do comentário fica só a marca: o texto dele não é do parágrafo.
  final inner = mark == null
      ? source
      : source.replaceAllMapped(
          _annotation,
          (m) => '<office:annotation ${m[1]}/>',
        );
  final own = styles['paragraph $style'];
  // O negrito do parágrafo inteiro, posto à mão, é do texto; o do estilo com
  // nome é do estilo.
  final runs = <ParaRun>[];
  final marks = <ParaMark>[];
  void put(String tag, [String id = '']) => marks.add((
    at: runs.fold(0, (n, r) => n + r.text.runes.length),
    tag: tag,
    id: id,
  ));
  final spans = <_Marks>[(own?.bold, own?.italic, own?.underline, own?.strike)];
  void write(String s) {
    var bold = false, italic = false, underline = false, strike = false;
    for (final (b, i, u, k) in spans) {
      bold = b ?? bold;
      italic = i ?? italic;
      underline = u ?? underline;
      strike = k ?? strike;
    }
    runs.add(
      ParaRun(
        s,
        bold: bold,
        italic: italic,
        underline: underline,
        strike: strike,
      ),
    );
  }

  var at = 0;
  for (final m in _anyTag.allMatches(inner)) {
    if (m.start > at) write(odfUnescape(inner.substring(at, m.start)));
    at = m.end;
    final close = m[1]!.isNotEmpty, empty = m[4]!.isNotEmpty;
    switch (m[2]) {
      case 'text:span':
        if (close) {
          if (spans.length > 1) spans.removeLast();
        } else if (!empty) {
          final name = odfAttrs(m[3]!)['text:style-name'];
          final look = _namedLooks[name];
          final auto = styles['text $name'];
          if (look != null) {
            spans.add((
              look.$1 ? true : null,
              look.$2 ? true : null,
              null,
              null,
            ));
          } else if (auto == null || auto.other) {
            return null;
          } else {
            spans.add((auto.bold, auto.italic, auto.underline, auto.strike));
          }
        }
      case 'text:s':
        if (!close) {
          write(' ' * (int.tryParse(odfAttrs(m[3]!)['text:c'] ?? '') ?? 1));
        }
      case 'text:tab':
        if (!close) write('\t');
      case 'text:line-break':
        if (!close) write('\n');
      case 'text:soft-page-break':
        break;
      case 'text:bookmark' || 'text:bookmark-start' || 'text:bookmark-end'
          when mark != null:
        break;
      case 'text:change' || 'text:change-start' || 'text:change-end'
          when mark != null:
        put(m[2]!, odfAttrs(m[3]!)['text:change-id'] ?? '');
      // O de um trecho mora no fim dele; o de um ponto, onde está.
      case 'office:annotation' when mark != null:
        final name = odfAttrs(m[3]!)['office:name'];
        if (name == null ||
            !RegExp(
              '<office:annotation-end [^>]*office:name="${RegExp.escape(name)}"',
            ).hasMatch(inner)) {
          put(commentMark);
        }
      case 'office:annotation-end' when mark != null:
        put(commentMark);
      default:
        return null;
    }
  }
  marks.forEach(mark ?? (_) {});
  if (at < inner.length) write(odfUnescape(inner.substring(at)));
  final named = own != null ? own.parent : style;
  return Para(
    decodeStyleName(named ?? 'Standard'),
    runs,
    align: own?.align ?? ParaAlign.style,
  );
}

/// Os atributos de uma marca, com os estilos automáticos trocados pelo que
/// dizem: o nome deles ("P1") muda a cada gravação.
String _attrs(
  String raw,
  Map<String, _Auto> styles,
  String tag, {
  bool looks = true,
}) {
  final family = tag == 'text:span' || tag == 'text:a' ? 'text' : 'paragraph';
  String? auto(String name) {
    final a = styles['$family $name'];
    return looks ? a?.signature : a?.layout;
  }

  final out = [
    for (final MapEntry(:key, :value) in odfAttrs(raw).entries)
      if (!key.contains('rsid') &&
          !key.endsWith(':id') &&
          key != 'office:name' &&
          key != 'loext:resolved' &&
          key != 'text:change-id' &&
          // Só a marca de fim do parágrafo, com um nome que o motor troca.
          key != 'loext:marker-style-name')
        key.endsWith('style-name')
            // Os da tabela e da imagem também têm nome automático.
            ? '$key=${auto(value) ?? (tag.startsWith('text:') ? '$value|[]|' : '')}'
            : '$key=$value',
  ]..sort();
  return out.join(' ');
}

String _signature(String inner, Map<String, _Auto> styles) {
  final out = StringBuffer();
  // Um trecho sem formatação (só o número da edição) não conta.
  final shown = <bool>[];
  var at = 0;
  for (final m in _anyTag.allMatches(inner)) {
    out.write(inner.substring(at, m.start));
    at = m.end;
    if (m[2] == 'text:soft-page-break') continue;
    if (m[1]!.isNotEmpty) {
      if (m[2] != 'text:span' || (shown.isNotEmpty && shown.removeLast())) {
        out.write('</${m[2]}>');
      }
      continue;
    }
    final attrs = _attrs(m[3]!, styles, m[2]!);
    if (m[2] == 'text:span') {
      final show = attrs != 'text:style-name=|[]|';
      if (m[4]!.isEmpty) shown.add(show);
      if (!show) continue;
    }
    out.write('<${m[2]} $attrs${m[4]}>');
  }
  out.write(inner.substring(at));
  // Os marcadores no mesmo ponto não têm ordem: o motor os troca de lugar a
  // cada gravação (os títulos com o alvo do sumário têm dois).
  return out.toString().replaceAllMapped(
    _bookmarks,
    (m) =>
        (_bookmark.allMatches(m[0]!).map((t) => t[0]!).toList()..sort()).join(),
  );
}

final _bookmark = RegExp(r'<text:bookmark(?:-start|-end)? [^>]*/>');
final _bookmarks = RegExp('(?:${_bookmark.pattern}){2,}');
