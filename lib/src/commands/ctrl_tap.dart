// O Ctrl sozinho (M3, D-101): apertar e soltar o Ctrl sem outra tecla no
// meio, como no Word, abre as opções de colar. É uma regra sobre a sequência
// de eventos de tecla, sem relógio e sem a interface: o DocumentView passa
// cada evento, e um clique com o Ctrl apertado chama o [interrupt].
import 'package:flutter/services.dart';

bool _isCtrl(LogicalKeyboardKey k) =>
    k == LogicalKeyboardKey.controlLeft ||
    k == LogicalKeyboardKey.controlRight ||
    k == LogicalKeyboardKey.control;

class CtrlTap {
  /// O Ctrl desceu sem nada antes, e nada mais desceu desde então.
  bool _armed = false;

  /// As teclas que estão apertadas agora (além do Ctrl): uma tecla que já
  /// estava descida (Shift+Ctrl) também estraga o toque.
  final _down = <PhysicalKeyboardKey>{};

  /// true quando este evento fecha um toque do Ctrl sozinho: o Ctrl subiu, e
  /// nada mais desceu desde que ele desceu.
  bool feed(KeyEvent event) {
    final ctrl = _isCtrl(event.logicalKey);
    switch (event) {
      case KeyDownEvent():
        if (ctrl) {
          _armed = _down.isEmpty;
        } else {
          _down.add(event.physicalKey);
          _armed = false;
        }
        return false;
      case KeyRepeatEvent():
        // Segurar o Ctrl repete o evento dele: ainda é o mesmo toque.
        if (!ctrl) _armed = false;
        return false;
      case KeyUpEvent():
        if (!ctrl) {
          _down.remove(event.physicalKey);
          return false;
        }
        final tapped = _armed;
        _armed = false;
        return tapped;
    }
    return false;
  }

  /// Algo que não é tecla (um clique) aconteceu com o Ctrl apertado: o
  /// Ctrl+clique não é um toque.
  void interrupt() => _armed = false;
}
