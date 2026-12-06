// As regras das teclas da página do editor (Etapa 10), sem tela: de quem é a
// tecla quando o foco está num campo de texto.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ui/pages/editor/page_keys.dart';

bool keeps(
  LogicalKeyboardKey key, {
  bool inField = true,
  bool ctrl = false,
  bool alt = false,
}) => fieldKeepsKey(key, inTextField: inField, ctrlOrMeta: ctrl, alt: alt);

void main() {
  test('Fora de um campo de texto, nenhuma tecla é do campo', () {
    expect(keeps(LogicalKeyboardKey.keyZ, inField: false, ctrl: true), isFalse);
    expect(keeps(LogicalKeyboardKey.keyA, inField: false), isFalse);
  });

  test('Num campo, o Ctrl+Z, o Ctrl+C e as setas com Ctrl são do campo', () {
    for (final k in [
      LogicalKeyboardKey.keyZ,
      LogicalKeyboardKey.keyC,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.backspace,
    ]) {
      expect(keeps(k, ctrl: true), isTrue, reason: '$k');
    }
  });

  test('Num campo, o Ctrl+S e o Ctrl+F não são do campo: os atalhos valem', () {
    expect(keeps(LogicalKeyboardKey.keyS, ctrl: true), isFalse);
    expect(keeps(LogicalKeyboardKey.keyF, ctrl: true), isFalse);
  });

  test('Num campo, sem Ctrl, só as F-teclas e o Esc saem do campo', () {
    expect(keeps(LogicalKeyboardKey.keyA), isTrue);
    expect(keeps(LogicalKeyboardKey.enter), isTrue);
    expect(keeps(LogicalKeyboardKey.escape), isFalse);
    expect(keeps(LogicalKeyboardKey.f1), isFalse);
    expect(keeps(LogicalKeyboardKey.f12), isFalse);
  });

  test('Com o Alt, a tecla nunca é do campo', () {
    expect(keeps(LogicalKeyboardKey.keyA, alt: true), isFalse);
    expect(keeps(LogicalKeyboardKey.keyZ, ctrl: true, alt: true), isFalse);
  });

  test(
    'O Esc que sai do zen e da Leitura é só o Esc apertado (não o solto)',
    () {
      const down = KeyDownEvent(
        physicalKey: PhysicalKeyboardKey.escape,
        logicalKey: LogicalKeyboardKey.escape,
        timeStamp: Duration.zero,
      );
      const up = KeyUpEvent(
        physicalKey: PhysicalKeyboardKey.escape,
        logicalKey: LogicalKeyboardKey.escape,
        timeStamp: Duration.zero,
      );
      const other = KeyDownEvent(
        physicalKey: PhysicalKeyboardKey.keyA,
        logicalKey: LogicalKeyboardKey.keyA,
        timeStamp: Duration.zero,
      );

      expect(isEscapePress(down), isTrue);
      expect(isEscapePress(up), isFalse);
      expect(isEscapePress(other), isFalse);
    },
  );
}
