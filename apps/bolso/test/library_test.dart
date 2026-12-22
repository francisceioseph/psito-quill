import 'dart:io';

import 'package:bolso/src/library.dart';
import 'package:bolso/src/phone.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill_book/book_io.dart';

import 'support.dart';

void main() {
  late FakePhone phone;
  late Library library;

  setUp(() {
    phone = FakePhone(tempRoot());
    library = Library(phone, phone.root)..load();
  });

  /// Como o Android entrega: a cópia numa pasta de entrada.
  void willBring(String title, {String name = 'Livro.psitobook'}) {
    phone.onPick = () async {
      final dir = '${phone.root}/${Library.incomingPrefix}1';
      writeSmallBook(dir, title: title);
      return (dir: dir, name: name);
    };
  }

  test('Dado um livro escolhido, quando o trago, então ele fica na estante, e '
      'a pasta de entrada some', () async {
    willBring('Dustland');
    expect(await library.bring(), 'Dustland');
    expect(library.books.single.title, 'Dustland');
    expect(library.books.single.words, 2000);
    expect(library.bringing, isFalse);
    expect(
      [for (final d in Directory(phone.root).listSync()) nameOf(d.path)],
      ['livros'],
    );
  });

  test('Dado um livro que já está no telefone, quando o trago de novo, então a '
      'cópia é trocada, e o ponto da leitura fica', () async {
    willBring('Dustland');
    await library.bring();
    final dir = library.books.single.dir;
    library.keepPoint(dir, 'c2', 40, isChapter: true);
    willBring('Dustland, segunda versão');
    await library.bring();
    expect(library.books.single.title, 'Dustland, segunda versão');
    expect(library.pointOf(dir, 'c2'), 40);
    expect(library.lastRead(dir), 'c2');
  });

  test('Dado que a pessoa desiste no seletor, então nada muda', () async {
    expect(await library.bring(), isNull);
    expect(library.books, isEmpty);
    expect(library.bringing, isFalse);
  });

  test('Dado uma pasta com um livro.json que não é do Quill, quando a trago, '
      'então ela é recusada, e a cópia que já havia fica', () async {
    willBring('Dustland');
    await library.bring();
    phone.onPick = () async {
      final dir = '${phone.root}/${Library.incomingPrefix}2';
      Directory(dir).createSync();
      File('$dir/$bookFileName').writeAsStringSync('{"formato": "outro"}');
      return (dir: dir, name: 'Livro.psitobook');
    };
    await expectLater(library.bring(), throwsA(isA<NotABookException>()));
    expect(library.books.single.title, 'Dustland');
    expect(library.bringing, isFalse);
  });

  test('Dado uma pasta sem a extensão, quando a trago, então o nome sai do '
      'título', () async {
    willBring('Dustland', name: '../fora');
    await library.bring();
    expect(nameOf(library.books.single.dir), 'Dustland.psitobook');
  });

  test('Dado uma queda no meio da troca, quando o app abre, então a cópia '
      'velha volta, e a entrada pela metade some', () async {
    willBring('Dustland');
    await library.bring();
    final dir = library.books.single.dir;
    Directory(dir).renameSync('$dir.antigo');
    Directory('${phone.root}/${Library.incomingPrefix}9').createSync();
    final again = Library(phone, phone.root)..load();
    expect(again.books.single.title, 'Dustland');
    expect(again.books.single.dir, dir);
    expect(Directory(phone.root).listSync(), hasLength(1));
  });

  test('Dado o tamanho do texto e um ponto guardados, quando o app abre de '
      'novo, então os dois voltam', () {
    library
      ..setTextStep(5)
      ..keepPoint('x/A.psitobook', 'c1', 7, isChapter: true)
      ..keepPoint('x/A.psitobook', 'n1', 2, isChapter: false);
    final again = Library(phone, phone.root)..load();
    expect(again.textStep, 5);
    expect(again.pointOf('x/A.psitobook', 'c1'), 7);
    // Ler uma nota não muda o "Continuar lendo".
    expect(again.lastRead('x/A.psitobook'), 'c1');
  });

  test('Dado um estado estragado, quando o app abre, então começa do zero', () {
    File('${phone.root}/estado.json').writeAsStringSync('{"texto": ');
    final again = Library(phone, phone.root)..load();
    expect(again.textStep, Library.defaultTextStep);
  });

  test('Dado um livro que não se lê, quando o app abre, então ele aparece sem '
      'título, para poder ser trocado ou tirado', () {
    Directory('${phone.root}/livros/X.psitobook').createSync(recursive: true);
    library.load();
    expect(library.books.single.title, isNull);
    library.remove(library.books.single.dir);
    expect(library.books, isEmpty);
  });
}
