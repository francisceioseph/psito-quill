// A leitura de um capítulo com o que se escreveu no telefone por cima
// (D-133). O que não mudou se lê como veio, com os links e as notas; um
// parágrafo mudado ou novo herda o lugar e a cara do vizinho do mesmo estilo.
import 'chapter_text.dart';
import 'merge.dart';
import 'odf_text.dart';
import 'paragraphs.dart';

/// [file] são os parágrafos do arquivo de onde [text] saiu, e [now] os que
/// valem.
ChapterText overlayText(ChapterText text, List<Para> file, List<Para> now) {
  final where = List.filled(now.length, -1);
  final map = alignParas(file, now);
  for (var i = 0; i < file.length; i++) {
    if (map[i] >= 0) where[map[i]] = i;
  }
  final bySource = <int, List<TextBlock>>{}, byStyle = <String, TextBlock>{};
  for (final b in text.blocks) {
    if (b.source < 0) continue;
    (bySource[b.source] ??= []).add(b);
    if (b.source < file.length && !file[b.source].locked) {
      byStyle.putIfAbsent(file[b.source].style, () => b);
    }
  }
  return ChapterText([
    for (final (i, p) in now.indexed)
      if (where[i] >= 0)
        ...?bySource[where[i]]
      else if (p.text.trim().isNotEmpty)
        (byStyle[p.style] ?? blockOfStyle(p.style)).withRuns([
          for (final r in p.runs)
            TextRun(r.text, bold: r.bold, italic: r.italic),
        ]),
  ], text.notes);
}

/// A cara de um estilo que o capítulo ainda não usa.
TextBlock blockOfStyle(String style) {
  if (style == sceneStyleName) {
    return const TextBlock(BlockKind.scene, [], align: BlockAlign.center);
  }
  final level = headingLevel(style);
  return level == null
      ? const TextBlock(BlockKind.paragraph, [])
      : TextBlock(BlockKind.heading, const [], level: level);
}

/// "Heading 2" → 2; null se não é um título.
int? headingLevel(String style) {
  final m = RegExp(r'^Heading (\d)$').firstMatch(style);
  return m == null ? null : int.parse(m[1]!);
}
