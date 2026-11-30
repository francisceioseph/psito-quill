// O arquivo do capítulo segue o título, pelo número (Etapa 4 dos ajustes,
// C5, D-100): as regras puras de `chapter_files.dart`.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/chapter_files.dart';

void main() {
  late String dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('quill-c5-').path;
    Directory('$dir/capitulos').createSync();
  });
  tearDown(() => Directory(dir).deleteSync(recursive: true));

  void touch(String relative) => File('$dir/$relative').writeAsStringSync('');

  BookNode chapter(String id, String title, String file) =>
      BookNode(id: id, kind: BookNodeKind.chapter, title: title, file: file);

  group('chapterFileFor', () {
    test('"O Poço" com 007-capitulo-novo.odt dá 007-o-poco.odt', () {
      expect(
        chapterFileFor('capitulos/007-capitulo-novo.odt', 'O Poço', dir: dir),
        'capitulos/007-o-poco.odt',
      );
    });

    test('o mesmo título dá o mesmo arquivo', () {
      expect(
        chapterFileFor('capitulos/007-o-poco.odt', 'O Poço', dir: dir),
        'capitulos/007-o-poco.odt',
      );
    });

    test('os acentos, a pontuação e um título longo seguem o slugOf', () {
      expect(
        chapterFileFor('capitulos/012-x.odt', 'Ação! E... reação?', dir: dir),
        'capitulos/012-acao-e-reacao.odt',
      );
      final long = chapterFileFor(
        'capitulos/003-x.odt',
        'Um título comprido demais para caber inteiro no nome do arquivo',
        dir: dir,
      );
      expect(
        long,
        // O slugOf corta em 40 letras, sem hífen sobrando no fim.
        'capitulos/003-um-titulo-comprido-demais-para-caber-int.odt',
      );
    });

    test('um título que vira um slug vazio dá só o número', () {
      expect(
        chapterFileFor('capitulos/007-velho.odt', '!!!', dir: dir),
        'capitulos/007.odt',
      );
    });

    test('um arquivo só com o número (007.odt) mantém o número', () {
      expect(
        chapterFileFor('capitulos/007.odt', 'O Poço', dir: dir),
        'capitulos/007-o-poco.odt',
      );
    });

    test('dois capítulos com o mesmo título não colidem', () {
      expect(
        chapterFileFor('capitulos/003-x.odt', 'O Poço', dir: dir),
        isNot(chapterFileFor('capitulos/004-y.odt', 'O Poço', dir: dir)),
      );
    });

    test('um arquivo sem número pega o próximo número da pasta', () {
      touch('capitulos/004-um.odt');
      expect(
        chapterFileFor('capitulos/antigo.odt', 'O Poço', dir: dir),
        'capitulos/005-o-poco.odt',
      );
    });
  });

  group('pendingFileRenames', () {
    test('só os capítulos fechados e diferentes; as partes ficam de fora', () {
      final book = Book(
        title: 'Livro',
        nodes: [
          chapter('a', 'Abertura', 'capitulos/001-abertura.odt'),
          chapter('b', 'O Poço', 'capitulos/002-capitulo-novo.odt'),
          BookNode(
            id: 'p',
            kind: BookNodeKind.part,
            title: 'Parte dois',
            children: [
              chapter('c', 'A Poeira', 'capitulos/003-velho.odt'),
              chapter('d', 'Aberto', 'capitulos/004-outro.odt'),
            ],
          ),
        ],
      );
      final pending = pendingFileRenames(
        book,
        dir: dir,
        isBusy: (path) => path.endsWith('004-outro.odt'),
      );
      expect(
        [for (final r in pending) (r.node.id, r.from, r.to)],
        [
          ('b', 'capitulos/002-capitulo-novo.odt', 'capitulos/002-o-poco.odt'),
          ('c', 'capitulos/003-velho.odt', 'capitulos/003-a-poeira.odt'),
        ],
      );
    });

    test('dois sem número não ficam com o mesmo número', () {
      final book = Book(
        title: 'Livro',
        nodes: [
          chapter('a', 'Um', 'capitulos/um.odt'),
          chapter('b', 'Dois', 'capitulos/dois.odt'),
        ],
      );
      final pending = pendingFileRenames(book, dir: dir, isBusy: (_) => false);
      expect(
        [for (final r in pending) r.to],
        ['capitulos/001-um.odt', 'capitulos/002-dois.odt'],
      );
    });
  });

  group('findByNumber', () {
    test('acha o 007-*.odt único', () {
      touch('capitulos/007-novo.odt');
      touch('capitulos/008-outro.odt');
      expect(
        findByNumber(dir, 'capitulos/007-velho.odt'),
        'capitulos/007-novo.odt',
      );
    });

    test('dois com o mesmo número dão null', () {
      touch('capitulos/007-a.odt');
      touch('capitulos/007-b.odt');
      expect(findByNumber(dir, 'capitulos/007-velho.odt'), isNull);
    });

    test('nenhum dá null, e um arquivo sem número também', () {
      touch('capitulos/008-outro.odt');
      expect(findByNumber(dir, 'capitulos/007-velho.odt'), isNull);
      expect(findByNumber(dir, 'capitulos/antigo.odt'), isNull);
    });
  });
}
