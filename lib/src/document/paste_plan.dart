// A decisão do colar (C3, M1, M2, D-099): Strategy por função, pura. O que
// a área do sistema tem e o pedido (com a formatação, ou só o texto) dão o
// que vai ao motor.
import 'paste_text.dart';
import 'system_clipboard.dart';

/// O que o controlador manda ao motor ao colar.
sealed class PasteAction {
  const PasteAction();
}

/// A seleção que o Quill guardou ao copiar (a macro `Colar`, D-098), em
/// qualquer aba, com os estilos.
class PasteQuillCopy extends PasteAction {
  const PasteQuillCopy();
}

/// Um formato rico de fora, já limpo, pelo `paste` do motor.
class PasteRich extends PasteAction {
  const PasteRich(this.mime, this.data);
  final String mime;
  final String data;
}

/// Texto simples, no estilo do parágrafo do cursor.
class PastePlain extends PasteAction {
  const PastePlain(this.text);
  final String text;
}

class PasteNothing extends PasteAction {
  const PasteNothing();
}

/// O que colar de [content]. Com [plainOnly] (o Ctrl+Shift+V), só o texto:
/// a cópia do Quill vira o texto dela, e um formato rico (que não deveria
/// chegar, porque o colar só o texto pede o texto) não cola.
PasteAction pasteActionFor(
  ClipboardContent content, {
  required bool plainOnly,
}) => switch (content) {
  QuillCopy() when !plainOnly => const PasteQuillCopy(),
  QuillCopy(:final text) => _plain(text),
  ForeignRich() when plainOnly => const PasteNothing(),
  ForeignRich(:final mime, :final data) => PasteRich(
    mime,
    mime == 'text/html' ? sanitizePastedHtml(data) : data,
  ),
  ForeignText(:final text) => _plain(normalizeNewlines(text)),
  EmptyClipboard() => const PasteNothing(),
};

PasteAction _plain(String text) =>
    text.isEmpty ? const PasteNothing() : PastePlain(text);
