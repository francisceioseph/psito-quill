// Onde a pessoa parou em cada livro (D-119): guardar, voltar e esquecer.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book_docs.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_places.dart';

void main() {
  late Directory dir;
  late File store;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('lugares-');
    store = File('${dir.path}/lugares.json');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('Dado um lugar guardado, quando abro de novo, então ele volta', () {
    BookPlaces(store)
      ..put('/a', (id: 'c3', at: const Offset(1200, 34000)))
      ..put('/b', (id: 'c1', at: null));
    final again = BookPlaces(store);
    expect(again.of('/a'), (id: 'c3', at: const Offset(1200, 34000)));
    expect(again.of('/b'), (id: 'c1', at: null));
    expect(again.of('/c'), isNull);
  });

  test('Dado "guardar os recentes" desligado, então nada fica no disco', () {
    final places = BookPlaces(store)..put('/a', (id: 'c3', at: null));
    expect(store.existsSync(), isTrue);
    places.keep = false;
    expect(store.existsSync(), isFalse);
    places.put('/a', (id: 'c4', at: null));
    expect(store.existsSync(), isFalse);
    expect(places.of('/a')?.id, 'c4', reason: 'vale nesta sessão');
  });

  test('Dado um arquivo estragado, então começa vazio', () {
    store.writeAsStringSync('{"/a": 3, ');
    expect(BookPlaces(store).of('/a'), isNull);
  });

  test('Dados mais livros que o limite, então o mais antigo sai', () {
    final p = BookPlaces(store, max: 2)
      ..put('/a', (id: 'c1', at: null))
      ..put('/b', (id: 'c1', at: null))
      ..put('/c', (id: 'c1', at: null));
    expect(p.of('/a'), isNull);
    expect(p.of('/b'), isNotNull);
    expect(p.of('/c'), isNotNull);
  });

  group('os vizinhos do documento da tela', () {
    final docs = [
      for (var i = 1; i <= 10; i++)
        (
          kind: BookDocKind.chapter,
          id: 'c$i',
          title: 'C$i',
          aliases: const <String>[],
          path: '/$i',
        ),
    ];
    List<String> near(String? path) => [
      for (final d in nearbyBookDocs(docs, path)) d.id,
    ];

    test('no meio, dois antes e os seguintes', () {
      expect(near('/5'), ['c3', 'c4', 'c6', 'c7', 'c8', 'c9']);
    });
    test('no começo, no fim e fora do livro, sempre seis', () {
      expect(near('/1'), ['c2', 'c3', 'c4', 'c5', 'c6', 'c7']);
      expect(near('/10'), ['c4', 'c5', 'c6', 'c7', 'c8', 'c9']);
      expect(near(null), ['c1', 'c2', 'c3', 'c4', 'c5', 'c6']);
    });
  });
}
