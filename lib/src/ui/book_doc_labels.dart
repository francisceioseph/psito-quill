import '../../l10n/gen/app_localizations.dart';
import '../book/book.dart';

/// O nome de um documento do livro na aba e na janela (D-113, a classe 1):
/// o capítulo e a referência pelo título, o rascunho como "Rascunho · O fim
/// na torre", a nota pelo nome. null fora do livro.
String? bookDocTitle(AppLocalizations l10n, BookDoc? d) => switch (d?.kind) {
  null => null,
  BookDocKind.draft => l10n.draftTab(d!.title),
  _ => d!.title,
};
