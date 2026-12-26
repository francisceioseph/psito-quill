// Onde está o que se escreveu num texto (D-137): só aqui, a caminho ou já no
// computador. Sempre à vista, debaixo do título.
import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';
import '../pending.dart';

class DocTitle extends StatelessWidget {
  const DocTitle(
    this.title, {
    super.key,
    required this.library,
    required this.folder,
    required this.id,
  });
  final String title, folder, id;
  final Library library;

  @override
  Widget build(BuildContext context) {
    // Um livro posto à mão não tem para onde ir.
    if (!library.isLinked(folder)) return Text(title);
    final l10n = AppLocalizations.of(context), theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        ListenableBuilder(
          listenable: library.pending,
          builder: (context, _) => Text(
            docStateText(l10n, library.pending.stateOf(folder, id)),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

String docStateText(AppLocalizations l10n, DocState s) => switch (s) {
  DocState.here => l10n.docHere,
  DocState.going => l10n.docGoing,
  DocState.there => l10n.docThere,
};
