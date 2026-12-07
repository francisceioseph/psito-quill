// A pasta do livro no disco (D-071): ler e gravar o `livro.json`, dar nome
// aos arquivos dos capítulos, mandar para a lixeira e contar as palavras dos
// capítulos fechados.
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import '../document/comments.dart' show openCommentsInContent;
import '../document/fodt.dart';
import '../document/references.dart' show odfBookmarks;
import 'book.dart';
import 'odt_zip.dart';

/// O que se lê de um capítulo fechado.
typedef ChapterCount = ({
  int words,
  int stamp,
  List<String> scenes,
  int comments,
});

const bookExtension = '.psitobook';
const bookFileName = 'livro.json';
const chaptersDir = 'capitulos';
const trashDir = 'lixeira';

/// Os rascunhos e a referência (D-113): fora do manuscrito, sem número.
const draftsDir = 'rascunhos';
const referencesDir = 'referencia';

/// [path] é a pasta de um livro (pelo nome ou pelo `livro.json` dentro).
bool isBookPath(String path) =>
    path.endsWith(bookExtension) ||
    File('$path/$bookFileName').existsSync() ||
    path.endsWith('/$bookFileName');

/// A pasta do livro a partir de [path] (a pasta ou o `livro.json`).
String bookDirOf(String path) => path.endsWith('/$bookFileName')
    ? path.substring(0, path.length - bookFileName.length - 1)
    : path;

/// A pasta do livro que tem [path] dentro (A3, emenda ao D-071): sobe pelas
/// pastas acima de [path] e devolve a primeira que é um livro, pelo nome
/// `.psitobook` ou pelo `livro.json`. null se [path] não está dentro de um
/// livro; a pasta do livro em si também dá null. [hasBookFile] é dos testes.
String? bookDirContaining(
  String path, {
  bool Function(String dir)? hasBookFile,
}) {
  final hasFile =
      hasBookFile ?? (String dir) => File('$dir/$bookFileName').existsSync();
  var dir = path;
  while (true) {
    final cut = dir.lastIndexOf('/');
    // Na raiz, ou num caminho relativo sem pasta acima: acabou.
    if (cut <= 0) return null;
    dir = dir.substring(0, cut);
    if (dir.endsWith(bookExtension) || hasFile(dir)) return dir;
  }
}

/// O que entra nos recentes por [path]: nada de dentro de um livro (os
/// capítulos, os instantâneos, a lixeira) entra; entra o livro.
String recentEntryFor(String path) => bookDirContaining(path) ?? path;

/// Lê o `livro.json`. Lança [FileSystemException] ou [FormatException].
Book readBook(String dir) => Book.fromJson(
  jsonDecode(File('$dir/$bookFileName').readAsStringSync())
      as Map<String, Object?>,
);

/// Grava o `livro.json` de forma atômica: escreve ao lado e renomeia, para
/// uma queda no meio não deixar o livro sem o índice.
void writeBook(String dir, Book book) {
  final tmp = File('$dir/.$bookFileName.tmp');
  tmp.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(book.toJson()),
    flush: true,
  );
  tmp.renameSync('$dir/$bookFileName');
}

/// Cria a pasta do livro (com `capitulos/`). Lança se ela já tem um livro.
void createBookDir(String dir) {
  if (File('$dir/$bookFileName').existsSync()) {
    throw FileSystemException('já existe um livro aqui', dir);
  }
  Directory('$dir/$chaptersDir').createSync(recursive: true);
}

/// O nome de pasta de um livro com o título [title] ("Dustland.psitobook").
String bookFolderName(String title) {
  final clean = title
      .trim()
      .replaceAll(RegExp(r'[/\\:*?"<>|]'), '')
      .replaceAll(RegExp(r'\s+'), ' ');
  return '${clean.isEmpty ? 'Livro' : clean}$bookExtension';
}

/// As letras com acento e a sem acento de cada uma.
const accentFold = {
  'á': 'a',
  'à': 'a',
  'â': 'a',
  'ã': 'a',
  'ä': 'a',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e', //
  'í': 'i',
  'ì': 'i',
  'î': 'i',
  'ï': 'i',
  'ó': 'o',
  'ò': 'o',
  'ô': 'o',
  'õ': 'o',
  'ö': 'o', //
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c', 'ñ': 'n',
};

/// O título em minúsculas, sem acentos, com hífens: "A Poeira!" → "a-poeira".
String slugOf(String title) {
  final s = StringBuffer();
  for (final ch in title.toLowerCase().split('')) {
    s.write(accentFold[ch] ?? ch);
  }
  final slug = s
      .toString()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return slug.length > 40
      ? slug.substring(0, 40).replaceAll(RegExp(r'-+$'), '')
      : slug;
}

/// O número na frente do nome de um capítulo (`007-o-poco.odt`, ou só
/// `007.odt` quando o título não deixa letras). É a identidade estável do
/// arquivo: o resto do nome segue o título (D-100).
final numberedFile = RegExp(r'^(\d+)(?:-|\.odt$)');

/// O nome do capítulo com o número [number] (já com os zeros, "007") e o
/// título [title]: `capitulos/007-o-poco.odt`.
String chapterFileName(String number, String title) {
  final slug = slugOf(title);
  return '$chaptersDir/$number${slug.isEmpty ? '' : '-$slug'}.odt';
}

/// Um arquivo novo para o capítulo [title]: o próximo número depois do
/// maior que já existe na pasta (`capitulos/007-o-poco.odt`).
String newChapterFile(
  String dir,
  String title, {
  Set<String> taken = const {},
}) {
  var next = 1;
  final folder = Directory('$dir/$chaptersDir');
  final names = [
    if (folder.existsSync())
      for (final f in folder.listSync()) f.uri.pathSegments.last,
    for (final t in taken) t.split('/').last,
  ];
  for (final n in names) {
    final m = numberedFile.firstMatch(n);
    if (m != null) next = max(next, int.parse(m[1]!) + 1);
  }
  return chapterFileName(next.toString().padLeft(3, '0'), title);
}

/// Um arquivo novo em [folder] (`rascunhos`, `referencia`, `notas`) para
/// [title], sem número: o slug, e `-2`, `-3`... se já existe (na pasta ou em
/// [taken]). [ext] é a extensão, com o ponto.
String newLooseFile(
  String dir,
  String folder,
  String title, {
  Set<String> taken = const {},
  String ext = '.odt',
}) {
  final slug = slugOf(title);
  final base = slug.isEmpty ? 'documento' : slug;
  var file = '$folder/$base$ext';
  for (
    var i = 2;
    File('$dir/$file').existsSync() || taken.contains(file);
    i++
  ) {
    file = '$folder/$base-$i$ext';
  }
  return file;
}

/// Um id novo, único no livro.
String newNodeId(Book book) {
  final taken = {
    for (final n in book.nodes) n.id,
    for (final n in book.nodes)
      for (final c in n.children) c.id,
    for (final n in book.drafts) n.id,
    for (final n in book.references) n.id,
    for (final n in book.notes) n.id,
  };
  final r = Random();
  while (true) {
    final id =
        'n${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${r.nextInt(1296).toRadixString(36)}';
    if (!taken.contains(id)) return id;
  }
}

/// Move o arquivo [relative] para a `lixeira/` do livro. Um nome repetido
/// ganha a data na frente. Devolve o caminho novo, relativo.
String? moveToTrash(String dir, String relative) {
  final f = File('$dir/$relative');
  if (!f.existsSync()) return null;
  Directory('$dir/$trashDir').createSync(recursive: true);
  var name = relative.split('/').last;
  if (File('$dir/$trashDir/$name').existsSync()) {
    name = '${DateTime.now().millisecondsSinceEpoch}-$name';
  }
  f.renameSync('$dir/$trashDir/$name');
  return '$trashDir/$name';
}

/// As palavras, as cenas e os comentários abertos (D-088) dos capítulos [files] (caminhos absolutos), num
/// isolate: o `content.xml` de cada um é lido, contado e solto. Os que não
/// dão para ler ficam de fora. Devolve também a data de cada arquivo.
Future<Map<String, ChapterCount>> countChapterWords(List<String> files) {
  if (files.isEmpty) return Future.value(const {});
  return Isolate.run(() {
    final out = <String, ChapterCount>{};
    for (final path in files) {
      final f = File(path);
      // O arquivo pode sumir (renomeado, apagado) entre o teste e a leitura.
      final int stamp;
      try {
        stamp = f.lastModifiedSync().millisecondsSinceEpoch;
      } on FileSystemException {
        continue;
      }
      final xml = readOdtContent(path);
      if (xml == null) continue;
      final open = xml.indexOf('<office:text');
      final close = xml.lastIndexOf('</office:text>');
      out[path] = (
        words: open < 0 || close < open
            ? 0
            : odfWordCount(xml.substring(open, close)),
        stamp: stamp,
        scenes: [for (final s in odfScenes(xml)) s.label],
        comments: openCommentsInContent(xml),
      );
    }
    return out;
  });
}

/// Os marcadores (D-090) dos capítulos [files] (o título pelo caminho
/// absoluto), lidos do `content.xml`, num isolate: a referência cruzada a um
/// marcador de outro capítulo, que vale no livro compilado.
Future<List<(String chapter, String bookmark)>> chapterBookmarks(
  Map<String, String> files,
) {
  if (files.isEmpty) return Future.value(const []);
  return Isolate.run(() {
    final out = <(String, String)>[];
    for (final MapEntry(key: path, value: title) in files.entries) {
      final xml = File(path).existsSync() ? readOdtContent(path) : null;
      if (xml == null) continue;
      for (final b in odfBookmarks(xml)) {
        out.add((title, b));
      }
    }
    return out;
  });
}
