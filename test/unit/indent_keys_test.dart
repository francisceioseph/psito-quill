// O Tab, o Shift+Tab e o Backspace no começo do parágrafo (Etapa 7, M5,
// D-102): para onde vai a tecla, e o filtro barato que olha o x do cursor.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/document/indent_keys.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';

void main() {
  IndentRoute route(
    IndentKey key, {
    bool enabled = true,
    bool hasSelection = false,
    bool inTable = false,
    bool inList = false,
    bool caretAtFirstLine = true,
  }) => indentRouteFor(
    key,
    enabled: enabled,
    hasSelection: hasSelection,
    inTable: inTable,
    inList: inList,
    caretAtFirstLine: caretAtFirstLine,
  );

  test(
    'o Tab, o Shift+Tab e o Backspace no x da primeira linha vão à macro',
    () {
      for (final k in IndentKey.values) {
        expect(route(k), IndentRoute.macro, reason: k.name);
      }
    },
  );

  test('no meio do texto, com seleção, na tabela, na lista ou com a '
      'preferência desligada, vão à tecla', () {
    for (final k in IndentKey.values) {
      expect(route(k, caretAtFirstLine: false), IndentRoute.key);
      expect(route(k, hasSelection: true), IndentRoute.key);
      expect(route(k, inTable: true), IndentRoute.key);
      expect(route(k, inList: true), IndentRoute.key);
      expect(route(k, enabled: false), IndentRoute.key);
    }
  });

  group('caretAtFirstLine: o x do cursor contra o da primeira linha', () {
    // A4 com 2 cm de margem, a página a 501 (o vão); 1 cm = 566,93 twips.
    const ruler = RulerInfo(
      pageWidth: 21001,
      leftMargin: 2000,
      textWidth: 17000,
      pageOffset: 501,
    );
    double twips(double mm100) => mm100 * 1440 / 2540;

    bool at(double cursorMm100, {double left = 0, double first = 0}) =>
        caretAtFirstLine(
          cursor: Rect.fromLTWH(twips(cursorMm100), 1000, 0, 276),
          ruler: ruler,
          leftCm: left,
          firstLineCm: first,
          pxPerTwip: 1 / 15,
        );

    test('sem recuo, no começo da linha', () {
      expect(at(501 + 2000), isTrue);
      expect(at(501 + 2000 + 300), isFalse, reason: 'depois de uma letra');
    });

    test('com o recuo esquerdo de 2 cm e a primeira linha de 1 cm', () {
      expect(at(501 + 2000 + 3000, left: 2, first: 1), isTrue);
      expect(at(501 + 2000 + 2000, left: 2, first: 1), isFalse);
    });

    test('a folga é de 1 px', () {
      // 1 px = 15 twips = 26,5 mm100.
      expect(at(501 + 2000 + 20), isTrue);
      expect(at(501 + 2000 + 40), isFalse);
    });

    test('sem a régua do motor, não sabe: vai à tecla', () {
      expect(
        caretAtFirstLine(
          cursor: const Rect.fromLTWH(1418, 1000, 0, 276),
          ruler: null,
          leftCm: 0,
          firstLineCm: 0,
          pxPerTwip: 1 / 15,
        ),
        isFalse,
      );
    });
  });
}
