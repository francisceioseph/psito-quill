// A ordem das teclas no motor (D-103).
//
// Para o LibreOffice, Backspace, Delete, setas e afins são atalhos
// (`.uno:SwBackspace`, `.uno:GoLeft`...): a tecla sai da fila do motor e o
// comando dela entra no fim da mesma fila. As letras e o Enter agem na hora.
// Com o motor ocupado (a cópia automática, uma página grande), as teclas se
// acumulam e as letras passam à frente dos Backspaces.
import 'vcl_keys.dart';

/// Diz quando esvaziar a fila do motor antes da próxima entrada: só na
/// passagem de uma tecla de comando para uma que age na hora. Entre letras, e
/// entre teclas de comando, a fila já mantém a ordem, e nada se espera.
class KeyOrder {
  bool _pending = false;

  /// Uma tecla apertada. true: espere a fila antes de mandá-la.
  bool beforeKey({required int charCode, required int keyCode}) {
    if (!_isCommand(charCode, keyCode)) return beforeInput();
    _pending = true;
    return false;
  }

  /// Um texto ou o mouse, que agem na hora.
  bool beforeInput() {
    final wait = _pending;
    _pending = false;
    return wait;
  }

  /// O Enter sozinho não é atalho. Na dúvida (o Tab, o Ctrl+letra), conta
  /// como comando: o custo é uma espera a mais.
  static bool _isCommand(int charCode, int keyCode) {
    if (keyCode == VclKey.enter) return false;
    return charCode < 0x20 || charCode == 0x7f;
  }
}
