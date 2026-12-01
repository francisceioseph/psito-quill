// A decisão do colar (C3, M1, M2, D-099): Strategy por função, pura. O que
// a área do sistema tem e o pedido (com a formatação, ou só o texto) dão o
// que vai ao motor.
import 'dart:convert';
import 'dart:ui' show Rect;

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

// ------------------------------------ as opções de colar (M3, D-101) --

/// O último colar que ainda pode ser trocado: como entrou, onde o cursor
/// ficou depois, e a marca dele no desfazer. Nada do conteúdo: a troca lê a
/// área de novo.
class PasteUndoable {
  const PasteUndoable({
    required this.asPlain,
    required this.at,
    required this.undoMark,
  });

  /// Entrou como texto simples (a escolha oferece "Manter a formatação").
  final bool asPlain;

  /// O cursor depois do colar, em twips: a escolha aparece ao lado dele.
  final Rect at;

  /// A `dateTime` que o motor deu à ação do colar no desfazer (a sonda
  /// m3-desfazer). A troca só desfaz se o topo ainda é esta.
  final String undoMark;
}

/// A área tem as duas formas, e a escolha depois de colar faz sentido: uma
/// cópia do Quill com texto, ou um formato rico de fora. Um texto de fora e
/// a área vazia não têm o que escolher (os defeitos 3 e 4).
bool offersPasteChoice(ClipboardContent content) => switch (content) {
  QuillCopy(:final text) => text.isNotEmpty,
  ForeignRich() => true,
  ForeignText() || EmptyClipboard() => false,
};

/// A marca da ação do topo do desfazer, do `getCommandValues(".uno:Undo")`
/// (`{"actions":[{"index":"0","comment":…,"dateTime":…},…]}`, a mais nova
/// primeiro). Pela `dateTime`, e não pelo `comment`, que vem traduzido e
/// pode trazer o texto digitado. null: a lista vazia ou estragada.
String? undoTopMark(String json) {
  try {
    final actions = (jsonDecode(json) as Map)['actions'];
    if (actions is! List || actions.isEmpty) return null;
    final top = actions.first;
    return top is Map ? top['dateTime'] as String? : null;
  } on FormatException {
    return null;
  }
}
