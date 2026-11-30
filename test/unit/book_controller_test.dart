// O arquivo do capítulo no BookController (Etapa 4 dos ajustes, C5, D-100):
// o renomear como uma unidade de trabalho, o acerto ao abrir e o reparo
// pelo número. Tudo em pastas temporárias.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_controller.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/files/lo_lock.dart';
import 'package:psito_quill/src/kit/fake/fake_quill_kit.dart';

const _ours = 'file:///home/eu/.config/psito-quill/lo-profile';

void main() {
  late String dir;
  late FakeQuillKit kit;
  late BookController books;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('quill-c5-').path;
    Directory('$dir/$chaptersDir').createSync();
    kit = FakeQuillKit()..start();
    books = BookController(
      kit,
      locks: LockInspector(profileUrl: _ours, hostname: 'esta-maquina'),
    );
  });
  tearDown(() {
    books.dispose();
    // A pasta pode ter ficado só leitura (o teste do livro.json).
    Process.runSync('chmod', ['-R', 'u+w', dir]);
    Directory(dir).deleteSync(recursive: true);
  });

  BookNode chapter(String id, String title, String file) {
    File('$dir/$file').writeAsStringSync('texto de $title');
    return BookNode(
      id: id,
      kind: BookNodeKind.chapter,
      title: title,
      file: file,
    );
  }

  /// Grava um livro com [nodes] e o abre no controlador.
  Future<Book> openBook(
    List<BookNode> nodes, {
    bool Function(String path)? isBusy,
  }) async {
    writeBook(dir, Book(title: 'Livro', nodes: nodes));
    return books.open(dir, isBusy: isBusy);
  }

  String fileOnDisk(String id) => readBook(dir).find(id)!.$1.file!;

  test('Dado um capítulo fechado, quando renomeio, então o arquivo e o '
      'livro.json mudam juntos', () async {
    final book = await openBook([
      chapter('a', 'O Poço', 'capitulos/007-o-poco.odt'),
    ]);
    final node = book.find('a')!.$1;
    books.rename('a', 'A Poeira');

    expect(books.renameFile(node, 'capitulos/007-a-poeira.odt'), isTrue);

    expect(
      File('$dir/capitulos/007-a-poeira.odt').readAsStringSync(),
      'texto de O Poço',
    );
    expect(File('$dir/capitulos/007-o-poco.odt').existsSync(), isFalse);
    expect(fileOnDisk('a'), 'capitulos/007-a-poeira.odt');
  });

  test('Dado que o livro.json não grava (a pasta só leitura), quando renomeio '
      'o arquivo, então o arquivo volta ao nome velho', () async {
    final book = await openBook([
      chapter('a', 'O Poço', 'capitulos/007-o-poco.odt'),
    ]);
    final node = book.find('a')!.$1;
    // A pasta do livro só leitura; a dos capítulos, não: o rename do
    // arquivo passa, e o livro.json falha.
    Process.runSync('chmod', ['a-w', dir]);

    expect(books.renameFile(node, 'capitulos/007-a-poeira.odt'), isFalse);

    expect(File('$dir/capitulos/007-o-poco.odt').existsSync(), isTrue);
    expect(File('$dir/capitulos/007-a-poeira.odt').existsSync(), isFalse);
    expect(node.file, 'capitulos/007-o-poco.odt');
  });

  test(
    'Dado um destino que já existe, quando renomeio, então nada muda',
    () async {
      final book = await openBook([
        chapter('a', 'O Poço', 'capitulos/007-o-poco.odt'),
      ]);
      File('$dir/capitulos/007-a-poeira.odt').writeAsStringSync('outro');
      final node = book.find('a')!.$1;

      expect(books.renameFile(node, 'capitulos/007-a-poeira.odt'), isFalse);

      expect(
        File('$dir/capitulos/007-a-poeira.odt').readAsStringSync(),
        'outro',
      );
      expect(node.file, 'capitulos/007-o-poco.odt');
    },
  );

  test('Dado um arquivo com a trava de outro perfil, quando o acerto passa, '
      'então ele não é renomeado', () async {
    final node = chapter('a', 'A Poeira', 'capitulos/007-o-poco.odt');
    File('$dir/capitulos/.~lock.007-o-poco.odt#').writeAsStringSync(
      'Ana,ana,outra-maquina,30.11.2026 10:00,'
      'file:///home/ana/.config/libreoffice/4;',
    );

    await openBook([node]);

    expect(fileOnDisk('a'), 'capitulos/007-o-poco.odt');
    expect(File('$dir/capitulos/007-o-poco.odt').existsSync(), isTrue);
  });

  test(
    'Dado um livro com três capítulos de nomes velhos, quando abro, então os '
    'três são acertados, com o mesmo número',
    () async {
      await openBook([
        chapter('a', 'Abertura', 'capitulos/001-capitulo-novo.odt'),
        chapter('b', 'O Poço', 'capitulos/002-capitulo-novo.odt'),
        chapter('c', 'A Poeira', 'capitulos/003-titulo-antigo.odt'),
      ]);

      expect(
        [fileOnDisk('a'), fileOnDisk('b'), fileOnDisk('c')],
        [
          'capitulos/001-abertura.odt',
          'capitulos/002-o-poco.odt',
          'capitulos/003-a-poeira.odt',
        ],
      );
      expect(
        File('$dir/capitulos/002-o-poco.odt').readAsStringSync(),
        'texto de O Poço',
      );
    },
  );

  test('Dado um livro.json que aponta para 007-velho.odt, que não existe, e um '
      '007-novo.odt na pasta, quando abro, então o capítulo aponta para o '
      '007-novo.odt', () async {
    File('$dir/capitulos/007-novo.odt').writeAsStringSync('o texto');
    writeBook(
      dir,
      Book(
        title: 'Livro',
        nodes: [
          BookNode(
            id: 'a',
            kind: BookNodeKind.chapter,
            title: 'Novo',
            file: 'capitulos/007-velho.odt',
          ),
        ],
      ),
    );

    final book = await books.open(dir);

    expect(book.find('a')!.$1.file, 'capitulos/007-novo.odt');
    expect(fileOnDisk('a'), 'capitulos/007-novo.odt');
  });

  test('Dado um capítulo ocupado (uma aba ou uma cópia de recuperação), quando '
      'o acerto passa ao abrir, então ele fica como está', () async {
    await openBook([
      chapter('a', 'A Poeira', 'capitulos/007-o-poco.odt'),
    ], isBusy: (path) => path == '$dir/capitulos/007-o-poco.odt');

    expect(fileOnDisk('a'), 'capitulos/007-o-poco.odt');
  });

  test(
    'O arquivo renomeado avisa quem guarda o caminho (a recuperação)',
    () async {
      final book = await openBook([
        chapter('a', 'O Poço', 'capitulos/007-o-poco.odt'),
      ]);
      final moved = <(String, String)>[];
      books.onFileRenamed = (from, to) => moved.add((from, to));

      books.renameFile(book.find('a')!.$1, 'capitulos/007-x.odt');

      expect(moved, [
        ('$dir/capitulos/007-o-poco.odt', '$dir/capitulos/007-x.odt'),
      ]);
    },
  );
}
