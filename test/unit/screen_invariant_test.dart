// O invariante da tela (C1): o que o motor pintou numa vaga, com tinta, é o
// que o Dart mostra nela. O ajudante mora na integração; aqui ele é provado
// com o kit falso.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/kit/fake/fake_quill_kit.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';

import '../../integration_test/support/screen_invariant.dart';

void main() {
  late FakeQuillKit kit;
  late DocumentController doc;

  setUp(() {
    kit = FakeQuillKit();
    doc = DocumentController(kit)..start();
    doc.open('');
    // Uma área de 2 × 2 ladrilhos: o kit falso põe as vagas 0 a 3.
    doc.setViewport(const Rect.fromLTWH(0, 0, 7000, 7000), 1000);
  });
  tearDown(() => doc.dispose());

  test('acusa quando o Dart não tem uma vaga com tinta', () {
    final shown = doc.tiles.first;
    kit.debugTilesResult = [
      DebugTile(shown.slot, shown.key, 300),
      // Uma vaga que o motor pintou e o Dart nunca soube.
      const DebugTile(40, TileKey(0, 5, 1000), 120),
    ];
    final gaps = screenGaps(
      kit.debugTiles(0xFFFFFF),
      doc.tiles,
      doc.scaleMilli,
    );
    expect(gaps.single.slot, 40);
    expect(
      () => expectScreenShowsEngine(doc, kit, paper: 0xFFFFFF),
      throwsA(
        isA<TestFailure>().having(
          (f) => f.message,
          'mensagem',
          contains('vaga 40'),
        ),
      ),
    );
  });

  test('acusa quando o Dart mostra outro ladrilho na vaga', () {
    final shown = doc.tiles.first;
    kit.debugTilesResult = [
      DebugTile(shown.slot, const TileKey(9, 9, 1000), 50),
    ];
    expect(
      screenGaps(kit.debugTiles(0xFFFFFF), doc.tiles, doc.scaleMilli),
      hasLength(1),
    );
  });

  test('passa quando o Dart tem cada vaga com tinta, e soma a tinta', () {
    final shown = doc.tiles.toList();
    kit.debugTilesResult = [
      DebugTile(shown[0].slot, shown[0].key, 300),
      DebugTile(shown[1].slot, shown[1].key, 25),
      // Sem tinta (papel em branco) e de outra escala: não contam.
      const DebugTile(50, TileKey(0, 7, 1000), 0),
      const DebugTile(51, TileKey(0, 0, 2000), 99),
    ];
    expectScreenShowsEngine(doc, kit, paper: 0xFFFFFF);
    expect(inkOnScreen(doc, kit, paper: 0xFFFFFF), 325);
  });
}
