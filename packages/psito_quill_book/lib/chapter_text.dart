// O texto de um capítulo para ler fora do motor (a B2 do Quill de bolso,
// D-128): os parágrafos, os títulos, as cenas e os itens de lista, com o
// negrito, o itálico e os links. É o que o telefone mostra.
//
// Um varredor de marcas, com uma pilha, e não as expressões regulares do
// `odf_text.dart`: uma nota, um comentário e uma caixa de texto trazem
// parágrafos dentro de um parágrafo. Só leitura, e só o que a tela usa: a
// página fica com o motor.
import 'dart:convert';
import 'dart:io';

import 'merge.dart' show sameList;
import 'odf_text.dart';
import 'odt_zip.dart';
import 'text_look.dart';

export 'text_look.dart' show BlockAlign, TextLook;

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
    this.font,
    this.size,
    this.color,
    this.changes = const [],
    this.gone = false,
  });

  final String text;
  final bool bold, italic, underline, strike;

  /// As marcas da Revisão em que ele está, pelos ids do arquivo; [gone] é um
  /// texto que uma delas quer tirar. Só para quem as pediu (D-161).
  final List<String> changes;
  final bool gone;

  /// O que o trecho tem de diferente do parágrafo dele (ver [TextLook]).
  final String? font;
  final double? size;
  final int? color;

  /// O destino de um link (`quill:nota/<id>`, `https://…`).
  final String? href;

  /// A chamada de uma nota de rodapé: o índice em [ChapterText.notes]. O
  /// [text] é o número que o documento mostra.
  final int? note;

  /// Um pedaço dele, com a mesma cara.
  TextRun cut(int from, int to) => withText(text.substring(from, to));

  TextRun withText(String text, {List<String>? changes, bool? gone}) => TextRun(
    text,
    bold: bold,
    italic: italic,
    underline: underline,
    strike: strike,
    href: href,
    note: note,
    font: font,
    size: size,
    color: color,
    changes: changes ?? this.changes,
    gone: gone ?? this.gone,
  );

  bool _sameLook(TextRun o) => note == null && o.note == null && _look(o);

  bool _look(TextRun o) =>
      bold == o.bold &&
      italic == o.italic &&
      underline == o.underline &&
      strike == o.strike &&
      font == o.font &&
      size == o.size &&
      color == o.color &&
      href == o.href &&
      gone == o.gone &&
      sameList(changes, o.changes);

  bool sameAs(TextRun o) => text == o.text && note == o.note && _look(o);
}

enum BlockKind { paragraph, heading, scene, listItem, image }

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
    this.look = const TextLook(),
    this.style = '',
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

  /// O estilo com nome do parágrafo ("Text body", "Heading 1", "Cena"): o do
  /// documento, e não o automático que a formatação direta cria.
  final String style;

  /// O índice dele nos parágrafos de `readParagraphs` (uma tabela conta um);
  /// −1 se não está lá.
  final int source;

  /// A letra e as medidas do parágrafo.
  final TextLook look;

  bool sameAs(TextBlock o) {
    if (kind != o.kind ||
        level != o.level ||
        marker != o.marker ||
        look != o.look ||
        runs.length != o.runs.length) {
      return false;
    }
    for (var i = 0; i < runs.length; i++) {
      if (!runs[i].sameAs(o.runs[i])) return false;
    }
    return true;
  }

  /// O mesmo lugar no capítulo, com outro texto.
  TextBlock withRuns(List<TextRun> runs) => TextBlock(
    kind,
    runs,
    level: level,
    align: align,
    firstLineIndent: firstLineIndent,
    inset: inset,
    marker: marker,
    style: style,
    source: source,
    look: look,
  );

  String get text => runs.map((r) => r.note == null ? r.text : '').join();
}

class ChapterText {
  const ChapterText(
    this.blocks,
    this.notes, {
    this.styles = const [],
    this.changesAt = const {},
  });
  final List<TextBlock> blocks;

  /// O parágrafo ([TextBlock.source]) em que cada marca da Revisão começa.
  final Map<String, int> changesAt;

  /// Os estilos de parágrafo com nome do documento.
  final List<NamedStyle> styles;

  /// O tamanho do texto corrido, em pontos: o que tem mais letras. É a medida
  /// de que saem as outras na tela.
  double get bodySize {
    final count = <double, int>{};
    for (final b in blocks) {
      final s = b.look.size;
      if (s != null) count[s] = (count[s] ?? 0) + b.text.length;
    }
    var best = 12.0, n = 0;
    count.forEach((s, c) {
      if (c > n) (best, n) = (s, c);
    });
    return best;
  }

  /// As famílias que o texto usa.
  Set<String> get fonts => {
    for (final b in blocks) ...[
      if (b.look.font case final f? when b.runs.any((r) => r.font == null)) f,
      for (final r in b.runs) ?r.font,
    ],
    for (final n in notes)
      for (final r in n) ?r.font,
  };

  /// O texto de cada nota de rodapé ou de fim, na ordem das chamadas.
  final List<List<TextRun>> notes;

  static const empty = ChapterText([], []);
}

/// Lê o capítulo em [path]; null se o arquivo não existe ou não se lê. É
/// trabalho para um isolate.
///
/// Com [review], o texto que a Revisão quer tirar também vem, e cada trecho diz
/// as marcas dele. Sem, o capítulo se lê com tudo aceito.
ChapterText? readChapterText(String path, {bool review = false}) {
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
      review: review,
    );
  } on FileSystemException {
    return null;
  }
}

/// Um parágrafo sendo lido.
class _Open {
  _Open(this.tag, this.style, this.look, this.level);
  final String tag;
  final String? style;
  final TextLook look;
  final int level;
  final runs = <TextRun>[];
  final spans = <TextLook>[];
  final links = <String?>[];

  void add(TextRun r) {
    if (r.text.isEmpty) return;
    if (runs.isNotEmpty && runs.last._sameLook(r)) {
      final last = runs.removeLast();
      runs.add(r.withText(last.text + r.text));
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
const minIndentCm = 0.2;

/// Lê o corpo de [contentXml] com os estilos dele e os de [stylesXml].
ChapterText parseChapterText(
  String contentXml, {
  String stylesXml = '',
  bool review = false,
}) {
  final xml = contentXml;
  final bodyTag = xml.indexOf('<office:text');
  if (bodyTag < 0) return ChapterText.empty;
  final styles = OdfStyles(stylesXml, xml);
  final scenes = sceneStyleNames(xml);
  final blocks = <TextBlock>[];
  final notes = <List<TextRun>>[];
  final open = <_Open>[];
  final lists = <_OpenList>[];
  // A Revisão: o texto de cada exclusão, as marcas abertas, e as exclusões
  // entre dois parágrafos, que vão com o de baixo.
  final gone = review ? _goneTexts(xml) : const <String, String>{};
  final inside = <String>[], between = <String>[];
  final changesAt = <String, int>{};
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
        firstLineIndent: (look.indent ?? 0) > minIndentCm,
        inset: (look.left ?? 0) > minIndentCm,
        marker: marker,
        source: frames > 0 && tables == 0 ? -1 : source,
        look: look,
        style: styles.paragraphName(p.style),
      ),
    );
  }

  void cutHere(String id) {
    final text = gone[id];
    if (text == null || text.isEmpty) return;
    open.last.add(TextRun(text, changes: [id], gone: true));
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
        font: look.font == p.look.font ? null : look.font,
        size: look.size == p.look.size ? null : look.size,
        color: look.color == p.look.color ? null : look.color,
        changes: inside.isEmpty ? const [] : List.of(inside),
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
          return ChapterText(
            blocks,
            notes,
            styles: styles.paragraphStyles,
            changesAt: changesAt,
          );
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
    final tag = xml.substring(lt + 1, empty ? gt - 1 : gt);
    final cut = tag.indexOf(_space);
    final name = cut < 0 ? tag : tag.substring(0, cut);
    if (_skipped.contains(name)) {
      if (empty) continue;
      final end = xml.indexOf('</$name>', at);
      if (end < 0) break;
      at = end + name.length + 3;
      continue;
    }
    Map<String, String> attrs() =>
        cut < 0 ? const {} : odfAttrs(tag.substring(cut));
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
        if (open.length == 1) {
          between
            ..forEach(cutHere)
            ..clear();
        }
      case 'text:span':
        if (!empty && open.isNotEmpty) {
          open.last.spans.add(styles.look('text', attrs()['text:style-name']));
        }
      case 'text:a':
        if (!empty && open.isNotEmpty) {
          final href = attrs()['xlink:href'];
          open.last.links.add(href == null ? null : odfUnescape(href));
        }
      case 'text:change' || 'text:change-start' || 'text:change-end'
          when review:
        final id = attrs()['text:change-id'] ?? '';
        if (name == 'text:change-end') {
          inside.remove(id);
          continue;
        }
        // Entre dois parágrafos, o lugar é o de baixo.
        changesAt.putIfAbsent(id, () => open.isEmpty ? source + 1 : source);
        if (name == 'text:change-start') {
          inside.add(id);
        } else {
          open.isEmpty ? between.add(id) : cutHere(id);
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
  return ChapterText(
    blocks,
    notes,
    styles: styles.paragraphStyles,
    changesAt: changesAt,
  );
}

final _space = RegExp(r'\s');

/// O texto de cada exclusão da Revisão, pelo id. Um fim de parágrafo é um `\n`.
Map<String, String> _goneTexts(String xml) {
  final out = <String, String>{};
  for (final m in _region.allMatches(xml)) {
    final at = m[2]!.indexOf('<text:deletion');
    final id = odfAttrs(m[1]!)['text:id'];
    if (at < 0 || id == null) continue;
    final info = m[2]!.indexOf('</office:change-info>', at);
    final body = m[2]!.substring(info < 0 ? at : info).replaceAll(_note, '');
    final parts = [
      for (final p in _para.allMatches(body)) odfParagraphText(p[1] ?? ''),
    ];
    out[id] = parts.join('\n');
  }
  return out;
}

final _region = RegExp(
  r'<text:changed-region\s([^>]*)>([\s\S]*?)</text:changed-region>',
);
final _note = RegExp(r'<office:annotation[\s>][\s\S]*?</office:annotation>');
final _para = RegExp(r'<text:[ph](?:\s[^>]*?)?(?:/>|>([\s\S]*?)</text:[ph]>)');
