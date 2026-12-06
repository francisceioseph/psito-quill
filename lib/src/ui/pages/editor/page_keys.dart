// As regras das teclas da página do editor (Etapa 10): funções puras, testadas
// sem tela (Strategy por função). A página só as chama com o que lê do foco.
import 'package:flutter/services.dart';

/// As teclas de editar texto que o campo guarda quando tem o Ctrl.
final _fieldKeys = {
  LogicalKeyboardKey.keyA,
  LogicalKeyboardKey.keyC,
  LogicalKeyboardKey.keyV,
  LogicalKeyboardKey.keyX,
  LogicalKeyboardKey.keyZ,
  LogicalKeyboardKey.keyY,
  LogicalKeyboardKey.backspace,
  LogicalKeyboardKey.delete,
  LogicalKeyboardKey.arrowLeft,
  LogicalKeyboardKey.arrowRight,
  LogicalKeyboardKey.arrowUp,
  LogicalKeyboardKey.arrowDown,
  LogicalKeyboardKey.home,
  LogicalKeyboardKey.end,
};

/// Com o foco num campo de texto (uma nota, a busca, a sinopse), as teclas de
/// editar texto são do campo: Ctrl+Z desfaz a nota, não o capítulo (D-082). Os
/// outros atalhos (salvar, os painéis, as F-teclas) valem.
bool fieldKeepsKey(
  LogicalKeyboardKey key, {
  required bool inTextField,
  required bool ctrlOrMeta,
  required bool alt,
}) {
  if (!inTextField || alt) return false;
  if (!ctrlOrMeta) {
    // Sem Ctrl, só as F-teclas e o Esc saem do campo.
    return key != LogicalKeyboardKey.escape &&
        !(key.keyId >= LogicalKeyboardKey.f1.keyId &&
            key.keyId <= LogicalKeyboardKey.f24.keyId);
  }
  return _fieldKeys.contains(key);
}

/// O Esc apertado (não o solto): sai do zen e da Leitura.
bool isEscapePress(KeyEvent e) =>
    e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.escape;
