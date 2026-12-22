// O id das batidas (D-121): o que deixa o telefone e o computador saberem que
// falam da mesma batida, mesmo com o texto mudado.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill_book/beats.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/book_io.dart';

Map<String, Object?> _chapter(String id, List<Map<String, Object?>> beats) => {
  'id': id,
  'tipo': 'capitulo',
  'titulo': id,
  'batidas': beats,
};

/// Um livro como o Quill de antes da versão 3 o grava: as batidas sem id.
Map<String, Object?> _v2({
  required List<Map<String, Object?>> chapters,
  List<Map<String, Object?>> drafts = const [],
}) => {
  'formato': 'psito-quill-livro',
  'versao': 2,
  'titulo': 'Dustland',
  'arvore': chapters,
  'rascunhos': drafts,
};

Map<String, Object?> _beat(String text, {String? id, bool done = false}) => {
  'id': ?id,
  'texto': text,
  'feita': done,
};

List<String> _ids(Book b) => [
  for (final n in b.chapters.followedBy(b.drafts))
    for (final x in n.beats) x.id,
];

void main() {
  test('Dado um livro da versão 2, quando dois aparelhos o leem, então cada '
      'batida ganha o mesmo id nos dois, e nenhum se repete', () {
    final j = _v2(
      chapters: [
        _chapter('c1', [_beat('Ana desce'), _beat('Ana desce'), _beat('Fim')]),
        _chapter('c2', [_beat('Ana desce', done: true)]),
      ],
      drafts: [
        _chapter('r1', [_beat('Ela sobe')]),
      ],
    );
    final a = _ids(Book.fromJson(j)), b = _ids(Book.fromJson(j));
    expect(a, b);
    expect(a, hasLength(5));
    expect(a.toSet(), hasLength(5));
    expect(a, everyElement(isNotEmpty));
  });

  test('Dado um livro da versão 2, quando a ordem das batidas muda por fora, '
      'então cada texto continua com o mesmo id', () {
    Map<String, String> ids(List<String> texts) {
      final book = Book.fromJson(
        _v2(
          chapters: [
            _chapter('c1', [for (final t in texts) _beat(t)]),
          ],
        ),
      );
      return {for (final b in book.chapters.single.beats) b.text: b.id};
    }

    expect(ids(['A', 'B', 'C']), ids(['C', 'A', 'B']));
  });

  test('Dado um livro gravado, quando edito, marco e movo uma batida, então o '
      'id dela não muda, e volta igual do disco', () {
    final tmp = Directory.systemTemp.createTempSync('quill-batidas-');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final book = Book.fromJson(
      _v2(
        chapters: [
          _chapter('c1', [_beat('Ana desce'), _beat('Fim')]),
          _chapter('c2', []),
        ],
      ),
    );
    final c1 = book.findAny('c1')!, id = c1.beats.first.id;
    editBeat(c1, 0, 'Ana sobe');
    toggleBeat(c1, 0);
    moveBeat(book, fromId: 'c1', from: 0, toId: 'c2', to: 0);
    writeBook(tmp.path, book);

    final raw = jsonDecode(
      File('${tmp.path}/$bookFileName').readAsStringSync(),
    ) as Map<String, Object?>;
    expect(raw['versao'], 3);
    final back = readBook(tmp.path).findAny('c2')!.beats.single;
    expect((back.id, back.text, back.done), (id, 'Ana sobe', true));
  });

  test('Dado ids repetidos no arquivo, quando leio, então a primeira fica com '
      'o id, e a outra ganha um novo', () {
    final ids = _ids(
      Book.fromJson(
        _v2(
          chapters: [
            _chapter('c1', [_beat('A', id: 'x'), _beat('B', id: 'x')]),
          ],
        ),
      ),
    );
    expect(ids.first, 'x');
    expect(ids.last, isNot('x'));
  });

  test('Dado uma batida que já usa o id tirado do texto de outra, quando leio, '
      'então a outra ganha um diferente', () {
    Book read(List<Map<String, Object?>> beats) =>
        Book.fromJson(_v2(chapters: [_chapter('c1', beats)]));
    final derived = _ids(read([_beat('A')])).single;
    final ids = _ids(read([_beat('A'), _beat('Mudou', id: derived)]));
    expect(ids.last, derived);
    expect(ids.first, isNot(derived));
  });

  test('Dado batidas novas, quando as crio, então cada uma tem o seu id', () {
    final ids = {for (var i = 0; i < 1000; i++) Beat('igual').id};
    expect(ids, hasLength(1000));
  });

  test('Dado uma batida apagada, quando desfaço, então ela volta com o id', () {
    final c = BookNode(
      id: 'c',
      kind: BookNodeKind.chapter,
      title: 'c',
      beats: [Beat('A')],
    );
    final id = c.beats.single.id;
    insertBeat(c, 0, removeBeat(c, 0)!);
    expect(c.beats.single.id, id);
  });
}
