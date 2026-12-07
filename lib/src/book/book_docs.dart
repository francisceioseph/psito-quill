// Os documentos do livro numa lista só (Etapa 13, a classe 1): os
// capítulos, os rascunhos, a referência e as notas. A busca única (a paleta)
// acha um pelo nome; o manuscrito continua sendo só o `Book.chapters`.
import 'book.dart';
import 'book_io.dart' show accentFold;

/// Um documento do livro: o tipo, o título (o nome, numa nota), os outros
/// nomes (os apelidos de uma nota) e o caminho absoluto.
typedef BookDocEntry = ({
  BookDocKind kind,
  String id,
  String title,
  List<String> aliases,
  String path,
});

/// Todos os documentos do livro [book] na pasta [dir], na ordem: o
/// manuscrito, os rascunhos, a referência e as notas.
List<BookDocEntry> bookDocs(Book book, String dir) => [
  for (final c in book.chapters)
    if (c.file != null)
      (
        kind: BookDocKind.chapter,
        id: c.id,
        title: c.title,
        aliases: const <String>[],
        path: '$dir/${c.file}',
      ),
  for (final d in book.drafts)
    if (d.file != null)
      (
        kind: BookDocKind.draft,
        id: d.id,
        title: d.title,
        aliases: const <String>[],
        path: '$dir/${d.file}',
      ),
  for (final r in book.references)
    if (r.file != null)
      (
        kind: BookDocKind.reference,
        id: r.id,
        title: r.title,
        aliases: const <String>[],
        path: '$dir/${r.file}',
      ),
  for (final n in book.notes)
    (
      kind: BookDocKind.note,
      id: n.id,
      title: n.name,
      aliases: n.aliases,
      path: '$dir/${n.file}',
    ),
];

String _fold(String s) {
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    b.write(accentFold[ch] ?? ch);
  }
  return b.toString();
}

/// Os de [docs] cujo título ou apelido tem [query] (sem acento nem
/// maiúscula), até [limit]. Vazio: nenhum.
List<BookDocEntry> matchBookDocs(
  List<BookDocEntry> docs,
  String query, {
  int limit = 8,
}) {
  final q = _fold(query.trim());
  if (q.isEmpty) return const [];
  return [
    for (final d in docs)
      if (_fold(d.title).contains(q) ||
          d.aliases.any((a) => _fold(a).contains(q)))
        d,
  ].take(limit).toList();
}
