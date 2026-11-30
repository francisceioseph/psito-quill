// A área do sistema na memória, para as integrações que copiam e colam sem
// tocar a área de quem roda os testes (D-099). O copiar pede ao motor o
// texto da seleção, na mesma fila da macro Copiar, como o plugin leria:
// [text] é o que foi copiado, e o colar cola a guardada pela macro Colar.
import 'dart:async';

import 'package:psito_quill/src/document/system_clipboard.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';

class EngineMemoryClipboard extends MemoryClipboard {
  EngineMemoryClipboard(this.kit) {
    _sub = kit.events.listen((e) {
      if (e is! TextSelectionContent || _asked == 0) return;
      _asked--;
      text = e.text;
      content = QuillCopy(e.text);
    });
  }

  final QuillKit kit;
  late final StreamSubscription<KitEvent> _sub;
  int _asked = 0;

  /// O texto da última cópia, quando o motor responde; null antes.
  String? text;

  @override
  void copySelection() {
    _asked++;
    kit.requestTextSelection();
  }

  @override
  void dispose() => unawaited(_sub.cancel());
}
