// O que a IA lê dos capítulos, fora da thread da tela (D-155, D-158): cada
// função abre os arquivos um a um, num isolate, e só o resultado volta.
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:psito_quill_book/odf_text.dart' show decodeStyleName;
import 'package:psito_quill_book/odt_zip.dart';
import 'package:psito_quill_book/paragraphs.dart' show Para, ParaRun;
import 'package:psito_quill_book/review.dart'
    show TrackedChangeKind, parseReviewTexts;

import '../book/book_search.dart' show ChapterSource;
import '../document/fodt.dart' show searchPattern;
import '../document/search.dart';
import '../document/suggestions.dart';
import 'ai_pending.dart';

// As chamadas ficam aqui, e não em quem responde: a função que vai ao isolate
// leva junto o que estiver em volta dela.
Future<({List<FoundIn> found, List<String> unread})> findApart(
  List<ChapterSource> sources,
  List<SearchQuery> queries, {
  required int limit,
  bool? speech,
  int? look,
}) => Isolate.run(
  () => findInChapters(
    sources,
    queries,
    limit: limit,
    speech: speech,
    look: look,
  ),
);

/// As sugestões que esperam em cada capítulo que tem alguma.
Future<Map<String, List<Waiting>>> waitingApart(List<ChapterSource> sources) =>
    Isolate.run(
      () => {
        for (final s in sources)
          if (waitingOn(contentOf(s) ?? '') case final w when w.isNotEmpty)
            s.id: w,
      },
    );

/// As conversas de cada capítulo; null: ele não se leu.
Future<Map<String, List<Talk>?>> talksApart(List<ChapterSource> sources) =>
    Isolate.run(
      () => {
        for (final s in sources)
          s.id: switch (contentOf(s)) {
            final xml? => talksOn(xml),
            _ => null,
          },
      },
    );

Future<Map<String, List<String>?>> openingsApart(List<ChapterSource> sources) =>
    Isolate.run(() => openingsOf(sources));

Future<(int, int)?> whereApart(ChapterSource source, String selection) =>
    Isolate.run(() {
      final doc = pendingOf(source);
      return doc == null ? null : whereIs(doc, selection);
    });

Future<List<Decision>?> decisionsApart(ChapterSource s, List<Asked> asked) =>
    Isolate.run(() {
      final xml = contentOf(s);
      return xml == null ? null : decisionsOn(xml, asked);
    });

String? contentOf(ChapterSource s) {
  try {
    return s.flat ? File(s.path).readAsStringSync() : readOdtContent(s.path);
  } on FileSystemException {
    return null;
  }
}

/// O texto como a pessoa o lê, sem o que ela já marcou para sair.
PendingDoc? pendingOf(ChapterSource s) {
  final xml = contentOf(s);
  return xml == null ? null : PendingDoc.parse(xml);
}

// -------------------------------------------------------------- os estilos --

final _named = RegExp(r'<style:style\s([^>]*)>');
final _nameOf = RegExp(r'style:name="([^"]*)"');

/// Os estilos de parágrafo que o arquivo [path] tem, também os que ele não usa.
Set<String> stylesIn(String path) {
  final String xml;
  try {
    final bytes = readZipEntry(File(path).readAsBytesSync(), 'styles.xml');
    if (bytes == null) return const {};
    xml = utf8.decode(bytes, allowMalformed: true);
  } on FileSystemException {
    return const {};
  }
  final from = xml.indexOf('<office:styles'),
      to = xml.indexOf('</office:styles>');
  if (from < 0 || to < from) return const {};
  return {
    for (final m in _named.allMatches(xml.substring(from, to)))
      if (m[1]!.contains('style:family="paragraph"'))
        if (_nameOf.firstMatch(m[1]!)?[1] case final name?)
          decodeStyleName(name),
  };
}

/// Os que servem para escrever: sem os do motor, dos índices e dos cabeçalhos.
List<String> writingStyles(Iterable<String> all) => [
  for (final s in all)
    if (!RegExp(
      r'^(Header|Footer|Index|Contents|List|Footnote|Endnote|Caption|Heading$'
      r'|Heading [4-9]|Heading 10|Standard$|Frame|Table|Illustration|Figure'
      r'|Bibliography|Object|User Index)',
    ).hasMatch(s))
      s,
]..sort();

/// Os estilos de [wanted] que [path] não tem, cada um com um arquivo de
/// [others] que o tem. [unknown]: um que o livro não tem.
({Set<String> own, Set<String> sources, String? unknown}) stylesFor(
  String path,
  Set<String> wanted,
  List<String> others,
) {
  final own = stylesIn(path);
  final missing = wanted.difference(own), sources = <String>{};
  for (final o in others) {
    if (missing.isEmpty) break;
    if (o == path) continue;
    final has = stylesIn(o).intersection(missing);
    if (has.isEmpty) continue;
    sources.add(o);
    missing.removeAll(has);
  }
  return (own: own, sources: sources, unknown: missing.firstOrNull);
}

// ----------------------------------------------------------------- a busca --

typedef FoundAt = ({int paragraph, String before, String match, String after});
typedef FoundIn = ({String id, int total, List<FoundAt> hits, List<int> each});

/// As ocorrências de cada busca, com o parágrafo de cada uma, como o `ler_capitulo` o
/// conta. Até [limit] trazem o trecho. [unread]: os que não se leram. O [speech]
/// deixa só as da fala (true) ou só as da narração (false).
({List<FoundIn> found, List<String> unread}) findInChapters(
  List<ChapterSource> sources,
  List<SearchQuery> queries, {
  required int limit,
  bool? speech,
  int? look,
  int context = 60,
}) {
  final found = <FoundIn>[], unread = <String>[];
  final patterns = <Pattern>[for (final q in queries) searchPattern(q)!];
  // Sem um texto, cada trecho formatado é uma ocorrência.
  final whole = patterns.isEmpty;
  var left = limit;
  for (final s in sources) {
    final doc = pendingOf(s);
    if (doc == null) {
      unread.add(s.id);
      continue;
    }
    final hits = <FoundAt>[];
    final each = List.filled(whole ? 1 : patterns.length, 0);
    for (final (i, p) in doc.doc.paras.indexed) {
      final text = p.text;
      final said = speech == null ? null : speechIn(text);
      final looks = look == null ? null : formattedIn(p, look);
      final here = [
        for (final (k, m) in [
          if (whole)
            for (final (a, b) in looks!) (0, (start: a, end: b))
          else
            for (final (k, pattern) in patterns.indexed)
              for (final m in pattern.allMatches(text))
                (k, (start: m.start, end: m.end)),
        ])
          if (m.end > m.start &&
              (looks == null ||
                  looks.any((l) => m.start >= l.$1 && m.end <= l.$2)) &&
              (said == null ||
                  said.any((s) => m.start >= s.$1 && m.start < s.$2) == speech))
            (k, m),
      ]..sort((a, b) => a.$2.start - b.$2.start);
      for (final (k, m) in here) {
        each[k]++;
        if (left == 0) continue;
        left--;
        final from = m.start > context ? m.start - context : 0;
        final to = m.end + context < text.length
            ? m.end + context
            : text.length;
        hits.add((
          paragraph: i + 1,
          before: '${from > 0 ? '…' : ''}${text.substring(from, m.start)}',
          match: text.substring(m.start, m.end),
          after: '${text.substring(m.end, to)}${to < text.length ? '…' : ''}',
        ));
      }
    }
    final total = each.fold(0, (a, b) => a + b);
    if (total > 0) {
      found.add((id: s.id, total: total, hits: hits, each: each));
    }
  }
  return (found: found, unread: unread);
}

/// Os trechos de [p] com a marca [flag] (o itálico ou o negrito), sem os
/// espaços das pontas; dois separados só por um espaço são um.
List<(int, int)> formattedIn(Para p, int flag) {
  if (p.locked) return const [];
  final out = <(int, int)>[];
  final text = p.text;
  var at = 0;
  for (final r in p.runs) {
    final from = at + r.text.length - r.text.trimLeft().length;
    final to = at + r.text.trimRight().length;
    at += r.text.length;
    if (r.flags & flag == 0 || to <= from) continue;
    if (out.isNotEmpty && text.substring(out.last.$2, from).trim().isEmpty) {
      out.last = (out.last.$1, to);
    } else {
      out.add((from, to));
    }
  }
  return out;
}

/// A marca de `formato`; null: não é uma.
int? lookFlag(Object? name) => switch (name) {
  'italico' || 'itálico' => ParaRun.italicFlag,
  'negrito' => ParaRun.boldFlag,
  _ => null,
};

// -------------------------------------------------------------- a abertura --

/// As linhas curtas entre o título e o texto: num livro com vários narradores,
/// quem fala e quando. Vazio: o capítulo começa direto; null: não se leu.
Map<String, List<String>?> openingsOf(List<ChapterSource> sources) => {
  for (final s in sources) s.id: _opening(pendingOf(s)),
};

List<String>? _opening(PendingDoc? doc) {
  if (doc == null) return null;
  final out = <String>[];
  for (final p in doc.doc.paras.take(12)) {
    final text = p.text.trim();
    if (text.isEmpty || p.style.startsWith('Heading') || p.style == 'Title') {
      continue;
    }
    if (text.length > 60) return out;
    if (out.length == 3) break;
    out.add(text);
  }
  // Só linhas curtas, sem um parágrafo de texto: um diálogo, não uma abertura.
  return out.length > 2 ? out.sublist(0, 2) : out;
}

// -------------------------------------------------------------- a seleção --

/// Os parágrafos de [selection], se ela só cabe num lugar do capítulo: o
/// primeiro e o último.
(int, int)? whereIs(PendingDoc doc, String selection) {
  final lines = [
    for (final l in selection.split(RegExp(r'\r\n?|\n')))
      if (l.trim().isNotEmpty) l.trim(),
  ];
  if (lines.isEmpty) return null;
  final texts = [
    for (final (i, p) in doc.doc.paras.indexed)
      if (p.text.trim().isNotEmpty) (i + 1, p.text),
  ];
  (int, int)? at;
  for (var i = 0; i + lines.length <= texts.length; i++) {
    var same = true;
    for (var k = 0; same && k < lines.length; k++) {
      same = texts[i + k].$2.contains(lines[k]);
    }
    if (!same) continue;
    if (at != null) return null;
    at = (texts[i].$1, texts[i + lines.length - 1].$1);
  }
  return at;
}

// ------------------------------------------------------------ as decisões --

/// O que a pessoa fez de uma sugestão.
enum Decision {
  waiting,
  accepted,
  rejected,

  /// Uma parte de cada, ou o texto mudou depois.
  other,
}

List<Decision> decisionsOn(String xml, List<Asked> asked) {
  final doc = PendingDoc.parse(xml);
  final gone = deletedLines(xml);
  final blankGone = parseReviewTexts(xml)
      .any((t) => t.kind == TrackedChangeKind.delete && t.text.trim().isEmpty);
  final waiting = <String>{},
      settled = <String>{},
      pairs = <(String, String)>{},
      styled = <(String, String)>{};
  final marked = {true: <String>{}, false: <String>{}};
  var above = '';
  for (final (i, p) in doc.doc.paras.indexed) {
    marked[doc.pending[i]]!.add(aiMarkup(p.runs));
    (doc.pending[i] ? waiting : settled).add(p.text);
    pairs.add((above, p.text));
    if (!doc.pending[i]) styled.add((p.style, p.text));
    above = p.text;
  }
  Decision of(Asked a) {
    switch (a.kind) {
      case AskedKind.restyle:
        if (gone.contains(a.was)) return Decision.waiting;
        if (styled.contains((a.now, a.was))) return Decision.accepted;
        return settled.contains(a.was) ? Decision.rejected : Decision.other;
      case AskedKind.edit:
        // Com as marcas: a mudança pode ser só a formatação.
        if (marked[true]!.contains(a.now)) return Decision.waiting;
        if (marked[false]!.contains(a.now)) return Decision.accepted;
        return marked[false]!.contains(a.was)
            ? Decision.rejected
            : Decision.other;
      case AskedKind.insert:
        if (waiting.contains(a.now)) return Decision.waiting;
        return settled.contains(a.now) ? Decision.accepted : Decision.rejected;
      case AskedKind.delete when a.was.trim().isEmpty:
        // Um vazio não tem texto para achar: vale o que ainda há depois do de
        // cima.
        if (pairs.contains((a.above, a.was))) return Decision.rejected;
        return blankGone ? Decision.waiting : Decision.accepted;
      case AskedKind.delete:
        if (gone.contains(a.was)) return Decision.waiting;
        return settled.contains(a.was) || waiting.contains(a.was)
            ? Decision.rejected
            : Decision.accepted;
      case AskedKind.move:
        if (gone.contains(a.was)) return Decision.waiting;
        if (pairs.contains((a.above, a.was))) return Decision.accepted;
        return settled.contains(a.was) ? Decision.rejected : Decision.other;
    }
  }

  return [for (final a in asked) of(a)];
}
