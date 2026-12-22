// O que um livro leva ao telefone (D-129): o `livro.json` e os ODTs que ele
// cita, cada um com o tamanho e o resumo. As versões, a lixeira, os modelos e
// qualquer arquivo solto na pasta ficam no computador.
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/book_io.dart';

typedef BookFile = ({String path, int size, String hash});

const maxFiles = 5000;
const maxFileBytes = 128 << 20;
const maxBookBytes = 2 << 30;

final _safePath = RegExp(
  r'^(?:capitulos|rascunhos|referencia|notas)/[^/\x00-\x1f\\]+\.odt$',
);

/// [path] é um arquivo que um livro pode levar. Nada fora dessas pastas, nem
/// escondido, passa: um caminho que vem da rede não escolhe onde se grava.
bool isBookFile(String path) =>
    path == bookFileName ||
    (path.length <= 300 && _safePath.hasMatch(path) && !path.contains('/.'));

/// Os caminhos do livro de [dir], relativos a ele. Lança como o [readBook].
Set<String> bookPaths(String dir) {
  final Book book = readBook(dir);
  final out = <String>{bookFileName};
  void add(String? f) {
    if (f != null && isBookFile(f)) out.add(f);
  }

  for (final n in book.nodes) {
    add(n.file);
    for (final c in n.children) {
      add(c.file);
    }
  }
  for (final n in [...book.drafts, ...book.references]) {
    add(n.file);
  }
  for (final n in book.notes) {
    add(n.file);
  }
  return out;
}

/// Os arquivos do livro de [dir], com o resumo de cada um, num isolate. Um
/// que falte fica de fora.
Future<List<BookFile>> listBook(String dir) =>
    Isolate.run(() => [for (final p in bookPaths(dir)) ?_describe(dir, p)]);

/// O resumo dos arquivos [paths] que existem em [dir], num isolate.
Future<Map<String, String>> hashFiles(String dir, List<String> paths) =>
    Isolate.run(
      () => {
        for (final p in paths)
          if (_describe(dir, p) case final f?) p: f.hash,
      },
    );

BookFile? _describe(String dir, String path) {
  try {
    final bytes = File('$dir/$path').readAsBytesSync();
    return (
      path: path,
      size: bytes.length,
      hash: sha256.convert(bytes).toString(),
    );
  } on FileSystemException {
    return null;
  }
}
