// As batidas de cada capítulo (Etapa 13, D-112): as regras puras do
// `beats.dart`, sem tela nem disco.
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/beats.dart';
import 'package:psito_quill/src/book/book.dart';

BookNode _cap(String id, List<String> beats, {int done = 0}) => BookNode(
  id: id,
  kind: BookNodeKind.chapter,
  title: id,
  beats: [
    for (var i = 0; i < beats.length; i++) Beat(beats[i], done: i < done),
  ],
);

List<String> _texts(BookNode n) => [for (final b in n.beats) b.text];

void main() {
  group('a contagem', () {
    test('Dado um capítulo com 5 batidas e 3 feitas, então a contagem é '
        '"3/5"; uma parte não tem contagem', () {
      final c = _cap('c7', ['a', 'b', 'c', 'd', 'e'], done: 3);
      expect(beatProgress(c), (done: 3, total: 5));
      expect(beatCountLabel(c), '3/5');
      final parte = BookNode(id: 'p', kind: BookNodeKind.part, title: 'P');
      expect(beatProgress(parte), isNull);
      expect(beatCountLabel(parte), isNull);
      // Um capítulo sem batidas também não mostra nada.
      expect(beatCountLabel(_cap('c1', const [])), isNull);
    });
  });

  group('beats.dart', () {
    test('adicionar, marcar, editar, remover, subir, descer', () {
      final c = _cap('c7', ['a', 'b']);
      addBeat(c, '  c  ');
      expect(_texts(c), ['a', 'b', 'c']);
      // Um texto vazio não entra.
      addBeat(c, '   ');
      expect(c.beats, hasLength(3));

      toggleBeat(c, 1);
      expect(c.beats[1].done, isTrue);
      toggleBeat(c, 1);
      expect(c.beats[1].done, isFalse);

      editBeat(c, 0, 'A descida');
      expect(c.beats.first.text, 'A descida');
      // Editar para vazio não apaga: quem apaga é o remover.
      editBeat(c, 0, '  ');
      expect(c.beats.first.text, 'A descida');

      final removed = removeBeat(c, 1);
      expect(removed?.text, 'b');
      expect(_texts(c), ['A descida', 'c']);
      // O "Desfazer" põe de volta no mesmo lugar.
      insertBeat(c, 1, removed!);
      expect(_texts(c), ['A descida', 'b', 'c']);

      expect(nudgeBeat(c, 2, up: true), 1);
      expect(_texts(c), ['A descida', 'c', 'b']);
      expect(nudgeBeat(c, 0, up: false), 1);
      expect(_texts(c), ['c', 'A descida', 'b']);
      // Nas pontas, não anda.
      expect(nudgeBeat(c, 0, up: true), 0);
      expect(nudgeBeat(c, 2, up: false), 2);
      expect(_texts(c), ['c', 'A descida', 'b']);
      // Fora da lista, nada.
      expect(removeBeat(c, 9), isNull);
    });

    test('mover para outro capítulo na posição 2; mover para o mesmo capítulo '
        'é reordenar', () {
      final c6 = _cap('c6', ['x', 'y']);
      final c7 = _cap('c7', ['a', 'b', 'c']);
      final book = Book(title: 'L', nodes: [c6, c7]);
      expect(moveBeat(book, fromId: 'c6', from: 0, toId: 'c7', to: 2), isTrue);
      expect(_texts(c6), ['y']);
      expect(_texts(c7), ['a', 'b', 'x', 'c']);
      // O mesmo capítulo: o índice é o da lista antes de tirar.
      expect(moveBeat(book, fromId: 'c7', from: 0, toId: 'c7', to: 3), isTrue);
      expect(_texts(c7), ['b', 'x', 'a', 'c']);
      // Para uma parte, ou de um id que não existe: nada muda.
      book.nodes.add(BookNode(id: 'p', kind: BookNodeKind.part, title: 'P'));
      expect(moveBeat(book, fromId: 'c7', from: 0, toId: 'p', to: 0), isFalse);
      expect(moveBeat(book, fromId: 'zz', from: 0, toId: 'c7', to: 0), isFalse);
      expect(_texts(c7), ['b', 'x', 'a', 'c']);
    });
  });

  group('parseBeats', () {
    test('"## Cap 7 – O Poço" com uma lista de 5 itens dá 5 batidas para o '
        'título "O Poço"; `- [x]` dá uma batida feita; um título sem lista dá '
        'zero batidas', () {
      const md = '''
# Batidas do Dustland

## Cap 7 – O Poço
- A descida: 40 nós, sem Poeira
- [x] Ana acha o rádio
* Teo hesita
- [ ] O cabo arrebenta
1. Eles sobem sem a carga

## Cap 8: A Torre

Só um parágrafo solto, sem lista.

## Epílogo
- O fim
''';
      final groups = parseBeats(md);
      expect(
        [for (final g in groups) g.title],
        ['O Poço', 'A Torre', 'Epílogo'],
      );
      expect(groups[0].number, 7);
      expect(groups[1].number, 8);
      expect(groups[2].number, isNull);
      expect(
        [for (final b in groups[0].beats) b.text],
        [
          'A descida: 40 nós, sem Poeira',
          'Ana acha o rádio',
          'Teo hesita',
          'O cabo arrebenta',
          'Eles sobem sem a carga',
        ],
      );
      expect(
        [for (final b in groups[0].beats) b.done],
        [false, true, false, false, false],
      );
      expect(groups[1].beats, isEmpty);
      expect(groups[2].beats.single.text, 'O fim');
    });
  });
}
