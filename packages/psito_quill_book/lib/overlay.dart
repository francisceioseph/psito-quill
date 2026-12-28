// A leitura de um capítulo com o que se escreveu no telefone por cima
// (D-133). O que não mudou se lê como veio, com os links e as notas; um
// parágrafo mudado ou novo herda o lugar e a cara do que ele era, ou do estilo.
import 'chapter_text.dart';
import 'merge.dart';
import 'odf_text.dart';
import 'paragraphs.dart';

/// [file] são os parágrafos do arquivo de onde [text] saiu, e [now] os que
/// valem.
ChapterText overlayText(ChapterText text, List<Para> file, List<Para> now) {
  final (:blocks, frames: _) = blocksByPara(text, file, now);
  return ChapterText(
    [for (final b in blocks) ...b],
    text.notes,
    styles: text.styles,
  );
}

/// Para cada parágrafo de [now], os blocos que ele mostra (nenhum, se é vazio;
/// vários, se é uma tabela) e um bloco vazio com a cara dele.
({List<List<TextBlock>> blocks, List<TextBlock> frames}) blocksByPara(
  ChapterText text,
  List<Para> file,
  List<Para> now,
) {
  final (:where, :frames) = _match(text, file, now);
  final bySource = _bySource(text);
  return (
    blocks: [
      for (final (i, p) in now.indexed)
        if (where[i] >= 0 && p == file[where[i]])
          bySource[where[i]] ?? const []
        else
          [
            if (p.text.trim().isNotEmpty)
              frames[i].withRuns(runsOf(p, frames[i].look)),
          ],
    ],
    frames: frames,
  );
}

/// Para cada parágrafo de [now], um bloco vazio com a cara dele: a do lugar
/// que ele tinha no arquivo ou, se é novo ou trocou de estilo, a do estilo.
List<TextBlock> framesOf(ChapterText text, List<Para> file, List<Para> now) =>
    _match(text, file, now).frames;

Map<int, List<TextBlock>> _bySource(ChapterText text) {
  final out = <int, List<TextBlock>>{};
  // O que está numa caixa não é um parágrafo do corpo: fica com o de antes.
  var last = 0;
  for (final b in text.blocks) {
    if (b.source >= 0) last = b.source;
    (out[last] ??= []).add(b);
  }
  return out;
}

({List<int> where, List<TextBlock> frames}) _match(
  ChapterText text,
  List<Para> file,
  List<Para> now,
) {
  final where = List.filled(now.length, -1);
  final map = alignParas(file, now);
  for (var i = 0; i < file.length; i++) {
    if (map[i] >= 0) where[map[i]] = i;
  }
  // Entre dois iguais, o mesmo tanto de diferentes: são os mesmos, mexidos.
  for (var i = 0, before = -1; i < now.length;) {
    if (where[i] >= 0) {
      before = where[i++];
      continue;
    }
    var to = i;
    while (to < now.length && where[to] < 0) {
      to++;
    }
    final next = to < now.length ? where[to] : file.length;
    if (next - before - 1 == to - i) {
      for (var k = i; k < to; k++) {
        where[k] = before + 1 + k - i;
      }
    }
    i = to;
  }
  final bySource = _bySource(text);
  final styles = {for (final s in text.styles) s.name: s.look};
  final frames = <TextBlock>[];
  // O do arquivo de que os novos vêm depois.
  var above = -1;
  for (final (i, p) in now.indexed) {
    TextBlock? frame;
    if (where[i] >= 0) {
      above = i;
      if (file[where[i]].style == p.style) {
        final b = bySource[where[i]]?.where((b) => b.source >= 0).firstOrNull;
        frame = b == null ? null : _faceOf(b, styles[p.style]);
      }
    } else if (above >= 0 && now[above].style == p.style) {
      frame = heirOf(frames[above], styles[p.style]);
    }
    frames.add(
      alignedAs(
        frame ?? blockOfStyle(p.style, styles[p.style]),
        p,
        styles[p.style],
      ),
    );
  }
  return (where: where, frames: frames);
}

/// O bloco [b] vazio, com a cara dele. As marcas ficam as do estilo: as postas à
/// mão estão no texto ([ParaRun]), e tirá-las de lá tem de bastar.
TextBlock _faceOf(TextBlock b, TextLook? style) => TextBlock(
  b.kind,
  const [],
  level: b.level,
  align: b.align,
  firstLineIndent: b.firstLineIndent,
  inset: b.inset,
  marker: b.marker,
  style: b.style,
  source: b.source,
  look: b.look.markedAs(style),
);

/// A cara de um parágrafo novo depois de [above], do mesmo estilo: a dele, como
/// no Enter de um editor (D-146). As marcas são do texto, e ficam as do estilo
/// ([style]). Null se [above] não é um parágrafo comum: um título, uma
/// cena, um item de lista e uma imagem o computador também não continua.
TextBlock? heirOf(TextBlock above, TextLook? style) =>
    above.kind != BlockKind.paragraph
    ? null
    : TextBlock(
        above.kind,
        const [],
        level: above.level,
        align: above.align,
        firstLineIndent: above.firstLineIndent,
        inset: above.inset,
        style: above.style,
        look: above.look.markedAs(style),
      );

/// Os trechos de [p] com o que o estilo dele já é.
List<TextRun> runsOf(Para p, TextLook look) => [
  for (final r in p.runs)
    TextRun(
      r.text,
      bold: r.bold || (look.bold ?? false),
      italic: r.italic || (look.italic ?? false),
      underline: r.underline || (look.underline ?? false),
      strike: r.strike || (look.strike ?? false),
    ),
];

/// O bloco [b] com o alinhamento posto em [p]; [style] é a cara do estilo dele.
TextBlock alignedAs(TextBlock b, Para p, TextLook? style) {
  final want = switch (p.align) {
    null => b.look.align,
    ParaAlign.style => style?.align,
    ParaAlign.start => BlockAlign.start,
    ParaAlign.center => BlockAlign.center,
    ParaAlign.end => BlockAlign.end,
    ParaAlign.justify => BlockAlign.justify,
  };
  if (p.locked || want == b.look.align) return b;
  return TextBlock(
    b.kind,
    b.runs,
    level: b.level,
    align: want ?? BlockAlign.start,
    firstLineIndent: b.firstLineIndent,
    inset: b.inset,
    marker: b.marker,
    style: b.style,
    source: b.source,
    look: b.look.aligned(want),
  );
}

/// Um bloco vazio do estilo [style], com a cara [look].
TextBlock blockOfStyle(String style, [TextLook? look]) {
  final l = look ?? const TextLook();
  if (style == sceneStyleName) {
    return TextBlock(
      BlockKind.scene,
      const [],
      align: BlockAlign.center,
      style: style,
      look: l,
    );
  }
  final level = headingLevel(style);
  return TextBlock(
    level == null ? BlockKind.paragraph : BlockKind.heading,
    const [],
    level: level ?? 0,
    align: l.align ?? BlockAlign.start,
    firstLineIndent: (l.indent ?? 0) > minIndentCm,
    inset: (l.left ?? 0) > minIndentCm,
    style: style,
    look: l,
  );
}

/// "Heading 2" → 2; null se não é um título.
int? headingLevel(String style) {
  final m = RegExp(r'^Heading (\d)$').firstMatch(style);
  return m == null ? null : int.parse(m[1]!);
}
