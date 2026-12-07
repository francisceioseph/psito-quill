// As batidas pelo BookController (Etapa 13, D-112): cada mudança grava o
// `livro.json` (de forma atômica) e sobe a `revision` uma vez.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book_controller.dart';
import 'package:psito_quill/src/kit/fake/fake_quill_kit.dart';

void main() {
  late Directory tmp;
  late FakeQuillKit kit;
  late BookController books;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('quill-batidas-');
    kit = FakeQuillKit();
    books = BookController(kit);
  });
  tearDown(() {
    books.dispose();
    tmp.deleteSync(recursive: true);
  });

  List<Object?> gravadas(String dir) {
    final j = jsonDecode(
      File('$dir/livro.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final arvore = j['arvore'] as List<Object?>;
    return [
      for (final n in arvore)
        for (final b in ((n as Map)['batidas'] as List<Object?>? ?? const []))
          '${(b as Map)['texto']}${b['feita'] == true ? ' ✓' : ''}',
    ];
  }

  test('Quando escrevo no "Nova batida" e aperto Enter, então a batida entra '
      'no fim e o livro.json é gravado', () async {
    final dir = '${tmp.path}/L.psitobook';
    await books.create(dir, 'L', firstChapter: 'O Poço');
    final c = books.book!.chapters.single;
    final r0 = books.revision;
    expect(books.addBeat(c.id, 'A descida'), isTrue);
    expect(books.addBeat(c.id, 'O fundo'), isTrue);
    expect(books.revision, r0 + 2);
    expect(gravadas(dir), ['A descida', 'O fundo']);
    books.toggleBeat(c.id, 0);
    expect(gravadas(dir), ['A descida ✓', 'O fundo']);
    books.editBeat(c.id, 1, 'O fundo de pedra');
    books.nudgeBeat(c.id, 1, up: true);
    expect(gravadas(dir), ['O fundo de pedra', 'A descida ✓']);
  });

  test('Quando removo uma batida e aperto "Desfazer", então ela volta no '
      'mesmo lugar', () async {
    final dir = '${tmp.path}/L.psitobook';
    await books.create(dir, 'L', firstChapter: 'O Poço');
    final c = books.book!.chapters.single;
    for (final t in ['a', 'b', 'c']) {
      books.addBeat(c.id, t);
    }
    books.toggleBeat(c.id, 1);
    final undo = books.removeBeat(c.id, 1);
    expect(gravadas(dir), ['a', 'c']);
    expect(undo, isNotNull);
    undo!();
    expect(gravadas(dir), ['a', 'b ✓', 'c']);
  });

  test('mover uma batida entre capítulos grava os dois', () async {
    final dir = '${tmp.path}/L.psitobook';
    await books.create(dir, 'L', firstChapter: 'Seis');
    final seis = books.book!.chapters.single;
    final sete = await books.addChapter('Sete', afterId: seis.id);
    books.addBeat(seis.id, 'x');
    books.addBeat(sete.id, 'a');
    expect(books.moveBeat(seis.id, 0, sete.id, 0), isTrue);
    expect(seis.beats, isEmpty);
    expect(gravadas(dir), ['x', 'a']);
  });
}
