// O arquivo do capítulo segue o título (C5, D-100). As regras, sem tocar em
// nada: quem renomeia é o BookController (a unidade de trabalho do arquivo)
// e, com a aba aberta, o Workspace.
//
// O número na frente (`007-`) é a identidade estável do arquivo, para quem
// olha a pasta e para o reparo depois de uma queda; o resto do nome é o
// título, pela mesma regra do capítulo novo (`chapterFileName`, `slugOf`).
import 'dart:io';

import 'book.dart';
import 'book_io.dart';

/// Um arquivo a renomear: o do capítulo [node], de [from] para [to]
/// (relativos à pasta do livro).
typedef FileRename = ({BookNode node, String from, String to});

/// O arquivo do capítulo para [title]: o mesmo número de [current] (`007-`)
/// e o título pela regra do capítulo novo. Sem número (um livro antigo),
/// pega o próximo número da pasta do livro [dir], fora os de [taken].
String chapterFileFor(
  String current,
  String title, {
  required String dir,
  Set<String> taken = const {},
}) {
  final number = numberedFile.firstMatch(_nameOf(current))?[1];
  return number == null
      ? newChapterFile(dir, title, taken: taken)
      : chapterFileName(number, title);
}

/// Os capítulos cujo arquivo não bate com o título, menos os ocupados
/// ([isBusy] recebe o caminho absoluto: uma aba aberta, uma cópia de
/// recuperação). As partes não têm arquivo.
List<FileRename> pendingFileRenames(
  Book book, {
  required String dir,
  required bool Function(String path) isBusy,
}) {
  final out = <FileRename>[];
  // Os sem número pegam o próximo; dois deles não podem pegar o mesmo.
  final taken = <String>{};
  for (final node in book.chapters) {
    final from = node.file;
    if (from == null || isBusy('$dir/$from')) continue;
    final to = chapterFileFor(from, node.title, dir: dir, taken: taken);
    if (to == from) continue;
    taken.add(to);
    out.add((node: node, from: from, to: to));
  }
  return out;
}

/// O arquivo [missing] sumiu (uma queda entre o rename e o `livro.json`):
/// o que tem o mesmo número na pasta, se só um tiver. null sem número, sem
/// nenhum ou com dois (não dá para saber qual).
String? findByNumber(String dir, String missing) {
  final number = numberedFile.firstMatch(_nameOf(missing))?[1];
  if (number == null) return null;
  final slash = missing.lastIndexOf('/');
  final folder = slash < 0 ? '' : missing.substring(0, slash + 1);
  final found = <String>[];
  try {
    for (final f in Directory('$dir/$folder').listSync().whereType<File>()) {
      final name = _nameOf(f.path);
      if (name.endsWith('.odt') &&
          numberedFile.firstMatch(name)?[1] == number) {
        found.add('$folder$name');
      }
    }
  } on FileSystemException {
    return null;
  }
  return found.length == 1 ? found.single : null;
}

String _nameOf(String path) => path.substring(path.lastIndexOf('/') + 1);
