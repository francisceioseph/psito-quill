// O Ctrl sozinho (M3, D-101): apertar e soltar o Ctrl sem outra tecla no
// meio abre as opções de colar, como no Word. Um Ctrl que fez parte de um
// atalho (Ctrl+C, Ctrl+Z) ou de um Ctrl+clique não abre.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/commands/ctrl_tap.dart';

const _ts = Duration.zero;
KeyDownEvent _down(LogicalKeyboardKey k, PhysicalKeyboardKey p) =>
    KeyDownEvent(logicalKey: k, physicalKey: p, timeStamp: _ts);
KeyUpEvent _up(LogicalKeyboardKey k, PhysicalKeyboardKey p) =>
    KeyUpEvent(logicalKey: k, physicalKey: p, timeStamp: _ts);

final ctrlDown = _down(
  LogicalKeyboardKey.controlLeft,
  PhysicalKeyboardKey.controlLeft,
);
final ctrlUp = _up(
  LogicalKeyboardKey.controlLeft,
  PhysicalKeyboardKey.controlLeft,
);
final rightCtrlDown = _down(
  LogicalKeyboardKey.controlRight,
  PhysicalKeyboardKey.controlRight,
);
final rightCtrlUp = _up(
  LogicalKeyboardKey.controlRight,
  PhysicalKeyboardKey.controlRight,
);
final cDown = _down(LogicalKeyboardKey.keyC, PhysicalKeyboardKey.keyC);
final cUp = _up(LogicalKeyboardKey.keyC, PhysicalKeyboardKey.keyC);
final zDown = _down(LogicalKeyboardKey.keyZ, PhysicalKeyboardKey.keyZ);
final zUp = _up(LogicalKeyboardKey.keyZ, PhysicalKeyboardKey.keyZ);
const ctrlRepeat = KeyRepeatEvent(
  logicalKey: LogicalKeyboardKey.controlLeft,
  physicalKey: PhysicalKeyboardKey.controlLeft,
  timeStamp: _ts,
);

/// Os resultados de cada evento, em ordem.
List<bool> feedAll(CtrlTap tap, List<KeyEvent> events) => [
  for (final e in events) tap.feed(e),
];

void main() {
  test('Dado o Ctrl apertado e solto sozinho, então é um toque', () {
    expect(feedAll(CtrlTap(), [ctrlDown, ctrlUp]), [false, true]);
  });

  test('Dado o Ctrl da direita sozinho, então também é um toque', () {
    expect(feedAll(CtrlTap(), [rightCtrlDown, rightCtrlUp]), [false, true]);
  });

  test('Dado o Ctrl segurado (com repetição), então ainda é um toque', () {
    expect(feedAll(CtrlTap(), [ctrlDown, ctrlRepeat, ctrlUp]), [
      false,
      false,
      true,
    ]);
  });

  test('Dado Ctrl+C (o Ctrl com outra tecla), então a escolha não abre', () {
    expect(
      feedAll(CtrlTap(), [ctrlDown, cDown, cUp, ctrlUp]),
      everyElement(false),
    );
  });

  test('Dado Ctrl+Z com o Z solto depois do Ctrl, então não abre', () {
    expect(
      feedAll(CtrlTap(), [ctrlDown, zDown, ctrlUp, zUp]),
      everyElement(false),
    );
  });

  test('Dado um Ctrl+clique, então a escolha não abre', () {
    final tap = CtrlTap();
    expect(tap.feed(ctrlDown), isFalse);
    tap.interrupt();
    expect(tap.feed(ctrlUp), isFalse);
  });

  test('Dado um atalho, então o próximo Ctrl sozinho volta a ser um '
      'toque', () {
    final tap = CtrlTap();
    feedAll(tap, [ctrlDown, cDown, cUp, ctrlUp]);
    expect(feedAll(tap, [ctrlDown, ctrlUp]), [false, true]);
  });

  test('Dado uma tecla apertada antes do Ctrl (Shift+Ctrl), então não '
      'abre', () {
    final shiftDown = _down(
      LogicalKeyboardKey.shiftLeft,
      PhysicalKeyboardKey.shiftLeft,
    );
    final shiftUp = _up(
      LogicalKeyboardKey.shiftLeft,
      PhysicalKeyboardKey.shiftLeft,
    );
    expect(
      feedAll(CtrlTap(), [shiftDown, ctrlDown, ctrlUp, shiftUp]),
      everyElement(false),
    );
  });

  test('Dado uma tecla sem o Ctrl, então nada', () {
    expect(feedAll(CtrlTap(), [cDown, cUp]), everyElement(false));
  });
}
