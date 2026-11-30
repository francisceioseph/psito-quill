// A entrada dos recentes para um caminho de dentro de um livro (A3, emenda
// ao D-071): nada de dentro do livro entra nos recentes; entra o livro.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book_io.dart';

void main() {
  bool nenhumLivroJson(String _) => false;

  test('Dado um caminho em X.psitobook/capitulos/001.odt, a entrada é '
      'X.psitobook', () {
    const p = '/home/eu/Livros/X.psitobook/capitulos/001.odt';
    expect(
      bookDirContaining(p, hasBookFile: nenhumLivroJson),
      '/home/eu/Livros/X.psitobook',
    );
    expect(recentEntryFor(p), '/home/eu/Livros/X.psitobook');
  });

  test('Dado versoes/<id>/a.odt ou lixeira/a.odt num livro, a entrada é o '
      'livro', () {
    expect(
      recentEntryFor('/l/Dustland.psitobook/versoes/c1/20260201-000000.odt'),
      '/l/Dustland.psitobook',
    );
    expect(
      recentEntryFor('/l/Dustland.psitobook/lixeira/a.odt'),
      '/l/Dustland.psitobook',
    );
  });

  test('Dada uma pasta de livro sem .psitobook, mas com livro.json, ela é '
      'achada', () {
    final tmp = Directory.systemTemp.createTempSync('quill-livro-');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final livro = '${tmp.path}/Dustland';
    Directory('$livro/capitulos').createSync(recursive: true);
    File('$livro/$bookFileName').writeAsStringSync('{}');
    final cap = '$livro/capitulos/001-um.odt';
    expect(bookDirContaining(cap), livro);
    expect(recentEntryFor(cap), livro);
  });

  test('Dada a pasta do livro em si, ou um arquivo fora de livro, a entrada é '
      'o próprio caminho', () {
    expect(recentEntryFor('/l/Dustland.psitobook'), '/l/Dustland.psitobook');
    expect(
      bookDirContaining('/l/Dustland.psitobook', hasBookFile: nenhumLivroJson),
      isNull,
    );
    expect(recentEntryFor('/home/eu/carta.odt'), '/home/eu/carta.odt');
    expect(
      bookDirContaining('/home/eu/carta.odt', hasBookFile: nenhumLivroJson),
      isNull,
    );
  });

  test('um caminho relativo ou na raiz não laça', () {
    expect(bookDirContaining('/a.odt', hasBookFile: nenhumLivroJson), isNull);
    expect(bookDirContaining('a.odt', hasBookFile: nenhumLivroJson), isNull);
    expect(
      bookDirContaining(
        'X.psitobook/capitulos/a.odt',
        hasBookFile: nenhumLivroJson,
      ),
      'X.psitobook',
    );
    expect(bookDirContaining('/', hasBookFile: nenhumLivroJson), isNull);
  });
}
