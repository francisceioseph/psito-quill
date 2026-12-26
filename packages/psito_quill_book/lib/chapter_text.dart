// O texto de um capítulo para ler fora do motor (a B2 do Quill de bolso,
// D-128): os parágrafos, os títulos, as cenas e os itens de lista, com o
// negrito, o itálico e os links. É o que o telefone mostra.
//
// Um varredor de marcas, com uma pilha, e não as expressões regulares do
// `odf_text.dart`: uma nota, um comentário e uma caixa de texto trazem
// parágrafos dentro de um parágrafo. Só leitura, e só o que a tela usa: a
// página, as fontes e as medidas do documento ficam com o motor.
import 'dart:convert';
import 'dart:io';

import 'odf_text.dart';
import 'odt_zip.dart';

/// Um trecho com a mesma formatação.
class TextRun {
  const TextRun(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strike = false,
    this.href,
    this.note,
  });

  final String text;
  final bool bold, italic, underline, strike;

  /// O destino de um link (`quill:nota/<id>`, `https://…`).
  final String? href;

  /// A chamada de uma nota de rodapé: o índice em [ChapterText.notes]. O
  /// [text] é o número que o documento mostra.
  final int? note;

  bool _sameLook(TextRun o) =>
      note == null &&
      o.note == null &&
      bold == o.bold &&
      italic == o.italic &&
      underline == o.underline &&
      strike == o.strike &&
      href == o.href;
}

enum BlockKind { paragraph, heading, scene, listItem, image }

enum BlockAlign { start, center, end }

/// Um bloco do capítulo, na ordem do texto.
class TextBlock {
  const TextBlock(
    this.kind,
    this.runs, {
    this.level = 0,
    this.align = BlockAlign.start,
    this.firstLineIndent = false,
    this.inset = false,
    this.marker = '',
    this.source = -1,
  });

  final BlockKind kind;
  final List<TextRun> runs;

  /// O nível do título (1, 2…) ou da lista.
  final int level;
  final BlockAlign align;

  /// A primeira linha recuada (o parágrafo de romance).
  final bool firstLineIndent;

  /// O parágrafo inteiro recuado (uma carta, uma citação).
  final bool inset;

  /// O marcador de um item de lista: "•" ou "3.".
  final String marker;

  /// O índice dele nos parágrafos de `readParagraphs` (uma tabela conta um);
  /// −1 se não está lá.
  final int source;

  /// O mesmo lugar no capítulo, com outro texto.
  TextBlock withRuns(List<TextRun> runs) => TextBlock(
    kind,
    runs,
    level: level,
    align: align,
    firstLineIndent: firstLineIndent,
    inset: inset,
    marker: marker,
    source: source,
  );

  String get text => runs.map((r) => r.note == null ? r.text : '').join();
}

class ChapterText {
  const ChapterText(this.blocks, this.notes);
  final List<TextBlock> blocks;

  /// O texto de cada nota de rodapé ou de fim, na ordem das chamadas.
  final List<List<TextRun>> notes;

  static const empty = ChapterText([], []);
}

/// Lê o capítulo em [path]; null se o arquivo não existe ou não se lê. É
/// trabalho para um isolate.
ChapterText? readChapterText(String path) {
  try {
    final zip = File(path).readAsBytesSync();
    final content = readZipEntry(zip, 'content.xml');
    if (content == null) return null;
    final styles = readZipEntry(zip, 'styles.xml');
    return parseChapterText(
      utf8.decode(content, allowMalformed: true),
      stylesXml: styles == null
          ? ''
          : utf8.decode(styles, allowMalformed: true),
    );
  } on FileSystemException {
    return null;
  }
}

/// O que se usa de um estilo; null é "não diz" (vale o do pai).
class _Look {
  const _Look({
    this.bold,
    this.italic,
    this.underline,
    this.strike,
    this.align,
    this.indent,
    this.left,
  });
  final bool? bold, italic, underline, strike;
  final BlockAlign? align;

  /// O recuo da primeira linha e o da margem esquerda, em centímetros.
  final double? indent, left;

  _Look over(_Look base) => _Look(
    bold: bold ?? base.bold,
    italic: italic ?? base.italic,
    underline: underline ?? base.underline,
    strike: strike ?? base.strike,
    align: align ?? base.align,
    indent: indent ?? base.indent,
    left: left ?? base.left,
  );
}

final _styleDecl = RegExp(
  r'<style:style\s([^>]*?)(?:/>|>([\s\S]*?)</style:style>)',
);
final _textProps = RegExp(r'<style:text-properties\s([^>]*?)/?>');
final _paraProps = RegExp(r'<style:paragraph-properties\s([^>]*?)/?>');
final _listDecl = RegExp(
  r'<text:list-style\s([^>]*?)>([\s\S]*?)</text:list-style>',
);
final _listLevel = RegExp(r'<text:list-level-style-(\w+)\s([^>]*?)/?>');
final _length = RegExp(r'^(-?[\d.]+)(cm|mm|in|pt)$');

double? _cm(String? v) {
  final m = _length.firstMatch(v ?? '');
  final n = double.tryParse(m?[1] ?? '');
  if (m == null || n == null) return null;
  return switch (m[2]) {
    'mm' => n / 10,
    'in' => n * 2.54,
    'pt' => n * 2.54 / 72,
    _ => n,
  };
}

/// Os estilos do documento, com o que vem dos pais.
class _Styles {
  _Styles(String stylesXml, String contentXml) {
    for (final xml in [stylesXml, contentXml]) {
      for (final m in _styleDecl.allMatches(xml)) {
        final a = odfAttrs(m[1]!);
        final family = a['style:family'], name = a['style:name'];
        if (name == null || (family != 'text' && family != 'paragraph')) {
          continue;
        }
        final body = m[2] ?? '';
        final t = odfAttrs(_textProps.firstMatch(body)?[1] ?? '');
        final p = odfAttrs(_paraProps.firstMatch(body)?[1] ?? '');
        bool? line(String? v) => v == null ? null : v != 'none';
        _raw['$family $name'] = (
          parent: a['style:parent-style-name'],
          look: _Look(
            bold: switch (t['fo:font-weight']) {
              null => null,
              'bold' => true,
              final w => (int.tryParse(w) ?? 400) >= 600,
            },
            italic: switch (t['fo:font-style']) {
              null => null,
              final s => s != 'normal',
            },
            underline: line(t['style:text-underline-style']),
            strike: line(t['style:text-line-through-style']),
            align: switch (p['fo:text-align']) {
              null => null,
              'center' => BlockAlign.center,
              'end' || 'right' => BlockAlign.end,
              _ => BlockAlign.start,
            },
            indent: _cm(p['fo:text-indent']),
            left: _cm(p['fo:margin-left']),
          ),
        );
      }
      for (final m in _listDecl.allMatches(xml)) {
        final name = odfAttrs(m[1]!)['style:name'];
        if (name == null) continue;
        _numbered[name] = {
          for (final l in _listLevel.allMatches(m[2]!))
            if (l[1] == 'number')
              if (odfAttrs(l[2]!) case final a
                  when (a['style:num-format'] ?? '').isNotEmpty)
                int.tryParse(a['text:level'] ?? '') ?? 1,
        };
      }
    }
  }

  final _raw = <String, ({String? parent, _Look look})>{};
  final _done = <String, _Look>{};
  final _numbered = <String, Set<int>>{};

  _Look look(String family, String? name, [int depth = 0]) {
    if (name == null || depth > 20) return const _Look();
    final key = '$family $name';
    final known = _done[key];
    if (known != null) return known;
    final s = _raw[key];
    if (s == null) return const _Look();
    return _done[key] = s.look.over(look(family, s.parent, depth + 1));
  }

  bool isNumbered(String? list, int level) =>
      _numbered[list]?.contains(level) ?? false;
}

/// Um parágrafo sendo lido.
class _Open {
  _Open(this.tag, this.style, this.look, this.level);
  final String tag;
  final String? style;
  final _Look look;
  final int level;
  final runs = <TextRun>[];
  final spans = <_Look>[];
  final links = <String?>[];

  void add(TextRun r) {
    if (r.text.isEmpty) return;
    if (runs.isNotEmpty && runs.last._sameLook(r)) {
      final last = runs.removeLast();
      runs.add(
        TextRun(
          last.text + r.text,
          bold: r.bold,
          italic: r.italic,
          underline: r.underline,
          strike: r.strike,
          href: r.href,
        ),
      );
    } else {
      runs.add(r);
    }
  }
}

class _OpenList {
  _OpenList(this.style);
  final String? style;
  int count = 0;

  /// O marcador já saiu neste item (o segundo parágrafo dele não o repete).
  bool marked = false;
}

/// O que não é texto do capítulo: o apagado pela Revisão, os comentários, as
/// descrições das imagens.
const _skipped = {
  'text:tracked-changes',
  'office:annotation',
  'office:forms',
  'text:sequence-decls',
  'text:variable-decls',
  'text:user-field-decls',
  'svg:title',
  'svg:desc',
  'office:binary-data',
  'text:ruby-text',
};

/// Um recuo menor que isto é da medida, não da intenção.
const _minIndentCm = 0.2;

/// Lê o corpo de [contentXml] com os estilos dele e os de [stylesXml].
ChapterText parseChapterText(String contentXml, {String stylesXml = ''}) {
  final xml = contentXml;
  final bodyTag = xml.indexOf('<office:text');
  if (bodyTag < 0) return ChapterText.empty;
  final styles = _Styles(stylesXml, xml);
  final scenes = sceneStyleNames(xml);
  final blocks = <TextBlock>[];
  final notes = <List<TextRun>>[];
  final open = <_Open>[];
  final lists = <_OpenList>[];
  // As notas abertas: o índice e quantos parágrafos havia abertos por fora.
  final noteStack = <({int index, int depth})>[];
  // A contagem do `readParagraphs`: um por parágrafo do corpo, vazio ou não,
  // e um por tabela. O que está solto fora deles não conta.
  var source = -1, tables = 0, frames = 0;
  // Dentro da `text:note-citation`: o texto é o número da chamada.
  StringBuffer? citation;

  void close() {
    final p = open.removeLast();
    if (noteStack.isNotEmpty && open.length == noteStack.last.depth) {
      final out = notes[noteStack.last.index];
      if (out.isNotEmpty) out.add(const TextRun('\n'));
      out.addAll(p.runs);
      return;
    }
    if (p.runs.every((r) => r.text.trim().isEmpty)) return;
    final look = p.look;
    final item = lists.isNotEmpty && p.tag == 'text:p';
    final isScene =
        p.tag == 'text:p' && p.style != null && scenes.contains(p.style);
    var marker = '';
    if (item && !lists.last.marked) {
      final l = lists.last..marked = true;
      l.count++;
      // O estilo vem da lista de fora, quando a de dentro não o repete.
      final style = lists.reversed
          .map((l) => l.style)
          .firstWhere((s) => s != null, orElse: () => null);
      marker = styles.isNumbered(style, lists.length) ? '${l.count}.' : '•';
    }
    blocks.add(
      TextBlock(
        p.tag == 'text:h'
            ? BlockKind.heading
            : isScene
            ? BlockKind.scene
            : item
            ? BlockKind.listItem
            : BlockKind.paragraph,
        p.runs,
        level: item ? lists.length : p.level,
        align: look.align ?? BlockAlign.start,
        firstLineIndent: (look.indent ?? 0) > _minIndentCm,
        inset: (look.left ?? 0) > _minIndentCm,
        marker: marker,
        source: frames > 0 && tables == 0 ? -1 : source,
      ),
    );
  }

  void write(String raw) {
    if (raw.isEmpty) return;
    if (citation != null) {
      citation.write(odfUnescape(raw));
      return;
    }
    if (open.isEmpty) return;
    final p = open.last;
    var look = p.look;
    for (final s in p.spans) {
      look = s.over(look);
    }
    p.add(
      TextRun(
        odfUnescape(raw),
        bold: look.bold ?? false,
        italic: look.italic ?? false,
        underline: look.underline ?? false,
        strike: look.strike ?? false,
        href: p.links.isEmpty ? null : p.links.last,
      ),
    );
  }

  var at = xml.indexOf('>', bodyTag) + 1;
  while (at > 0 && at < xml.length) {
    final lt = xml.indexOf('<', at);
    if (lt < 0) break;
    if (lt > at) write(xml.substring(at, lt));
    final gt = xml.indexOf('>', lt);
    if (gt < 0) break;
    at = gt + 1;
    if (xml.codeUnitAt(lt + 1) == 0x2F) {
      switch (xml.substring(lt + 2, gt).trim()) {
        case 'office:text':
          return ChapterText(blocks, notes);
        case 'text:p' || 'text:h':
          if (open.isNotEmpty) close();
        case 'text:span':
          if (open.isNotEmpty && open.last.spans.isNotEmpty) {
            open.last.spans.removeLast();
          }
        case 'text:a':
          if (open.isNotEmpty && open.last.links.isNotEmpty) {
            open.last.links.removeLast();
          }
        case 'table:table':
          if (tables > 0) tables--;
        case 'draw:frame':
          if (frames > 0) frames--;
        case 'text:list':
          if (lists.isNotEmpty) lists.removeLast();
        case 'text:note-citation':
          final label = citation?.toString() ?? '';
          citation = null;
          if (noteStack.isNotEmpty && open.isNotEmpty) {
            open.last.runs.add(TextRun(label, note: noteStack.last.index));
          }
        case 'text:note':
          if (noteStack.isNotEmpty) noteStack.removeLast();
      }
      continue;
    }
    final empty = xml.codeUnitAt(gt - 1) == 0x2F;
    final inside = xml.substring(lt + 1, empty ? gt - 1 : gt);
    final cut = inside.indexOf(_space);
    final name = cut < 0 ? inside : inside.substring(0, cut);
    if (_skipped.contains(name)) {
      if (empty) continue;
      final end = xml.indexOf('</$name>', at);
      if (end < 0) break;
      at = end + name.length + 3;
      continue;
    }
    Map<String, String> attrs() =>
        cut < 0 ? const {} : odfAttrs(inside.substring(cut));
    switch (name) {
      case 'table:table':
        if (tables == 0 && frames == 0 && open.isEmpty) source++;
        if (!empty) tables++;
      case 'draw:frame':
        if (!empty) frames++;
      case 'text:p' || 'text:h':
        if (tables == 0 && frames == 0 && open.isEmpty) source++;
        // Um parágrafo vazio é um espaço a mais no papel; aqui, nada.
        if (empty) continue;
        final a = attrs();
        final style = a['text:style-name'];
        open.add(
          _Open(
            name,
            style,
            styles.look('paragraph', style),
            name == 'text:h'
                ? int.tryParse(a['text:outline-level'] ?? '') ?? 1
                : 0,
          ),
        );
      case 'text:span':
        if (!empty && open.isNotEmpty) {
          open.last.spans.add(styles.look('text', attrs()['text:style-name']));
        }
      case 'text:a':
        if (!empty && open.isNotEmpty) {
          final href = attrs()['xlink:href'];
          open.last.links.add(href == null ? null : odfUnescape(href));
        }
      case 'text:s':
        write(' ' * (int.tryParse(attrs()['text:c'] ?? '') ?? 1));
      case 'text:tab':
        write('\u2003');
      case 'text:line-break':
        write('\n');
      case 'text:list':
        if (!empty) lists.add(_OpenList(attrs()['text:style-name']));
      case 'text:list-item':
        if (lists.isNotEmpty) lists.last.marked = false;
      case 'text:note':
        if (!empty) {
          noteStack.add((index: notes.length, depth: open.length));
          notes.add([]);
        }
      case 'text:note-citation':
        if (!empty) citation = StringBuffer();
      case 'draw:image':
        if (noteStack.isEmpty) {
          blocks.add(TextBlock(BlockKind.image, const [], source: source));
        }
    }
  }
  return ChapterText(blocks, notes);
}

final _space = RegExp(r'\s');
