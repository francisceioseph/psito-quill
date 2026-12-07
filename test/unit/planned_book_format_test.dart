// O formato do livro planejado (Etapa 13, D-111): as batidas, os rascunhos,
// a referência e as fichas das notas no `livro.json`; e a mesma classe (o
// livro é mais que a árvore): o que percorre o manuscrito continua vendo só
// os capítulos.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/chapter_files.dart';
import 'package:psito_quill/src/book/goals.dart';

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('quill-planejado-'));
  tearDown(() => tmp.deleteSync(recursive: true));

  BookNode cap(String id, String title, String file, {int words = 0}) =>
      BookNode(
        id: id,
        kind: BookNodeKind.chapter,
        title: title,
        file: file,
        words: words,
      );

  test('Dado um livro.json da versão 1 (de antes da Etapa 13), quando leio, '
      'então as batidas, os rascunhos, a referência e as notas estão vazios, '
      'e a árvore é a mesma', () {
    final antigo = {
      'formato': 'psito-quill-livro',
      'versao': 1,
      'titulo': 'Dustland',
      'arvore': [
        {
          'id': 'p1',
          'tipo': 'parte',
          'titulo': 'Parte I',
          'filhos': [
            {
              'id': 'c1',
              'tipo': 'capitulo',
              'titulo': 'A Poeira',
              'arquivo': 'capitulos/001-a-poeira.odt',
              'status': 'draft',
            },
          ],
        },
        {
          'id': 'c2',
          'tipo': 'capitulo',
          'titulo': 'O Poço',
          'arquivo': 'capitulos/002-o-poco.odt',
          'status': 'done',
        },
      ],
    };
    final book = Book.fromJson(antigo);
    expect([for (final c in book.chapters) c.id], ['c1', 'c2']);
    expect(book.nodes.first.children.single.title, 'A Poeira');
    expect(book.drafts, isEmpty);
    expect(book.references, isEmpty);
    expect(book.notes, isEmpty);
    for (final c in book.chapters) {
      expect(c.beats, isEmpty);
    }
    // Gravar sempre escreve a versão nova.
    expect(book.toJson()['versao'], Book.formatVersion);
    expect(Book.formatVersion, greaterThan(1));
  });

  test('Dado um livro com batidas, rascunhos, referência e notas, quando '
      'gravo e leio, então tudo volta igual (ida e volta)', () {
    final dir = tmp.path;
    final c7 = cap('c7', 'O Poço', 'capitulos/007-o-poco.odt')
      ..beats.addAll([
        Beat('A descida: 40 nós, sem Poeira', done: true),
        Beat('Ana acha o rádio'),
      ]);
    final book = Book(
      title: 'Dustland',
      nodes: [c7],
      drafts: [cap('r1', 'O fim na torre', 'rascunhos/o-fim-na-torre.odt')],
      references: [
        cap('f1', 'Bíblia', 'referencia/biblia.odt')..pinned = true,
        cap('f2', 'Tom', 'referencia/tom.odt'),
      ],
      notes: [
        BookNote(
          id: 'n1',
          name: 'Ana Ruiz',
          kind: NoteKind.character,
          aliases: const ['Ana', 'a Ruiva'],
          file: 'notas/ana-ruiz.odt',
        ),
        BookNote(
          id: 'n2',
          name: 'Poço Fundo',
          kind: NoteKind.place,
          file: 'notas/poco-fundo.odt',
        ),
      ],
    );
    book.drafts.single.beats.add(Beat('Ela sobe sozinha'));
    writeBook(dir, book);
    final raw = jsonDecode(
      File('$dir/$bookFileName').readAsStringSync(),
    ) as Map<String, Object?>;
    expect(raw['versao'], Book.formatVersion);
    expect((raw['rascunhos'] as List).single, containsPair('id', 'r1'));
    expect((raw['referencia'] as List).first, containsPair('fixa', true));
    expect(
      (raw['notas'] as List).first,
      containsPair('apelidos', ['Ana', 'a Ruiva']),
    );

    final back = readBook(dir);
    final b7 = back.chapters.single;
    expect(
      [for (final b in b7.beats) (b.text, b.done)],
      [('A descida: 40 nós, sem Poeira', true), ('Ana acha o rádio', false)],
    );
    expect(back.drafts.single.title, 'O fim na torre');
    expect(back.drafts.single.file, 'rascunhos/o-fim-na-torre.odt');
    expect(back.drafts.single.beats.single.text, 'Ela sobe sozinha');
    expect(
      [for (final r in back.references) (r.id, r.pinned)],
      [('f1', true), ('f2', false)],
    );
    expect(back.notes, hasLength(2));
    final ana = back.notes.first;
    expect(ana.id, 'n1');
    expect(ana.name, 'Ana Ruiz');
    expect(ana.kind, NoteKind.character);
    expect(ana.aliases, ['Ana', 'a Ruiva']);
    expect(ana.file, 'notas/ana-ruiz.odt');
    expect(back.notes.last.kind, NoteKind.place);
    // Um id novo não repete nenhum das listas novas.
    final id = newNodeId(back);
    expect({'c7', 'r1', 'f1', 'f2', 'n1', 'n2'}.contains(id), isFalse);
    // O achar por id passa pelas listas novas (renomear um rascunho).
    expect(back.findAny('r1')?.title, 'O fim na torre');
    expect(back.findAny('f2')?.title, 'Tom');
    expect(back.find('r1'), isNull, reason: 'a árvore é só o manuscrito');
  });

  test('Dado um rascunho e uma referência, então o Book.chapters, o '
      'Book.words e a meta do dia não os contam (o defeito 4)', () {
    final c1 = cap('c1', 'A Poeira', 'capitulos/001-a-poeira.odt', words: 1000);
    final r1 = cap('r1', 'O fim', 'rascunhos/o-fim.odt', words: 400);
    final f1 = cap('f1', 'Bíblia', 'referencia/biblia.odt', words: 7000);
    final book = Book(title: 'D', nodes: [c1], drafts: [r1], references: [f1]);
    expect([for (final c in book.chapters) c.id], ['c1']);
    expect(book.words, 1000);
    final log = GoalLog();
    log.roll(book, DateTime(2026, 12, 7, 9));
    r1.words = 900;
    f1.words = 7500;
    c1.words = 1100;
    expect(log.written(book), 100);
    expect(log.adopt(book), isFalse, reason: 'a base não ganha o rascunho');
    expect(log.base.keys, ['c1']);
  });

  test('Dado um rascunho sem número, quando o acerto do D-100 passa, então '
      'ele não é renumerado nem movido (a classe 1)', () {
    final dir = tmp.path;
    Directory('$dir/rascunhos').createSync();
    Directory('$dir/capitulos').createSync();
    File('$dir/rascunhos/o-fim-na-torre.odt').writeAsStringSync('x');
    File('$dir/capitulos/001-a-poeira.odt').writeAsStringSync('x');
    final r1 = cap('r1', 'O fim, outro título', 'rascunhos/o-fim-na-torre.odt');
    final f1 = cap('f1', 'Bíblia nova', 'referencia/biblia.odt');
    final book = Book(
      title: 'D',
      nodes: [cap('c1', 'A Poeira', 'capitulos/001-a-poeira.odt')],
      drafts: [r1],
      references: [f1],
    );
    final renames = pendingFileRenames(book, dir: dir, isBusy: (_) => false);
    expect(renames, isEmpty);
    expect(findByNumber(dir, 'rascunhos/o-fim-na-torre.odt'), isNull);
    // O próximo número de capítulo não olha os rascunhos.
    expect(newChapterFile(dir, 'Novo'), 'capitulos/002-novo.odt');
  });
}
