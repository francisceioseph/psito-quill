import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/gen/app_localizations.dart';
import '../book/book.dart';
import '../book/book_controller.dart';
import 'organisms/notes_panel.dart' show noteKindIcon;

/// O nome de um documento do livro na aba e na janela (D-113, a classe 1):
/// o capítulo e a referência pelo título, o rascunho como "Rascunho · O fim
/// na torre", a nota pelo nome. null fora do livro.
String? bookDocTitle(AppLocalizations l10n, BookDoc? d) => switch (d?.kind) {
  null => null,
  BookDocKind.draft => l10n.draftTab(d!.title),
  _ => d!.title,
};

/// O ícone do tipo de um documento do livro, na aba (D-113, D-114): o
/// rascunho, a referência e a nota pelo tipo dela; null: o comum.
IconData? bookDocIcon(BookController books, BookDoc? d) => switch (d?.kind) {
  BookDocKind.draft => Symbols.edit_note_rounded,
  BookDocKind.reference => Symbols.auto_stories_rounded,
  BookDocKind.note => noteKindIcon(books.noteById(d!.id)!.kind),
  _ => null,
};
