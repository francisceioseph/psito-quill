// Ler o texto de um ODT (o `content.xml`) ou de um ODT plano: os parágrafos,
// as palavras, as cenas, os marcadores e os comentários abertos.
//
// Por expressões regulares, só do que o Quill usa: o arquivo vem sempre do
// LibreOffice, com o mesmo formato. É a parte da leitura que não sabe do motor
// nem do Flutter (D-127): o desktop e o telefone leem com as mesmas regras. Os
// estilos, a página e a busca ficam no `fodt.dart` do app.

// ------------------------------------------------ as marcas e o texto --

final _attr = RegExp(r'([\w:-]+)="([^"]*)"');

/// Uma marca qualquer do XML.
final odfTag = RegExp(r'<[^>]+>');

/// Os atributos de uma marca (o que vem depois do nome dela).
Map<String, String> odfAttrs(String s) => {
  for (final m in _attr.allMatches(s)) m[1]!: m[2]!,
};

/// "Heading_20_1" → "Heading 1" (o ODF escreve os caracteres especiais como
/// `_XX_`, em hexadecimal).
String decodeStyleName(String name) => name.replaceAllMapped(
  RegExp(r'_([0-9a-fA-F]{2})_'),
  (m) => String.fromCharCode(int.parse(m[1]!, radix: 16)),
);

/// Os cinco caracteres que o XML escapa.
String odfUnescape(String s) => s
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&amp;', '&');

final _note = RegExp(r'<text:note\b[\s\S]*?</text:note>');

/// O texto sem as notas de rodapé: elas não são do parágrafo que as chama.
String odfWithoutNotes(String inner) => inner.replaceAll(_note, '');

/// Quantas vezes [key] aparece em [text], sem sobrepor.
int countOccurrences(String text, String key) {
  var n = 0;
  for (
    var i = text.indexOf(key);
    i >= 0;
    i = text.indexOf(key, i + key.length)
  ) {
    n++;
  }
  return n;
}

/// Os blocos do corpo, na ordem: uma quebra de página (1), um parágrafo ou
/// título com o miolo (a marca em 2, os atributos em 3, o miolo em 4) ou um
/// vazio (5 e 6).
final odfBlocks = RegExp(
  r'(<text:soft-page-break\s*/>)|<text:(p|h)(\s[^>]*)?>([\s\S]*?)</text:\2>|<text:(p|h)(\s[^>]*)?/>',
);
final _spaces = RegExp(r'<text:s(\s+text:c="(\d+)")?\s*/>');
final _breakLike = RegExp(r'<text:(tab|line-break)\s*/>');

/// O texto de um parágrafo do ODT plano, sem as marcas.
String odfParagraphText(String inner) => odfUnescape(
  inner
      .replaceAllMapped(_spaces, (m) => ' ' * int.parse(m[2] ?? '1'))
      .replaceAll(_breakLike, ' ')
      .replaceAll(odfTag, ''),
);

/// O texto de cada parágrafo e título do corpo de [xml] (um `content.xml`
/// ou um ODT plano), sem as marcas: o "Neste capítulo", o "Aparece em" e a
/// busca nas notas (Etapa 13).
Iterable<String> odfBodyTexts(String xml) sync* {
  final bodyStart = xml.indexOf('<office:text');
  for (final m in odfBlocks.allMatches(xml, bodyStart < 0 ? 0 : bodyStart)) {
    final inner = m[4];
    if (inner != null) yield odfParagraphText(inner);
  }
}

// ---------------------------------------------------------- as palavras --

final _wordBreaks = RegExp(
  r'</text:(p|h)>|<text:(tab|line-break)\s*/>|<text:s(\s[^>]*)?/>',
);

/// As palavras de um trecho do corpo (ODT ou ODT plano). Os fins de
/// parágrafo, as tabulações e os espaços do ODF separam palavras; as outras
/// marcas (negrito, um link) não, para "pa<span>la</span>vra" ser uma só.
///
/// A regra é a do LibreOffice (sondada no motor, `wordCountRule` 2): o
/// travessão e a meia-risca (— e –) também separam, como os "separadores
/// adicionais" de fábrica dele, então um travessão de diálogo sozinho não é
/// palavra e "um—dois" são duas. A outra pontuação solta (`*`, `-`, `...`)
/// conta, e o hífen, o apóstrofo, as reticências, a barra e os dois-pontos
/// dentro da palavra não separam. O cabeçalho e o rodapé do estilo de página
/// o LibreOffice conta uma vez, e aqui ficam de fora (é a prosa do capítulo).
int odfWordCount(String bodyXml) => textWordCount(
  odfUnescape(bodyXml.replaceAll(_wordBreaks, ' ').replaceAll(odfTag, '')),
);

/// O mesmo, de um texto já sem as marcas.
int textWordCount(String text) {
  var words = 0;
  var inWord = false;
  for (final c in text.runes) {
    final space =
        c == 0x20 ||
        c == 0x0A ||
        c == 0x0D ||
        c == 0x09 ||
        c == 0xA0 ||
        c == 0x2014 || // —
        c == 0x2013; // –
    if (!space && !inWord) words++;
    inWord = !space;
  }
  return words;
}

// ------------------------------------------------ as cenas (D-079) --
// Um separador de cena é um parágrafo no estilo "Cena" (ou num automático
// filho dele, como o LibreOffice grava a formatação direta). Serve para a
// cópia (FODT) e para o `content.xml` de um capítulo fechado.

/// O nome do estilo de parágrafo do separador de cena, no documento.
const sceneStyleName = 'Cena';

/// O que o importador e o "Converter os separadores" reconhecem como
/// separador de cena: só asteriscos, cerquilhas ou o asterismo, com espaços
/// ("* * *", "***", "#", "⁂").
bool isSceneSeparatorText(String text) {
  final t = text.trim();
  return t.isNotEmpty &&
      t.length <= 16 &&
      RegExp(r'^[*#⁂](\s*[*#⁂])*$').hasMatch(t);
}

final _paragraphStyleDecl = RegExp(r'<style:style\s([^>]*?)/?>');

/// Os nomes (como o XML grava) dos estilos de parágrafo que são de cena: o
/// "Cena" e os automáticos filhos dele. O "Cena" conta mesmo sem estar
/// declarado: no `content.xml` de um ODT, os estilos com nome ficam no
/// `styles.xml`, e só os automáticos vêm junto.
Set<String> sceneStyleNames(String xml) => _sceneStyles(xml);

Set<String> _sceneStyles(String xml) {
  final out = <String>{sceneStyleName};
  for (final m in _paragraphStyleDecl.allMatches(xml)) {
    final a = odfAttrs(m[1]!);
    if (a['style:family'] != 'paragraph') continue;
    final name = a['style:name'];
    if (name == null) continue;
    final display = a['style:display-name'] ?? decodeStyleName(name);
    final parent = a['style:parent-style-name'];
    if (display == sceneStyleName ||
        (parent != null && decodeStyleName(parent) == sceneStyleName)) {
      out.add(name);
    }
  }
  return out;
}

final _styleNameAttr = RegExp(r'text:style-name="([^"]*)"');

/// O tamanho máximo do rótulo de uma cena.
const sceneLabelLength = 80;

/// As cenas do corpo de [xml]. Sem nenhum separador, nenhuma. A cena antes
/// do primeiro separador entra se tiver texto.
List<SceneEntry> odfScenes(String xml) {
  // Sem o nome em lugar nenhum, não há cena: nada é lido (a cópia de um
  // documento sem cenas não paga nada, D-079).
  if (!xml.contains('"$sceneStyleName"')) return const [];
  final styles = _sceneStyles(xml);
  final bodyStart = xml.indexOf('<office:text');
  if (bodyStart < 0) return const [];
  final body = odfWithoutNotes(xml.substring(bodyStart));
  bool isSeparator(RegExpMatch m, String text) {
    if ((m[2] ?? m[5]) != 'p' || text.isEmpty) return false;
    final style = _styleNameAttr.firstMatch(m[3] ?? m[6] ?? '')?[1];
    // Um separador vazio não tem como ser achado pela busca: não conta.
    return style != null && styles.contains(style);
  }

  // Primeira passada: os textos dos separadores (as chaves da busca, poucas).
  final keys = <String>{};
  for (final m in odfBlocks.allMatches(body)) {
    if (m[1] != null) continue;
    final text = odfParagraphText(m[4] ?? '').trim();
    if (isSeparator(m, text)) keys.add(text);
  }
  if (keys.isEmpty) return const [];

  // Segunda: as cenas, com as ocorrências de cada chave contadas no caminho,
  // sem guardar o texto dos parágrafos.
  final seen = {for (final k in keys) k: 0};
  final scenes = <SceneEntry>[];
  String? key;
  var occurrence = 0;
  var label = '';
  var started = false;
  void flush() {
    if (started || label.isNotEmpty) {
      scenes.add(
        SceneEntry(label: label, searchKey: key, occurrence: occurrence),
      );
    }
  }

  for (final m in odfBlocks.allMatches(body)) {
    if (m[1] != null) continue;
    // Como está no parágrafo (a chave da busca) e com os espaços juntados
    // (o rótulo).
    final text = odfParagraphText(m[4] ?? '').trim();
    if (isSeparator(m, text)) {
      flush();
      started = true;
      key = text;
      occurrence = seen[text]!;
      label = '';
    } else if (label.isEmpty && (m[2] ?? m[5]) == 'p' && text.isNotEmpty) {
      final t = text.replaceAll(RegExp(r'\s+'), ' ');
      label = t.length <= sceneLabelLength
          ? t
          : '${t.substring(0, sceneLabelLength).trimRight()}…';
    }
    for (final k in keys) {
      seen[k] = seen[k]! + countOccurrences(text, k);
    }
  }
  flush();
  return scenes;
}

/// Quantos separadores ("* * *", "#") ainda não estão no estilo "Cena".
int odfLooseSeparators(String xml) {
  final styles = _sceneStyles(xml);
  final bodyStart = xml.indexOf('<office:text');
  if (bodyStart < 0) return 0;
  var n = 0;
  for (final m in odfBlocks.allMatches(
    odfWithoutNotes(xml.substring(bodyStart)),
  )) {
    if (m[2] != 'p') continue;
    final style = _styleNameAttr.firstMatch(m[3] ?? '')?[1];
    if (style != null && styles.contains(style)) continue;
    if (isSceneSeparatorText(odfParagraphText(m[4] ?? ''))) n++;
  }
  return n;
}

/// Uma cena do capítulo (Fase 3, Etapa 5, D-079): o trecho entre dois
/// separadores (os parágrafos no estilo "Cena").
class SceneEntry {
  const SceneEntry({required this.label, this.searchKey, this.occurrence = 0});

  /// O começo do primeiro parágrafo de texto da cena (para o fichário).
  final String label;

  /// O texto do separador que abre a cena, para o salto pela busca (como o
  /// da Estrutura, D-072). null: a cena antes do primeiro separador, que
  /// começa no começo do documento.
  final String? searchKey;

  /// Quantas vezes o [searchKey] aparece no texto antes do separador.
  final int occurrence;

  @override
  bool operator ==(Object other) =>
      other is SceneEntry &&
      other.label == label &&
      other.searchKey == searchKey &&
      other.occurrence == occurrence;

  @override
  int get hashCode => Object.hash(label, searchKey, occurrence);
}

// ------------------------------------------ os marcadores e os comentários --

final _bookmark = RegExp(
  r'<text:bookmark(?:-start)?\s[^>]*?text:name="([^"]*)"',
);

/// Os marcadores da pessoa no corpo [body], na ordem do texto: sem os
/// escondidos (os que começam por `_`: os de título, o `_GoBack` do Word).
List<String> odfBookmarks(String body) {
  final out = <String>{};
  for (final m in _bookmark.allMatches(body)) {
    final name = odfUnescape(m[1]!);
    if (!name.startsWith('_')) out.add(name);
  }
  return out.toList();
}

/// Quantos comentários abertos (não resolvidos, sem contar as respostas) há
/// no `content.xml` de um capítulo fechado: os `office:annotation` sem
/// `loext:parent-name` e sem `loext:resolved="true"`.
int openCommentsInContent(String contentXml) {
  var n = 0;
  for (final m in _annotation.allMatches(contentXml)) {
    final tag = m[0]!;
    if (tag.contains('loext:parent-name=')) continue;
    if (tag.contains('loext:resolved="true"')) continue;
    n++;
  }
  return n;
}

final _annotation = RegExp(r'<office:annotation(?=[\s>/])[^>]*>');
