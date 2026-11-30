// O colar (C1): de onde vem o que se cola. A área de transferência do LOK é
// de cada documento, e o .uno:Paste só cola o que se copiou no próprio.
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/document/paste_route.dart';

void main() {
  test('o que veio de fora do Quill cola como texto', () {
    expect(
      pasteRoute(fromQuill: false, copiedFrom: 1, current: 1, loaded: [1]),
      PasteRoute.plainText,
    );
  });

  test('copiado no mesmo documento: o colar do motor, com a formatação', () {
    expect(
      pasteRoute(fromQuill: true, copiedFrom: 1, current: 1, loaded: [1, 2]),
      PasteRoute.engine,
    );
  });

  test('copiado em outra aba ainda no motor: passa a área dela', () {
    expect(
      pasteRoute(fromQuill: true, copiedFrom: 1, current: 2, loaded: [1, 2]),
      PasteRoute.fromDocument,
    );
  });

  test('a aba de origem saiu do motor (fechada, ou o limite): o texto', () {
    expect(
      pasteRoute(fromQuill: true, copiedFrom: 1, current: 2, loaded: [2]),
      PasteRoute.plainText,
    );
    expect(
      pasteRoute(fromQuill: true, copiedFrom: null, current: 2, loaded: [2]),
      PasteRoute.plainText,
    );
  });
}
