// O que a IA lê dos capítulos, fora da thread da tela (D-155, D-158): cada
// função abre os arquivos um a um, num isolate, e só o resultado volta.
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:psito_quill_book/odf_text.dart' show decodeStyleName;
import 'package:psito_quill_book/odt_zip.dart';

import '../book/book_search.dart' show ChapterSource;
import '../document/fodt.dart' show searchPattern;
import '../document/search.dart';
import '../document/suggestions.dart';

// As chamadas ficam aqui, e não em quem responde: a função que vai ao isolate
// leva junto o que estiver em volta dela.
Future<({List<FoundIn> found, List<String> unread})> findApart(
  List<ChapterSource> sources,
  SearchQuery q, {
  required int limit,
}) => Isolate.run(() => findInChapters(sources, q, limit: limit));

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
typedef FoundIn = ({String id, int total, List<FoundAt> hits});

/// As ocorrências de [q], com o parágrafo de cada uma, como o `ler_capitulo` o
/// conta. Até [limit] trazem o trecho. [unread]: os que não se leram.
({List<FoundIn> found, List<String> unread}) findInChapters(
  List<ChapterSource> sources,
  SearchQuery q, {
  required int limit,
  int context = 60,
}) {
  final found = <FoundIn>[], unread = <String>[];
  final pattern = searchPattern(q)!;
  var left = limit;
  for (final s in sources) {
    final doc = pendingOf(s);
    if (doc == null) {
      unread.add(s.id);
      continue;
    }
    final hits = <FoundAt>[];
    var total = 0;
    for (final (i, p) in doc.doc.paras.indexed) {
      final text = p.text;
      for (final m in pattern.allMatches(text)) {
        if (m.end == m.start) continue;
        total++;
        if (left == 0) continue;
        left--;
        final from = m.start > context ? m.start - context : 0;
        final to = m.end + context < text.length
            ? m.end + context
            : text.length;
        hits.add((
          paragraph: i + 1,
          before: '${from > 0 ? '…' : ''}${text.substring(from, m.start)}',
          match: m[0]!,
          after: '${text.substring(m.end, to)}${to < text.length ? '…' : ''}',
        ));
      }
    }
    if (total > 0) found.add((id: s.id, total: total, hits: hits));
  }
  return (found: found, unread: unread);
}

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
  final waiting = <String>{},
      settled = <String>{},
      pairs = <(String, String)>{};
  var above = '';
  for (final (i, p) in doc.doc.paras.indexed) {
    (doc.pending[i] ? waiting : settled).add(p.text);
    pairs.add((above, p.text));
    above = p.text;
  }
  Decision of(Asked a) {
    switch (a.kind) {
      case AskedKind.edit:
        if (waiting.contains(a.now)) return Decision.waiting;
        if (settled.contains(a.now)) return Decision.accepted;
        return settled.contains(a.was) ? Decision.rejected : Decision.other;
      case AskedKind.insert:
        if (waiting.contains(a.now)) return Decision.waiting;
        return settled.contains(a.now) ? Decision.accepted : Decision.rejected;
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
