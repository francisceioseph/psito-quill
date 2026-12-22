// O livro de quem escreve de verdade: três partes, 42 capítulos com títulos
// curtos e longos, status e rótulos misturados, batidas, rascunhos, a Bíblia
// fixa e notas de vários tipos. Texto original, só para os testes. As telas
// (`writer_screens_test`) e os cenários de livro longo usam este.
import 'dart:io';

import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';

import 'odt_stub.dart';

const _titles = [
  'A poeira', 'O poço', 'A balsa', 'O que o mapa não mostra',
  'A mulher que consertava rádios', 'Sal', 'Trinta e nove nós',
  'O dia em que o vento parou de soprar sobre a cidade velha',
  'A pedra trabalhada', 'Teo confessa', 'A feira das coisas perdidas',
  'Ferrugem', 'O guarda-livros', 'Dois pães', //
];

String _slug(int n) => 'capitulos/${'$n'.padLeft(3, '0')}-cap.odt';

BookNode _chapter(int n) => BookNode(
  id: 'c$n',
  kind: BookNodeKind.chapter,
  title: n <= _titles.length
      ? _titles[n - 1]
      : '${_titles[(n * 5) % _titles.length]} ($n)',
  file: _slug(n),
  status: n < 15
      ? ChapterStatus.done
      : n < 28
      ? ChapterStatus.revision
      : ChapterStatus.draft,
  label: n % 4 == 0 ? n % 6 : null,
  words: 2100 + (n * 397) % 2600,
  comments: n % 9 == 0 ? 3 : 0,
  synopsis: n % 3 == 0
      ? 'Ana descobre que a água do poço não vem de baixo, e Teo mente sobre '
            'onde esteve na noite da tempestade.'
      : '',
  scenes: [for (var i = 0; i < n % 4; i++) 'A cena ${i + 1} começa na estrada'],
  beats: [
    for (var i = 0; i < n % 6; i++)
      Beat(
        [
          'Chegam à boca do poço',
          'Teo confessa o que fez na noite da tempestade, e [[Ana Ruiz]] não '
              'acredita',
          'A descida',
          'No fundo, a pedra trabalhada',
          'A corda é cortada',
        ][i],
        done: i < 2,
      ),
  ],
);

/// Grava o livro em [parent] e devolve a pasta dele.
String writeWriterBook(String parent) {
  final dir = '$parent/Terra de Poeira.psitobook';
  createBookDir(dir);
  for (final d in ['notas', 'rascunhos', 'referencia']) {
    Directory('$dir/$d').createSync(recursive: true);
  }
  for (var n = 1; n <= 42; n++) {
    writeOdtStub('$dir/${_slug(n)}', [
      'A poeira subia da estrada, e Ana Ruiz contou os passos até o poço.',
      // Umas 3 mil palavras: a contagem é a do texto, não a do livro.json.
      for (var i = 0; i < 250 + n * 5; i++)
        'O capítulo $n seguia devagar, como quem não quer chegar.',
    ]);
  }
  const notes = [
    ('Ana Ruiz', NoteKind.character, ['Ana', 'a Viajante']),
    ('Teo', NoteKind.character, <String>[]),
    ('Dona Celestina do Vale Encoberto', NoteKind.character, ['Celestina']),
    ('O Poço', NoteKind.place, <String>[]),
    ('A Companhia', NoteKind.faction, <String>[]),
    ('Poeira', NoteKind.term, <String>[]),
    ('Antes da história', NoteKind.timeline, <String>[]),
  ];
  for (final (i, n) in notes.indexed) {
    writeOdtStub('$dir/notas/n$i.odt', ['${n.$1} mora perto do poço.']);
  }
  BookNode loose(String id, String title, String folder, {bool pin = false}) {
    writeOdtStub('$dir/$folder/$id.odt', [title]);
    return BookNode(
      id: id,
      kind: BookNodeKind.chapter,
      title: title,
      file: '$folder/$id.odt',
      words: 830,
      pinned: pin,
    );
  }

  BookNode part(String id, String title, int from, int to) => BookNode(
    id: id,
    kind: BookNodeKind.part,
    title: title,
    children: [for (var n = from; n <= to; n++) _chapter(n)],
  );
  writeBook(
    dir,
    Book(
        title: 'Terra de Poeira',
        nodes: [
          part('p1', 'Parte um: A estrada', 1, 14),
          part('p2', 'Parte dois: O poço', 15, 28),
          part('p3', 'Parte três: A cidade velha', 29, 42),
        ],
      )
      ..drafts.addAll([
        loose('r1', 'O fim na torre', 'rascunhos'),
        loose('r2', 'Prólogo que talvez não entre no livro', 'rascunhos'),
      ])
      ..references.add(loose('b1', 'A Bíblia', 'referencia', pin: true))
      ..notes.addAll([
        for (final (i, n) in notes.indexed)
          BookNote(
            id: 'n$i',
            name: n.$1,
            kind: n.$2,
            aliases: n.$3,
            file: 'notas/n$i.odt',
          ),
      ]),
  );
  return dir;
}
