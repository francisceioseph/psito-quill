// A seleção semeia a busca (M4, emenda ao D-050): a regra do que entra no
// campo (findSeedFrom) e o pedido da seleção ao motor (selectedText).
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/document/search.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';

import '../support/harness.dart';

void main() {
  group('findSeedFrom', () {
    test('"Ana" dá "Ana"', () => expect(findSeedFrom('Ana'), 'Ana'));
    test('"  Ana  " dá "Ana"', () => expect(findSeedFrom('  Ana  '), 'Ana'));
    test('duas linhas dão null', () {
      expect(findSeedFrom('Ana\nBia'), isNull);
      expect(findSeedFrom('Ana\rBia'), isNull);
      expect(findSeedFrom('Ana Bia'), isNull);
    });
    test('201 caracteres dão null', () {
      expect(findSeedFrom('a' * 200), 'a' * 200);
      expect(findSeedFrom('a' * 201), isNull);
    });
    test('vazio dá null', () {
      expect(findSeedFrom(''), isNull);
      expect(findSeedFrom('   '), isNull);
      expect(findSeedFrom(null), isNull);
    });
  });

  group('DocumentController.selectedText', () {
    late Harness h;
    setUp(() async {
      h = Harness();
      await h.workspace.openPath(h.file('cap.odt'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    tearDown(() => h.dispose());

    void select() {
      h.kit.emit(const SelectionChanged([Rect.fromLTWH(0, 0, 100, 20)]));
    }

    test('sem seleção, null sem ir ao kit', () async {
      h.kit.selectedText = 'Ana';
      expect(await h.doc.selectedText(), isNull);
      expect(h.kit.textSelectionRequests, 0);
    });

    test('com seleção, o texto do kit', () async {
      select();
      h.kit.selectedText = 'Ana';
      expect(await h.doc.selectedText(), 'Ana');
      expect(h.kit.textSelectionRequests, 1);
    });

    test('duas perguntas seguidas recebem cada uma a sua, em ordem', () async {
      select();
      h.kit.holdTextSelection = true;
      h.kit.selectedText = 'Ana';
      final first = h.doc.selectedText();
      h.kit.selectedText = 'Bia';
      final second = h.doc.selectedText();
      h.kit.releaseTextSelection();
      expect(await first, 'Ana');
      expect(await second, 'Bia');
    });

    test('o documento fecha com um pedido sem resposta: null, e o pedido do '
        'próximo documento recebe a sua', () async {
      select();
      h.kit.holdTextSelection = true;
      final lost = h.doc.selectedText();
      // O motor sem documento não responde: a resposta segurada some.
      await h.workspace.closeTab();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(await lost, isNull);
      h.kit
        ..holdTextSelection = false
        ..selectedText = 'Dora';
      await h.workspace.openPath(h.file('outro.odt'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      select();
      expect(await h.doc.selectedText(), 'Dora');
    });

    test('sem resposta, null em 1 s', () async {
      select();
      h.kit.holdTextSelection = true;
      final watch = Stopwatch()..start();
      expect(await h.doc.selectedText(), isNull);
      expect(watch.elapsedMilliseconds, lessThan(1500));
      // A resposta atrasada não vai para a próxima pergunta.
      h.kit.selectedText = 'Caio';
      h.kit.holdTextSelection = false;
      h.kit.releaseTextSelection();
      expect(await h.doc.selectedText(), 'Caio');
    });
  });
}
