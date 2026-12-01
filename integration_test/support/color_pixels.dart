// Os pixels de uma cor nas vagas que o Dart mostra (M7), pelo mesmo
// pqk_debug_tiles do invariante da tela (D-097), sem API nova: o countInk
// conta os pixels opacos que se afastam de uma cor. Com a tolerância -1,
// conta todos os opacos; contra a própria cor, os que não são dela. A
// diferença são os pixels perto da cor. Sem captura de tela.
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';

int colorOnScreen(
  DocumentController doc,
  QuillKit kit,
  int rgb, {
  int tolerance = 40,
}) {
  final shown = {for (final t in doc.tiles) t.slot: t.key};
  int sum(List<DebugTile> tiles) =>
      tiles.where((t) => shown[t.slot] == t.key).fold(0, (s, t) => s + t.ink);
  final opaque = sum(kit.debugTiles(0, tolerance: -1));
  final notColor = sum(kit.debugTiles(rgb, tolerance: tolerance));
  return opaque - notColor;
}

/// A tinta de cada ladrilho que o Dart mostra (a chave do ladrilho e a
/// tinta), para comparar o antes e o depois de um repaintAll (M6).
Map<TileKey, int> inkByTile(
  DocumentController doc,
  QuillKit kit, {
  required int paper,
}) {
  final shown = {for (final t in doc.tiles) t.slot: t.key};
  return {
    for (final t in kit.debugTiles(paper))
      if (shown[t.slot] == t.key) t.key: t.ink,
  };
}
