// Um capítulo com a Revisão por cima, como o telefone o mostra (D-161): o que
// já se decidiu aqui aparece feito, e o que espera, com as marcas ou sem elas.
import 'chapter_text.dart';
import 'review.dart';

/// O que se decidiu de cada marca, pelo id dela no arquivo.
typedef Decided = Map<String, ({Verdict verdict, String text})>;

/// Os [blocks] lidos com `review`, com as decisões. Sem [marks], o texto fica
/// como se tudo o que espera fosse aceito. [kinds] é o tipo de cada marca.
List<TextBlock> reviewedBlocks(
  List<TextBlock> blocks,
  Decided decided,
  Map<String, TrackedChangeKind> kinds, {
  required bool marks,
}) {
  if (blocks.every((b) => b.runs.every((r) => r.changes.isEmpty))) {
    return blocks;
  }
  final put = <String>{};
  final out = <TextBlock>[];
  for (final b in blocks) {
    final runs = <TextRun>[];
    for (final r in b.runs) {
      final now = _reviewed(r, decided, kinds, put, marks: marks);
      if (now != null) runs.add(now);
    }
    if (runs.any((r) => r.text.trim().isNotEmpty)) out.add(b.withRuns(runs));
  }
  return out;
}

TextRun? _reviewed(
  TextRun r,
  Decided decided,
  Map<String, TrackedChangeKind> kinds,
  Set<String> put, {
  required bool marks,
}) {
  if (r.changes.isEmpty) return r;
  final left = <String>[];
  var text = r.text, gone = r.gone;
  for (final id in r.changes) {
    final d = decided[id];
    if (d == null) {
      if (gone && !marks) return null;
      if (marks) left.add(id);
      continue;
    }
    final yes = d.verdict != Verdict.reject;
    switch (kinds[id]) {
      case TrackedChangeKind.delete:
        if (yes) return null;
        gone = false;
      case TrackedChangeKind.insert:
        if (!yes) return null;
        if (d.verdict == Verdict.edit) {
          if (!put.add(id)) return null;
          text = d.text;
        }
      case _:
    }
  }
  return r.withText(text, changes: left, gone: gone);
}
