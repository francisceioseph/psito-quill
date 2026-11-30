// O invariante da tela (C1): o que o motor pintou numa vaga é o que o Dart
// mostra nela. Fica na integração para sempre: o teste que só conferia a
// contagem de palavras deixou passar um documento que não mostrava o texto.
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';

/// As vagas do motor com tinta, na escala da tela, que o Dart não mostra
/// (não tem a vaga, ou tem outro ladrilho nela). Regra pura.
///
/// Uma vaga sem tinta (papel em branco) não conta: mostrar ou não um
/// pedaço de papel vazio não é o defeito, e o motor pinta uma fileira de
/// margem que a tela pode não ter.
List<DebugTile> screenGaps(
  List<DebugTile> engine,
  Iterable<TilePlacement> shown,
  int scaleMilli,
) {
  final bySlot = {for (final t in shown) t.slot: t.key};
  return [
    for (final t in engine)
      if (t.ink > 0 &&
          t.key.scaleMilli == scaleMilli &&
          bySlot[t.slot] != t.key)
        t,
  ];
}

/// Falha se o motor pintou tinta numa vaga que o Dart não mostra. A
/// mensagem diz quais vagas faltam e o que o Dart tem nelas.
void expectScreenShowsEngine(
  DocumentController doc,
  QuillKit kit, {
  required int paper,
  int tolerance = 48,
}) {
  final shown = doc.tiles.toList();
  final gaps = screenGaps(
    kit.debugTiles(paper, tolerance: tolerance),
    shown,
    doc.scaleMilli,
  );
  if (gaps.isEmpty) return;
  final bySlot = {for (final t in shown) t.slot: t.key};
  fail(
    'o motor pintou ${gaps.length} vaga(s) com tinta que a tela não mostra:\n'
    '${gaps.map((g) => '  $g; o Dart tem ${bySlot[g.slot] ?? 'nada'}').join('\n')}',
  );
}

/// A tinta das vagas que o Dart mostra, contada contra [paper].
int inkOnScreen(
  DocumentController doc,
  QuillKit kit, {
  required int paper,
  int tolerance = 48,
}) {
  final bySlot = {for (final t in doc.tiles) t.slot: t.key};
  var ink = 0;
  for (final t in kit.debugTiles(paper, tolerance: tolerance)) {
    if (bySlot[t.slot] == t.key) ink += t.ink;
  }
  return ink;
}
