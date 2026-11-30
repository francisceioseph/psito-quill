// O colar (C1, D-097): de onde vem o que se cola.
//
// A área de transferência do LibreOfficeKit é de cada vista, e cada aba é um
// documento com a sua. O .uno:Paste só cola o que se copiou no próprio
// documento: numa aba nova, não colava nada e marcava o documento como
// modificado.

enum PasteRoute {
  /// O .uno:Paste: o que se copiou neste documento, com a formatação.
  engine,

  /// O que se copiou em outra aba ainda no motor: o kit passa a área dela
  /// para esta e cola (QuillKit.pasteFrom), com a formatação.
  fromDocument,

  /// O texto simples da área do sistema: o que veio de fora, ou de uma aba
  /// que já saiu do motor.
  plainText,
}

/// [fromQuill]: a área do sistema ainda tem o que o Quill copiou.
/// [copiedFrom]: o documento (no motor) onde se copiou; [current]: o da tela;
/// [loaded]: os documentos ainda no motor.
PasteRoute pasteRoute({
  required bool fromQuill,
  required int? copiedFrom,
  required int? current,
  required Iterable<int> loaded,
}) {
  if (!fromQuill || copiedFrom == null) return PasteRoute.plainText;
  if (copiedFrom == current) return PasteRoute.engine;
  return loaded.contains(copiedFrom)
      ? PasteRoute.fromDocument
      : PasteRoute.plainText;
}
