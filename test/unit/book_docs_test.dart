// A paleta (a busca única) acha os documentos do livro pelo nome (Etapa 13,
// a classe 1): os capítulos, os rascunhos, a referência e as notas.
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_docs.dart';

void main() {
  test('A paleta acha a referência e as notas pelo nome, sem acento nem '
      'maiúscula (a classe 1)', () {
    final book = Book(
      title: 'D',
      nodes: [
        BookNode(
          id: 'c1',
          kind: BookNodeKind.chapter,
          title: 'O Poço',
          file: 'capitulos/001-o-poco.odt',
        ),
      ],
      drafts: [
        BookNode(
          id: 'r1',
          kind: BookNodeKind.chapter,
          title: 'O fim na torre',
          file: 'rascunhos/o-fim.odt',
        ),
      ],
      references: [
        BookNode(
          id: 'f1',
          kind: BookNodeKind.chapter,
          title: 'Bíblia',
          file: 'referencia/biblia.odt',
        ),
      ],
      notes: [
        BookNote(
          id: 'n1',
          name: 'Ana Ruiz',
          aliases: const ['a Ruiva'],
          file: 'notas/ana-ruiz.odt',
        ),
      ],
    );
    final all = bookDocs(book, '/l');
    expect(all.map((d) => d.kind), [
      BookDocKind.chapter,
      BookDocKind.draft,
      BookDocKind.reference,
      BookDocKind.note,
    ]);
    expect(
      matchBookDocs(all, 'biblia').single.path,
      '/l/referencia/biblia.odt',
    );
    expect(matchBookDocs(all, 'RUIVA').single.title, 'Ana Ruiz');
    expect(matchBookDocs(all, 'po').map((d) => d.title), ['O Poço']);
    expect(matchBookDocs(all, ''), isEmpty);
  });
}
