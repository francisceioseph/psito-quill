// As notas do livro (Fase 3, Etapa 8, D-082): Markdown em `notas/`, uma por
// arquivo, editadas no Flutter, sem o motor.
//
//   notas/ana-ruiz.md
//     ---
//     nome: Ana Ruiz
//     tipo: personagem
//     apelidos: Ana, a Ruiva
//     ---
//     Nasceu em [[Poço Fundo]]...
//
// O cabeçalho é o nosso, uma linha por campo (não é um leitor de YAML).
// O nome do arquivo sai do nome na criação e não muda depois: o nome de
// verdade é o do cabeçalho, como a ordem dos capítulos é a do `livro.json`.
// Os `[[Nome]]` ligam a uma nota (pelo nome ou por um apelido) ou a um
// capítulo (pelo título). Apagar manda para a `lixeira/` do livro.
//
// Nada fica na memória com o painel fechado: a lista (com o texto, pequeno)
// é lida quando o painel abre e solta quando ele fecha.
import 'dart:io';
import 'dart:isolate';

import '../document/fodt.dart' show odfBodyTexts;
import 'odt_zip.dart';

import 'book.dart' show BookNote, NoteKind;
import 'book_io.dart';

export 'book.dart' show NoteKind;

const notesDir = 'notas';

class Note {
  const Note({
    required this.file,
    required this.name,
    this.kind = NoteKind.character,
    this.aliases = const [],
    this.body = '',
  });

  /// O nome do arquivo, dentro de `notas/`.
  final String file;
  final String name;
  final NoteKind kind;
  final List<String> aliases;
  final String body;

  Note copyWith({
    String? name,
    NoteKind? kind,
    List<String>? aliases,
    String? body,
  }) => Note(
    file: file,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    aliases: aliases ?? this.aliases,
    body: body ?? this.body,
  );

  /// O nome e os apelidos: o que um `[[...]]` aceita.
  Iterable<String> get names sync* {
    yield name;
    yield* aliases;
  }
}

final _fence = RegExp(r'^---[ \t]*$');

/// Lê uma nota do texto do arquivo [file]. Sem cabeçalho, o nome é o do
/// arquivo e o texto todo é o corpo.
Note parseNote(String file, String text) {
  final lines = text.replaceAll('\r\n', '\n').split('\n');
  String? name;
  var kind = NoteKind.character;
  var aliases = const <String>[];
  var start = 0;
  if (lines.isNotEmpty && _fence.hasMatch(lines.first)) {
    final end = lines.indexWhere(_fence.hasMatch, 1);
    if (end > 0) {
      for (final l in lines.sublist(1, end)) {
        final colon = l.indexOf(':');
        if (colon < 0) continue;
        final key = l.substring(0, colon).trim().toLowerCase(),
            value = l.substring(colon + 1).trim();
        switch (key) {
          case 'nome':
            name = value;
          case 'tipo':
            kind = NoteKind.parse(value);
          case 'apelidos':
            aliases = splitAliases(value);
        }
      }
      start = end + 1;
    }
  }
  final stem = file.endsWith('.md') ? file.substring(0, file.length - 3) : file;
  return Note(
    file: file,
    name: name == null || name.isEmpty ? stem : name,
    kind: kind,
    aliases: aliases,
    body: lines.sublist(start).join('\n'),
  );
}

/// "Ana, a Ruiva" → ["Ana", "a Ruiva"].
List<String> splitAliases(String text) => [
  for (final a in text.split(','))
    if (a.trim().isNotEmpty) a.trim(),
];

/// O texto do arquivo de [n].
String formatNote(Note n) {
  final b = StringBuffer()
    ..writeln('---')
    ..writeln('nome: ${n.name.replaceAll('\n', ' ').trim()}')
    ..writeln('tipo: ${n.kind.key}');
  if (n.aliases.isNotEmpty) b.writeln('apelidos: ${n.aliases.join(', ')}');
  b
    ..writeln('---')
    ..write(n.body);
  return b.toString();
}

String _path(String bookDir, String file) => '$bookDir/$notesDir/$file';

/// As notas do livro, pelo nome (sem acento nem maiúscula). Um arquivo que
/// não dá para ler fica de fora.
List<Note> listNotes(String bookDir) {
  final dir = Directory('$bookDir/$notesDir');
  if (!dir.existsSync()) return const [];
  final out = <Note>[];
  for (final f in dir.listSync().whereType<File>()) {
    final file = f.uri.pathSegments.last;
    if (!file.endsWith('.md') || file.startsWith('.')) continue;
    try {
      out.add(parseNote(file, f.readAsStringSync()));
    } on FileSystemException {
      continue;
    } on FormatException {
      continue; // não é UTF-8
    }
  }
  out.sort((a, b) => foldName(a.name).compareTo(foldName(b.name)));
  return out;
}

/// Grava [n] de forma atômica: escreve ao lado e renomeia.
void writeNote(String bookDir, Note n) {
  Directory('$bookDir/$notesDir').createSync(recursive: true);
  final tmp = File(_path(bookDir, '.${n.file}.tmp'));
  tmp.writeAsStringSync(formatNote(n), flush: true);
  tmp.renameSync(_path(bookDir, n.file));
}

/// Cria e grava uma nota nova chamada [name].
Note createNote(String bookDir, String name, NoteKind kind) {
  Directory('$bookDir/$notesDir').createSync(recursive: true);
  final slug = slugOf(name);
  final base = slug.isEmpty ? 'nota' : slug;
  var file = '$base.md';
  for (var i = 2; File(_path(bookDir, file)).existsSync(); i++) {
    file = '$base-$i.md';
  }
  final n = Note(file: file, name: name.trim(), kind: kind);
  writeNote(bookDir, n);
  return n;
}

/// Manda a nota [file] para a `lixeira/` do livro.
void removeNote(String bookDir, String file) =>
    moveToTrash(bookDir, '$notesDir/$file');

/// Para comparar nomes: minúsculas, sem acento, espaços simples.
String foldName(String s) {
  final b = StringBuffer();
  for (final ch in s.trim().toLowerCase().split('')) {
    b.write(accentFold[ch] ?? ch);
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ');
}

final _link = RegExp(r'\[\[([^\[\]\n]+)\]\]');

/// Os `[[Nome]]` de [text], cada um uma vez, na ordem em que aparecem.
List<String> noteLinks(String text) {
  final seen = <String>{}, out = <String>[];
  for (final m in _link.allMatches(text)) {
    final name = m[1]!.trim();
    if (name.isNotEmpty && seen.add(foldName(name))) out.add(name);
  }
  return out;
}

/// Os trechos `[[...]]` de [text] (o começo e o fim de cada um), para o
/// destaque no campo.
Iterable<(int, int)> noteLinkRanges(String text) =>
    _link.allMatches(text).map((m) => (m.start, m.end));

/// A nota de [notes] chamada [name] (pelo nome ou por um apelido).
Note? findNote(List<Note> notes, String name) {
  final key = foldName(name);
  for (final n in notes) {
    if (n.names.any((x) => foldName(x) == key)) return n;
  }
  return null;
}

/// As notas de [notes] que ligam a [note] por um `[[...]]`.
List<Note> mentionsOf(List<Note> notes, Note note) {
  final keys = {for (final x in note.names) foldName(x)};
  return [
    for (final n in notes)
      if (n.file != note.file &&
          noteLinks(n.body).any((l) => keys.contains(foldName(l))))
        n,
  ];
}

/// [n] combina com a busca [query]: pelo nome, por um apelido ou pelo texto.
bool noteMatches(Note n, String query) {
  final q = foldName(query);
  if (q.isEmpty) return true;
  return n.names.any((x) => foldName(x).contains(q)) ||
      foldName(n.body).contains(q);
}

/// Um evento da linha do tempo: quando (no mundo do livro) e o quê.
typedef TimelineEvent = ({String when, String text});

final _event = RegExp(r'^\s*[-*]\s+(.+?)\s*(?::|—|–| - )\s*(.+)$');

/// Os eventos de uma nota de linha do tempo: as linhas de lista no formato
/// `- quando: o quê` (ou com um travessão), na ordem em que estão escritas.
/// A ordem é a de quem escreve: as datas do mundo do livro não se ordenam
/// sozinhas ("antes da Poeira", "Ano 3").
List<TimelineEvent> timelineEvents(String body) => [
  for (final l in body.split('\n'))
    if (_event.firstMatch(l) case final m?)
      (when: m[1]!.trim(), text: m[2]!.trim()),
];

// ------------------------------------ "Neste capítulo" (Etapa 13) --

/// Os ids das notas de [notes] cujo nome ou algum apelido aparece em
/// [paragraphs] (o texto de um capítulo), sem acento nem maiúscula, pela
/// palavra inteira ("Teo" não acha "Teodoro"). Calculado quando o painel
/// abre e solto quando ele fecha: nada fica guardado.
Set<String> notesMentionedIn(
  Iterable<String> paragraphs,
  List<BookNote> notes,
) {
  final patterns = [
    for (final n in notes)
      (
        id: n.id,
        re: [
          for (final name in n.names)
            if (foldName(name).isNotEmpty)
              RegExp(
                '(?<![\\p{L}\\p{N}_])${RegExp.escape(foldName(name))}'
                '(?![\\p{L}\\p{N}_])',
                unicode: true,
              ),
        ],
      ),
  ];
  final found = <String>{};
  for (final p in paragraphs) {
    final text = foldName(p);
    for (final n in patterns) {
      if (found.contains(n.id)) continue;
      if (n.re.any((r) => r.hasMatch(text))) found.add(n.id);
    }
    if (found.length == patterns.length) break;
  }
  return found;
}

/// O [notesMentionedIn] do arquivo [path] (um ODT plano com [flat], senão
/// um ODT, pelo `content.xml`), num isolate. Um arquivo que não dá para ler
/// não cita ninguém.
Future<Set<String>> notesMentionedInFile(
  String path, {
  required bool flat,
  required List<BookNote> notes,
}) {
  if (notes.isEmpty) return Future.value(const {});
  return Isolate.run(() {
    final String? xml;
    try {
      xml = flat ? File(path).readAsStringSync() : readOdtContent(path);
    } on FileSystemException {
      return <String>{};
    }
    if (xml == null) return <String>{};
    return notesMentionedIn(odfBodyTexts(xml), notes);
  });
}

// ------------------------------- as notas como documentos (D-114) --

/// O link interno de uma ligação (a sonda e13-link, o caminho (a)):
/// `quill:nota/<id>` ou `quill:capitulo/<id>`. null: outro esquema ou outro
/// formato. Só estes dois abrem sem perguntar, e só dentro do livro.
({String kind, String id})? parseQuillLink(String url) {
  final m = RegExp(r'^quill:(nota|capitulo)/([A-Za-z0-9_-]+)$')
      .firstMatch(url.trim());
  return m == null ? null : (kind: m[1]!, id: m[2]!);
}

/// O link de uma nota e o de um capítulo.
String quillNoteLink(String id) => 'quill:nota/$id';
String quillChapterLink(String id) => 'quill:capitulo/$id';

/// De onde ler um documento: um ODT, ou um ODT plano ([flat]: a cópia da
/// busca do documento da tela).
typedef DocSource = ({String path, bool flat});

String? _readXml(DocSource s) {
  try {
    return s.flat ? File(s.path).readAsStringSync() : readOdtContent(s.path);
  } on FileSystemException {
    return null;
  }
}

/// "Aparece em" (D-114): os ids de [sources] (os capítulos) cujo texto
/// cita o nome ou um apelido de [note], na ordem dada, num isolate.
Future<List<String>> noteAppearances(
  BookNote note,
  Map<String, DocSource> sources,
) {
  if (sources.isEmpty) return Future.value(const []);
  return Isolate.run(
    () => [
      for (final MapEntry(:key, :value) in sources.entries)
        if (_readXml(value) case final xml?)
          if (notesMentionedIn(odfBodyTexts(xml), [note]).isNotEmpty) key,
    ],
  );
}

/// "Citada por" (D-114): os ids de [sources] (as notas e as referências)
/// que ligam à nota [noteId] por um link `quill:nota/<id>`, num isolate.
Future<List<String>> noteCitations(
  String noteId,
  Map<String, DocSource> sources,
) {
  if (sources.isEmpty) return Future.value(const []);
  final href = 'xlink:href="${quillNoteLink(noteId)}"';
  return Isolate.run(
    () => [
      for (final MapEntry(:key, :value) in sources.entries)
        if (_readXml(value)?.contains(href) ?? false) key,
    ],
  );
}

final _listItemPara = RegExp(
  r'<text:list-item[^>]*>\s*<text:(p|h)(?:\s[^>]*)?>([\s\S]*?)</text:\1>',
);
final _odfEvent = RegExp(r'^\s*(.+?)\s*(?::|—|–| - )\s*(.+)$');

/// Os eventos de uma nota de linha do tempo em ODT (D-114): os itens de
/// lista do `content.xml` no formato "quando: o quê" (ou com um travessão),
/// na ordem em que estão escritos.
List<TimelineEvent> timelineEventsInOdt(String xml) => [
  for (final m in _listItemPara.allMatches(xml))
    if (_odfEvent.firstMatch(
          odfBodyTexts('<office:text><text:p>${m[2]}</text:p>').first,
        )
        case final e?)
      (when: e[1]!.trim(), text: e[2]!.trim()),
];

/// A busca nas notas (D-114): os ids de [notes] cujo nome, apelido ou texto
/// (o `content.xml` do ODT em [dir]) tem [query], sem acento nem
/// maiúscula, num isolate.
Future<List<String>> searchNotesIn(
  String query,
  List<BookNote> notes,
  String dir,
) {
  final q = foldName(query);
  if (q.isEmpty) return Future.value([for (final n in notes) n.id]);
  bool inBody(BookNote n) {
    final xml = readOdtContent('$dir/${n.file}');
    return xml != null && odfBodyTexts(xml).any((p) => foldName(p).contains(q));
  }

  return Isolate.run(
    () => [
      for (final n in notes)
        if (n.names.any((x) => foldName(x).contains(q)) || inBody(n)) n.id,
    ],
  );
}

/// Uma busca nas notas de cada vez, e a última pergunta vale (como o
/// `BookSearchRunner`): a pergunta velha que termina depois responde null.
class NoteSearchRunner {
  NoteSearchRunner(this._search);

  final Future<List<String>> Function(String query) _search;
  int _asked = 0;

  Future<List<String>?> run(String query) async {
    final mine = ++_asked;
    final r = await _search(query);
    return mine == _asked ? r : null;
  }
}
