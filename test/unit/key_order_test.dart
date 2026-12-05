import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/kit/lok/key_order.dart';
import 'package:psito_quill/src/kit/lok/vcl_keys.dart';

void main() {
  late KeyOrder order;
  setUp(() => order = KeyOrder());
  bool letter() => order.beforeKey(charCode: 0x61, keyCode: 0);
  bool key(int char, int code) =>
      order.beforeKey(charCode: char, keyCode: code);

  test('letras seguidas nunca esperam', () {
    expect([letter(), letter(), key(32, VclKey.space)], [false, false, false]);
  });

  test('só a primeira letra depois dos Backspaces espera', () {
    expect(key(8, VclKey.backspace), isFalse);
    expect(key(8, VclKey.backspace), isFalse);
    expect(letter(), isTrue);
    expect(letter(), isFalse);
  });

  test('vale para as setas, o Delete e os modificadores', () {
    for (final (c, k) in [
      (0, VclKey.left),
      (127, VclKey.delete),
      (0, VclKey.left | VclKey.mod1 | VclKey.shift),
      (13, VclKey.enter | VclKey.shift),
    ]) {
      expect(key(c, k), isFalse);
      expect(letter(), isTrue);
    }
  });

  test('o Enter depois de um Backspace espera, e depois de uma letra não', () {
    expect(key(13, VclKey.enter), isFalse);
    key(8, VclKey.backspace);
    expect(key(13, VclKey.enter), isTrue);
    expect(letter(), isFalse);
  });

  test('o texto do IME e o mouse esperam uma vez', () {
    key(0, VclKey.right);
    expect(order.beforeInput(), isTrue);
    expect(order.beforeInput(), isFalse);
  });
}
