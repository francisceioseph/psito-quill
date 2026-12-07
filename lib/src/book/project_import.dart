// O importador de projetos (Etapa 13, D-115): as regras, puras. Uma pasta
// de fora (a Bíblia, os personagens, as batidas, os capítulos, os rascunhos,
// as versões antigas) vira partes do livro; quem importa escolhe o que cada
// arquivo vira, e quem executa é o `ProjectImporter` (a Unidade de Trabalho).
//
// As sugestões são uma Strategy: uma regra por tipo, na ordem, e a primeira
// que casa ganha. A pista vem do nome do arquivo e, nos de texto, do
// conteúdo (os títulos e as listas). Os originais nunca mudam.
import 'dart:io';

import 'book.dart';
import 'book_io.dart' show accentFold;

/// O que um arquivo vira.
enum ImportKind { reference, notes, beats, chapters, draft, oldVersion, skip }

/// As extensões que o importador lê.
const importExtensions = ['.md', '.docx', '.odt', '.txt'];

/// Um arquivo do projeto e a escolha de quem importa.
class ImportItem {
  ImportItem(this.path, this.kind);

  /// O arquivo original (só lido).
  final String path;
  ImportKind kind;

  /// A versão antiga: de qual capítulo.
  String? chapterId;

  /// As notas: o tipo de cada título (o passo 2); o que falta é personagem.
  final Map<String, NoteKind> titleKinds = {};

  String get name => path.substring(path.lastIndexOf('/') + 1);

  /// O nome sem a extensão.
  String get stem {
    final dot = name.lastIndexOf('.');
    return dot <= 0 ? name : name.substring(0, dot);
  }

  bool get isText => path.endsWith('.md') || path.endsWith('.txt');
}

String _fold(String s) {
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    b.write(accentFold[ch] ?? ch);
  }
  return b.toString();
}

/// Uma regra da sugestão (Strategy): o tipo e quando ela vale.
typedef ImportRule = ({
  ImportKind kind,
  bool Function(String name, String? text) matches,
});

bool _hasAny(String name, List<String> words) =>
    words.any((w) => RegExp('(^|[^a-z])$w').hasMatch(name));

final _subHeading = RegExp(r'^#{2,6}\s+\S', multiLine: true);
final _anyHeading = RegExp(r'^#{1,6}\s+\S', multiLine: true);
final _listItem = RegExp(r'^\s*([-*+]|\d+[.)])\s+\S', multiLine: true);

/// As regras, na ordem: a versão antiga vem antes do capítulo (o
/// `cap-03-v1` também é um `cap-03`), e o rascunho antes dos dois.
final importRules = <ImportRule>[
  (
    kind: ImportKind.oldVersion,
    matches: (name, _) =>
        RegExp(r'[-_ ]v\d+(\.|$)').hasMatch(name) ||
        _hasAny(name, ['antigo', 'antiga', 'old']),
  ),
  (
    kind: ImportKind.draft,
    matches: (name, _) =>
        _hasAny(name, ['rascunho', 'alternativ', 'cortado', 'cortada']),
  ),
  (
    kind: ImportKind.reference,
    matches: (name, _) =>
        _hasAny(name, ['biblia', 'mundo', 'regras', 'tom', 'referencia']),
  ),
  (
    kind: ImportKind.notes,
    matches: (name, text) =>
        _hasAny(name, ['personagens', 'elenco', 'lugares', 'faccoes']) &&
        text != null &&
        _subHeading.hasMatch(text),
  ),
  (
    kind: ImportKind.beats,
    matches: (name, text) =>
        _hasAny(name, ['batidas', 'beats', 'roteiro', 'escaleta']) &&
        (text == null ||
            (_anyHeading.hasMatch(text) && _listItem.hasMatch(text))),
  ),
  (
    kind: ImportKind.chapters,
    matches: (name, _) =>
        RegExp(r'(^|[^a-z])cap(itulo)?[-_ .]*\d').hasMatch(name) ||
        _hasAny(name, ['capitulo']),
  ),
];

/// A sugestão para o arquivo [fileName], com o [text] (dos `.md` e `.txt`;
/// null nos outros). O resto fica de fora ("Não importar").
ImportKind suggestImportKind(String fileName, String? text) {
  final name = _fold(fileName);
  for (final r in importRules) {
    if (r.matches(name, text)) return r.kind;
  }
  return ImportKind.skip;
}

/// O número do capítulo no nome ("cap-03-v1.docx" → 3); null sem número.
int? chapterNumberIn(String fileName) {
  final m = RegExp(r'cap(?:itulo)?[-_ .]*(\d+)').firstMatch(_fold(fileName));
  return m == null ? null : int.parse(m[1]!);
}

/// O capítulo de [book] para um título ou um número (o 1 é o primeiro):
/// pelo título sem acento nem maiúscula, ou pela posição.
BookNode? matchChapter(Book book, {String? title, int? number}) {
  final chapters = book.chapters.toList();
  if (title != null) {
    final key = _fold(title.trim());
    for (final c in chapters) {
      if (_fold(c.title.trim()) == key) return c;
    }
  }
  if (number != null && number >= 1 && number <= chapters.length) {
    return chapters[number - 1];
  }
  return null;
}

/// Uma nota de um arquivo de personagens: o nome (o título) e o texto (o
/// título e o que vem embaixo, em Markdown).
typedef SplitNote = ({String name, String body});

final _headingLine = RegExp(r'^(#{1,6})\s+(.+?)\s*#*$');

/// As notas de [md], uma por título do nível que se repete (o `##` de um
/// "Personagens" com um `#` no alto). Um arquivo sem títulos dá zero.
List<SplitNote> splitNotes(String md) {
  final lines = md.replaceAll('\r\n', '\n').split('\n');
  final levels = <int, int>{};
  for (final l in lines) {
    final m = _headingLine.firstMatch(l);
    if (m != null) levels.update(m[1]!.length, (n) => n + 1, ifAbsent: () => 1);
  }
  if (levels.isEmpty) return const [];
  // O nível das notas: o menor que se repete; senão, o menor que há.
  final repeated = levels.entries.where((e) => e.value > 1).map((e) => e.key);
  final level = (repeated.isEmpty ? levels.keys : repeated).reduce(
    (a, b) => a < b ? a : b,
  );
  final out = <SplitNote>[];
  String? name;
  final body = <String>[];
  void flush() {
    final n = name;
    if (n == null) return;
    out.add((name: n, body: '# $n\n\n${body.join('\n').trim()}\n'));
    body.clear();
  }

  for (final l in lines) {
    final m = _headingLine.firstMatch(l);
    if (m != null && m[1]!.length <= level) {
      flush();
      name = m[1]!.length == level ? m[2]!.trim() : null;
      continue;
    }
    if (name != null) body.add(l);
  }
  flush();
  return out;
}

/// O título de um texto em Markdown: o primeiro `#`; null sem título.
String? firstHeading(String md) {
  for (final l in md.split('\n')) {
    final m = _headingLine.firstMatch(l.trimRight());
    if (m != null) return m[2]!.trim();
  }
  return null;
}

/// O que a importação fez: ok, e os capítulos novos que as batidas pediram
/// (o aviso os lista).
typedef ProjectImportResult = ({bool ok, List<String> newChapters});

/// Os arquivos de [folder] que o importador lê (sem subpastas, sem os
/// ocultos), na ordem do nome, com a sugestão de cada um; e os títulos dos
/// que viram notas (o passo 2). A versão antiga já vem com o capítulo do
/// número do nome, se o livro [book] tem esse capítulo. Só lê.
({List<ImportItem> items, Map<String, List<String>> titles}) projectPlanOf(
  String folder,
  Book book,
) {
  final files = [
    for (final f in Directory(folder).listSync().whereType<File>())
      if (!f.uri.pathSegments.last.startsWith('.') &&
          importExtensions.any((e) => f.path.toLowerCase().endsWith(e)))
        f,
  ]..sort((a, b) => a.path.compareTo(b.path));
  final items = <ImportItem>[];
  final titles = <String, List<String>>{};
  for (final f in files) {
    final name = f.uri.pathSegments.last;
    String? text;
    if (name.endsWith('.md') || name.endsWith('.txt')) {
      try {
        text = f.readAsStringSync();
      } on Object {
        text = null;
      }
    }
    final item = ImportItem(f.path, suggestImportKind(name, text));
    if (item.kind == ImportKind.oldVersion) {
      item.chapterId = matchChapter(book, number: chapterNumberIn(name))?.id;
    }
    if (text != null) {
      titles[f.path] = [for (final n in splitNotes(text)) n.name];
    }
    items.add(item);
  }
  return (items: items, titles: titles);
}
