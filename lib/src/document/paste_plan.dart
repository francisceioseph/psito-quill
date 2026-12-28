// A decisão do colar (C3, M1, M2, D-099): Strategy por função, pura. O que
// a área do sistema tem e o pedido (com a formatação, ou só o texto) dão o
// que vai ao motor.
import 'dart:convert';
import 'dart:ui' show Rect;

import '../kit/lok/quill_macros.dart' show basicHex;
import 'paste_merge.dart';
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

/// Os parágrafos com as marcas, no estilo do parágrafo do cursor (a macro
/// `ColarMesclado`, D-151).
class PasteMerged extends PasteAction {
  const PasteMerged(this.paragraphs);
  final List<List<MergeRun>> paragraphs;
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
    mime == 'text/html' ? sanitizePastedHtml(stripInvisible(data)) : data,
  ),
  ForeignText(:final text) => _plain(stripInvisible(normalizeNewlines(text))),
  EmptyClipboard() => const PasteNothing(),
};

/// O que colar de [content] mesclando: só o texto e as marcas. Sem texto (uma
/// imagem sozinha) não há o que mesclar, e ela entra como no Ctrl+V. O RTF não
/// é lido: null, e quem chamou pede o texto.
PasteAction? mergeActionFor(ClipboardContent content) {
  if (content is ForeignRich && content.mime != 'text/html') return null;
  final paragraphs = switch (content) {
    QuillCopy(:final html?) => mergeParagraphs(html),
    ForeignRich(:final data) => mergeParagraphs(stripInvisible(data)),
    _ => const <List<MergeRun>>[],
  };
  return paragraphs.isEmpty
      ? pasteActionFor(content, plainOnly: false)
      : PasteMerged(paragraphs);
}

/// Os parágrafos na forma que a macro lê: `|` entre eles, `;` entre os
/// campos (os quatro primeiros são do `PorTrechos`, vazios aqui), e cada
/// trecho com as marcas num dígito e o texto em hexadecimal.
String mergeOps(List<List<MergeRun>> paragraphs) => paragraphs
    .map(
      (p) => [
        ';;;',
        for (final r in p) '${r.marks.toRadixString(16)}:${basicHex(r.text)}',
      ].join(';'),
    )
    .join('|');

PasteAction _plain(String text) =>
    text.isEmpty ? const PasteNothing() : PastePlain(text);

// ------------------------------------ as opções de colar (M3, D-101) --

/// As formas de colar, na ordem da escolha.
enum PasteForm {
  /// Com a formatação de origem.
  keep,

  /// O negrito e o itálico da origem, no estilo de onde o cursor está (D-151).
  merge,

  /// Só o texto.
  text,
}

/// O último colar que ainda pode ser trocado: como entrou, onde o cursor
/// ficou depois, e a marca dele no desfazer. Nada do conteúdo: a troca lê a
/// área de novo.
class PasteUndoable {
  const PasteUndoable({
    required this.form,
    required this.canMerge,
    required this.at,
    required this.undoMark,
  });

  /// Como entrou.
  final PasteForm form;

  /// A área tem o que mesclar (um RTF, não).
  final bool canMerge;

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
