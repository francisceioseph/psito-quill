// A leitura da cópia temporária em ODT plano (D-044): as propriedades dos
// estilos, as fontes declaradas e os títulos (a Estrutura da Etapa 5).
//
// Um leitor pequeno, por expressões regulares, só do que o Quill usa: o
// arquivo vem sempre do próprio LibreOffice, com o mesmo formato. Roda num
// isolate (`Isolate.run`), e o que volta é pouco: um mapa de estilos e uma
// lista de títulos. O texto do documento não fica guardado.
import 'package:flutter/foundation.dart';
import 'package:psito_quill_book/odf_text.dart';

import 'outline.dart';
import 'paragraph_format.dart';
import 'references.dart';
import 'review.dart';
import 'search.dart';
import 'style_patch.dart';

export 'package:psito_quill_book/odf_text.dart'
    show
        decodeStyleName,
        isSceneSeparatorText,
        odfBodyTexts,
        odfLooseSeparators,
        odfScenes,
        odfWordCount,
        sceneLabelLength,
        sceneStyleName,
        sceneStyleNames;

export 'search.dart' show SearchQuery;
export 'style_patch.dart' show PageSetup;

/// O que a galeria e o "Revelar formatação" precisam de um estilo, já com o
/// que vem dos pais (`style:parent-style-name`) resolvido.
@immutable
class StyleProps {
  const StyleProps({
    this.family = 'paragraph',
    this.parent,
    this.fontName,
    this.sizePt,
    this.bold,
    this.italic,
    this.color,
    this.align,
    this.indentLeftCm,
    this.firstLineCm,
    this.noSpaceSameStyle,
  });

  /// "paragraph" ou "text" (caractere).
  final String family;
  final String? parent;
  final String? fontName;
  final double? sizePt;
  final bool? bold, italic;

  /// 0xRRGGBB.
  final int? color;

  /// "start", "center", "end", "justify" (os valores do ODF).
  final String? align;
  final double? indentLeftCm, firstLineCm;

  /// "Não adicionar intervalo entre parágrafos do mesmo estilo"
  /// (`style:contextual-spacing`, D-091).
  final bool? noSpaceSameStyle;

  /// Os valores deste por cima dos de [base] (o pai).
  StyleProps over(StyleProps base) => StyleProps(
    family: family,
    parent: parent,
    fontName: fontName ?? base.fontName,
    sizePt: sizePt ?? base.sizePt,
    bold: bold ?? base.bold,
    italic: italic ?? base.italic,
    color: color ?? base.color,
    align: align ?? base.align,
    indentLeftCm: indentLeftCm ?? base.indentLeftCm,
    firstLineCm: firstLineCm ?? base.firstLineCm,
    noSpaceSameStyle: noSpaceSameStyle ?? base.noSpaceSameStyle,
  );

  @override
  bool operator ==(Object other) =>
      other is StyleProps &&
      other.family == family &&
      other.fontName == fontName &&
      other.sizePt == sizePt &&
      other.bold == bold &&
      other.italic == italic &&
      other.color == color &&
      other.align == align &&
      other.indentLeftCm == indentLeftCm &&
      other.firstLineCm == firstLineCm &&
      other.noSpaceSameStyle == noSpaceSameStyle;

  @override
  int get hashCode => Object.hash(
    family,
    fontName,
    sizePt,
    bold,
    italic,
    color,
    align,
    indentLeftCm,
    firstLineCm,
    noSpaceSameStyle,
  );
}

/// O que sai de uma cópia.
/// As margens da página em cm (do estilo de página "Standard", o de quase
/// todo o livro): a régua vertical usa as de cima e de baixo (D-046).
typedef PageMarginsCm = ({
  double top,
  double bottom,
  double left,
  double right,
});

@immutable
class FodtSnapshot {
  const FodtSnapshot({
    this.styles = const {},
    this.fonts = const [],
    this.outline = const [],
    this.pageMargins,
    this.words,
    this.characters,
    this.paragraphs,
    this.charactersNoSpaces,
    this.properties = DocProperties.empty,
    this.page = const PageSetup(),
    this.scenes = const [],
    this.bookmarks = const [],
    this.captions = const [],
    this.review = const [],
  });

  /// O texto das alterações da Revisão (D-158).
  final List<ReviewText> review;

  /// Os marcadores da pessoa e as legendas, para a referência cruzada (D-090).
  final List<String> bookmarks;
  final List<CaptionEntry> captions;

  /// As cenas do documento (D-079); vazia sem nenhum separador.
  final List<SceneEntry> scenes;

  /// O cabeçalho, o rodapé e a hifenização do documento (D-075).
  final PageSetup page;

  /// As palavras e os caracteres do `meta:document-statistic` da cópia (o
  /// LibreOffice conta ao gravar). null: a cópia não disse.
  final int? words, characters;

  /// Os parágrafos e os caracteres sem os espaços, do mesmo
  /// `meta:document-statistic` (D-091).
  final int? paragraphs, charactersNoSpaces;

  /// O título, o assunto, o autor, as etiquetas e o comentário (o
  /// `office:meta`).
  final DocProperties properties;

  /// null: a cópia não disse (ou ainda não chegou).
  final PageMarginsCm? pageMargins;

  /// Pelo nome do LibreOffice ("Heading 1", "Text body").
  final Map<String, StyleProps> styles;

  /// As fontes declaradas no documento (`style:font-face`), a seção "Neste
  /// documento" da lista de fontes.
  final List<String> fonts;
  final List<OutlineEntry> outline;

  static const empty = FodtSnapshot();
}

final _fontFace = RegExp(r'<style:font-face\s([^>]*?)/?>');
final _style = RegExp(
  r'<style:(style|default-style)\s([^>]*?)(/>|>([\s\S]*?)</style:\1>)',
);
final _textProps = RegExp(r'<style:text-properties\s([^>]*?)/?>');
final _paraProps = RegExp(r'<style:paragraph-properties\s([^>]*?)/?>');
final _bodyMarks = RegExp(
  r'(<text:soft-page-break\s*/>)|<text:h\s([^>]*)>([\s\S]*?)</text:h>',
);
final _docStatistic = RegExp(r'<meta:document-statistic\s([^>]*?)/?>');

/// "12pt" → 12; "0.5in" → 36; "130%" de 12 → 15,6.
double? _points(String? v, {double? base}) {
  if (v == null) return null;
  final m = RegExp(r'^(-?[\d.]+)(pt|cm|mm|in|%)$').firstMatch(v.trim());
  if (m == null) return null;
  final n = double.parse(m[1]!);
  return switch (m[2]) {
    'pt' => n,
    'cm' => n * 72 / 2.54,
    'mm' => n * 72 / 25.4,
    'in' => n * 72,
    '%' => base == null ? null : base * n / 100,
    _ => null,
  };
}

double? _cm(String? v) => switch (_points(v)) {
  final p? => p * 2.54 / 72,
  null => null,
};

int? _color(String? v) => v != null && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(v)
    ? int.parse(v.substring(1), radix: 16)
    : null;

/// Lê o ODT plano inteiro. Só as seções que interessam: os estilos de
/// `office:styles` (os com nome, que o autor escolhe) e os títulos do corpo.
FodtSnapshot parseFodt(String xml) {
  final statMatch = _docStatistic.firstMatch(xml);
  final statistic = statMatch == null
      ? const <String, String>{}
      : odfAttrs(statMatch[1]!);
  final fonts = <String, String>{};
  for (final m in _fontFace.allMatches(xml)) {
    final a = odfAttrs(m[1]!);
    final name = a['style:name'];
    if (name == null) continue;
    fonts[name] = (a['svg:font-family'] ?? name)
        .replaceAll('&apos;', '')
        .replaceAll("'", '')
        .trim();
  }

  final start = xml.indexOf('<office:styles>');
  final end = xml.indexOf('</office:styles>');
  final stylesXml = start >= 0 && end > start ? xml.substring(start, end) : '';
  final raw = <String, StyleProps>{};
  final defaults = <String, StyleProps>{};
  // O tamanho em porcentagem depende do pai: resolvido depois.
  final percent = <String, double?>{};
  for (final m in _style.allMatches(stylesXml)) {
    final a = odfAttrs(m[2]!);
    final family = a['style:family'] ?? 'paragraph';
    final inner = m[4] ?? '';
    final t = _textProps.firstMatch(inner) == null
        ? const <String, String>{}
        : odfAttrs(_textProps.firstMatch(inner)![1]!);
    final p = _paraProps.firstMatch(inner) == null
        ? const <String, String>{}
        : odfAttrs(_paraProps.firstMatch(inner)![1]!);
    final fontKey = t['style:font-name'];
    final props = StyleProps(
      family: family,
      parent: a['style:parent-style-name'] == null
          ? null
          : decodeStyleName(a['style:parent-style-name']!),
      fontName: fontKey == null
          ? (t['fo:font-family']?.replaceAll("'", ''))
          : fonts[fontKey] ?? fontKey,
      // A porcentagem depende do pai: fica para a resolução, como texto.
      sizePt: _points(t['fo:font-size']),
      bold: switch (t['fo:font-weight']) {
        null => null,
        'bold' || '600' || '700' || '800' || '900' => true,
        _ => false,
      },
      italic: switch (t['fo:font-style']) {
        null => null,
        'italic' || 'oblique' => true,
        _ => false,
      },
      color: _color(t['fo:color']),
      align: switch (p['fo:text-align']) {
        'left' => 'start',
        'right' => 'end',
        final v => v,
      },
      indentLeftCm: _cm(p['fo:margin-left']),
      firstLineCm: _cm(p['fo:text-indent']),
      noSpaceSameStyle: switch (p['style:contextual-spacing']) {
        null => null,
        final v => v == 'true',
      },
    );
    if (m[1] == 'default-style') {
      defaults[family] = props;
      continue;
    }
    final name =
        a['style:display-name'] ?? decodeStyleName(a['style:name'] ?? '');
    if (name.isEmpty) continue;
    raw[name] = props;
    final pct = t['fo:font-size'];
    if (pct != null && pct.endsWith('%')) {
      percent[name] = double.tryParse(pct.substring(0, pct.length - 1));
    }
  }

  final resolved = <String, StyleProps>{};
  StyleProps resolve(String name, [int depth = 0]) {
    if (resolved[name] case final r?) return r;
    final own = raw[name]!;
    final parentName = own.parent;
    final base = parentName != null && raw.containsKey(parentName) && depth < 20
        ? resolve(parentName, depth + 1)
        : defaults[own.family] ?? const StyleProps();
    var r = own.over(base);
    if (percent[name] case final pct? when base.sizePt != null) {
      r = StyleProps(
        family: r.family,
        parent: r.parent,
        fontName: r.fontName,
        sizePt: base.sizePt! * pct / 100,
        bold: r.bold,
        italic: r.italic,
        color: r.color,
        align: r.align,
        indentLeftCm: r.indentLeftCm,
        firstLineCm: r.firstLineCm,
        noSpaceSameStyle: r.noSpaceSameStyle,
      );
    }
    return resolved[name] = r;
  }

  for (final name in raw.keys) {
    resolve(name);
  }

  final bodyStart = xml.indexOf('<office:body>');
  final body = bodyStart >= 0 ? xml.substring(bodyStart) : '';
  // Os títulos e as quebras de página, na ordem do texto: a página de cada
  // título é 1 + as quebras antes dele.
  final outline = <OutlineEntry>[];
  var page = 1;
  // O texto de cada parágrafo antes do título, para contar as ocorrências
  // da chave de busca dele (o salto, D-072). A busca do motor não atravessa
  // parágrafos, e cada ocorrência numa mesma linha conta.
  final paragraphs = [
    for (final p in odfBlocks.allMatches(body))
      if (p[1] == null)
        (end: p.end, text: odfParagraphText(odfWithoutNotes(p[4] ?? ''))),
  ];
  var before = 0;
  for (final m in _bodyMarks.allMatches(body)) {
    if (m[1] != null) {
      page++;
      continue;
    }
    final inner = odfWithoutNotes(m[3]!);
    final text = _headingText(inner);
    if (text.isEmpty) continue;
    final key = headingSearchKey(inner);
    while (before < paragraphs.length && paragraphs[before].end <= m.start) {
      before++;
    }
    var occurrence = 0;
    if (key.isNotEmpty) {
      for (var i = 0; i < before; i++) {
        occurrence += countOccurrences(paragraphs[i].text, key);
      }
    }
    outline.add(
      OutlineEntry(
        level: int.tryParse(odfAttrs(m[2]!)['text:outline-level'] ?? '') ?? 1,
        text: text,
        page: page,
        searchKey: key.isEmpty ? text : key,
        occurrence: occurrence,
      ),
    );
  }

  return FodtSnapshot(
    styles: resolved,
    fonts: fonts.values.toSet().toList()..sort(),
    outline: outline,
    pageMargins: _pageMargins(xml),
    words: int.tryParse(statistic['meta:word-count'] ?? ''),
    characters: int.tryParse(statistic['meta:character-count'] ?? ''),
    paragraphs: int.tryParse(statistic['meta:paragraph-count'] ?? ''),
    charactersNoSpaces: int.tryParse(
      statistic['meta:non-whitespace-character-count'] ?? '',
    ),
    properties: odfProperties(xml),
    page: parsePageSetup(xml),
    scenes: odfScenes(xml),
    bookmarks: odfBookmarks(body),
    captions: odfCaptions(body),
    review: parseReviewTexts(xml),
  );
}

final _meta = RegExp(r'<office:meta>([\s\S]*?)</office:meta>');

/// As propriedades do `office:meta` (o FODT ou o `meta.xml`).
DocProperties odfProperties(String xml) {
  final meta = _meta.firstMatch(xml)?[1];
  if (meta == null) return DocProperties.empty;
  String one(String tag) {
    final m = RegExp('<$tag>([\\s\\S]*?)</$tag>').firstMatch(meta);
    return m == null ? '' : odfUnescape(m[1]!);
  }

  return DocProperties(
    title: one('dc:title'),
    subject: one('dc:subject'),
    author: one('meta:initial-creator'),
    keywords: [
      for (final m in RegExp(
        r'<meta:keyword>([\s\S]*?)</meta:keyword>',
      ).allMatches(meta))
        odfUnescape(m[1]!),
    ],
    comment: one('dc:description'),
  );
}

final _masterPage = RegExp(r'<style:master-page\s([^>]*?)/?>');
final _pageLayout = RegExp(
  r'<style:page-layout\s+style:name="([^"]*)"[^>]*>\s*<style:page-layout-properties\s([^>]*?)/?>',
);

/// As margens do estilo de página "Standard" (ou do primeiro, se não há).
PageMarginsCm? _pageMargins(String xml) {
  String? layout;
  for (final m in _masterPage.allMatches(xml)) {
    final a = odfAttrs(m[1]!);
    layout ??= a['style:page-layout-name'];
    if (a['style:name'] == 'Standard') {
      layout = a['style:page-layout-name'];
      break;
    }
  }
  for (final m in _pageLayout.allMatches(xml)) {
    if (layout != null && m[1] != layout) continue;
    final a = odfAttrs(m[2]!);
    final top = _cm(a['fo:margin-top']), bottom = _cm(a['fo:margin-bottom']);
    final left = _cm(a['fo:margin-left']), right = _cm(a['fo:margin-right']);
    if (top == null || bottom == null || left == null || right == null) {
      return null;
    }
    return (top: top, bottom: bottom, left: left, right: right);
  }
  return null;
}

final _keyStop = RegExp(r'<text:(tab|line-break)\s*/>');

/// A chave de busca de um título (o miolo do `text:h`): o texto até a
/// primeira tabulação ou quebra de linha, com os espaços como estão.
String headingSearchKey(String inner) {
  final stop = _keyStop.firstMatch(inner);
  return odfParagraphText(stop == null ? inner : inner.substring(0, stop.start))
      .trim();
}

String _headingText(String inner) {
  final spaced = inner
      .replaceAll(RegExp(r'<text:s\s*/>'), ' ')
      .replaceAll(RegExp(r'<text:s\s+text:c="(\d+)"\s*/>'), ' ')
      .replaceAll(RegExp(r'<text:(tab|line-break)\s*/>'), ' ');
  return odfUnescape(spaced.replaceAll(odfTag, ''))
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

// ------------------------------------------- a busca no texto (D-050) --

/// Uma ocorrência na cópia: a página (pelas quebras que o LibreOffice
/// escreve), o trecho antes, o achado e o trecho depois, todos do mesmo
/// parágrafo.
@immutable
class TextHit {
  const TextHit({
    required this.page,
    required this.before,
    required this.match,
    required this.after,
  });
  final int page;
  final String before, match, after;

  /// A busca que seleciona só esta ocorrência no motor: o achado com o
  /// contexto em volta (lookbehind e lookahead do ICU, sondados no
  /// `lok_script`; dá a volta no fim do documento sozinha).
  String get regex {
    final b = escapeRegex(before), a = escapeRegex(after);
    return '${b.isEmpty ? '' : '(?<=$b)'}${escapeRegex(match)}${a.isEmpty ? '' : '(?=$a)'}';
  }
}

class TextSearchResult {
  const TextSearchResult(this.hits, this.total, {this.badPattern = false});

  /// As primeiras ocorrências (até o limite) e quantas há ao todo.
  final List<TextHit> hits;
  final int total;

  /// A expressão regular da pergunta não vale.
  final bool badPattern;

  static const empty = TextSearchResult([], 0);
  static const invalid = TextSearchResult([], 0, badPattern: true);
}

final _softBreak = RegExp(r'<text:soft-page-break\s*/>');
final _regexSpecial = RegExp(r'[\\^$.|?*+()\[\]{}]');
String escapeRegex(String s) =>
    s.replaceAllMapped(_regexSpecial, (m) => '\\${m[0]}');

/// Acha [query] no corpo da cópia, sem diferenciar maiúsculas (a busca
/// única, D-050). O contexto tem até [context] caracteres de cada lado,
/// cortado no parágrafo.
TextSearchResult searchFodtText(
  String xml,
  String query, {
  int limit = 50,
  int context = 28,
}) => searchOdfText(xml, SearchQuery(query), limit: limit, context: context);

/// A expressão de [q] para o Dart: o texto escapado (ou a expressão, com
/// [SearchQuery.regex]), a palavra inteira pelas letras do Unicode (o `\b`
/// do Dart só conhece o ASCII) e as maiúsculas. null: a expressão não vale.
RegExp? searchPattern(SearchQuery q) {
  final text = q.regex ? q.text : q.text.trim();
  if (text.isEmpty) return null;
  var source = q.regex ? '(?:$text)' : escapeRegex(text);
  if (q.wholeWord) source = '(?<![\\p{L}\\p{N}_])$source(?![\\p{L}\\p{N}_])';
  try {
    return RegExp(source, caseSensitive: q.matchCase, unicode: true);
  } on FormatException {
    return null;
  }
}

/// Acha [q] no corpo de um ODT (a cópia plana ou o `content.xml` de um
/// capítulo fechado), com as opções do Localizar (Fase 3, Etapa 6). A
/// página sai das quebras que o LibreOffice escreve; o contexto tem até
/// [context] caracteres de cada lado, cortado no parágrafo. Uma expressão
/// que não vale dá [TextSearchResult.invalid].
TextSearchResult searchOdfText(
  String xml,
  SearchQuery q, {
  int limit = 50,
  int context = 28,
}) {
  if ((q.regex ? q.text : q.text.trim()).isEmpty) return TextSearchResult.empty;
  final pattern = searchPattern(q);
  if (pattern == null) return TextSearchResult.invalid;
  // Do começo do corpo, sem copiar o texto (o livro lê dezenas de capítulos).
  final bodyStart = xml.indexOf('<office:text');
  final hits = <TextHit>[];
  var total = 0;
  var page = 1;
  for (final m in odfBlocks.allMatches(xml, bodyStart < 0 ? 0 : bodyStart)) {
    if (m[1] != null) {
      page++;
      continue;
    }
    final inner = m[4];
    if (inner == null) continue;
    // Uma quebra no meio do parágrafo: o resto dele já está na página seguinte.
    final breaks = _softBreak.allMatches(inner).length;
    final text = odfParagraphText(inner);
    for (final f in pattern.allMatches(text)) {
      // Uma expressão que casa o vazio (`x*`) não é uma ocorrência.
      if (f.end == f.start) continue;
      total++;
      if (hits.length >= limit) continue;
      final from = (f.start - context).clamp(0, text.length);
      final to = (f.end + context).clamp(0, text.length);
      hits.add(
        TextHit(
          page: page,
          before: text.substring(from, f.start),
          match: text.substring(f.start, f.end),
          after: text.substring(f.end, to),
        ),
      );
    }
    page += breaks;
  }
  return TextSearchResult(hits, total);
}

// ------------------------------------------------- o texto, para o livro --
// O fichário conta as palavras dos capítulos fechados e o importador dá nome
// aos capítulos (Fase 3, D-071): os mesmos leitores, públicos.

/// O texto de um título (o miolo do `text:h`), com os espaços resolvidos.
String odfHeadingText(String inner) => _headingText(inner);
