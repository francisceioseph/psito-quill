// As linhas do livro: o título de uma seção, um capítulo e um texto solto, e
// os nomes que elas dizem.
import 'package:flutter/material.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/merge.dart';

import '../../l10n/gen/app_localizations.dart';
import '../pending.dart';
import '../theme.dart';
import 'doc_state.dart';
import 'plan_sheet.dart';

String kindLabel(AppLocalizations l10n, NoteKind k) => switch (k) {
  NoteKind.character => l10n.kindCharacter,
  NoteKind.place => l10n.kindPlace,
  NoteKind.faction => l10n.kindFaction,
  NoteKind.term => l10n.kindTerm,
  NoteKind.timeline => l10n.kindTimeline,
};

class BookSection extends StatelessWidget {
  const BookSection(this.title, {super.key, this.action});
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 4, 0),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(color: Theme.of(context).colorScheme.primary),
              ),
            ),
          ),
          ?action,
        ],
      ),
    ),
  );
}

/// O estado pela forma, e não pela cor: vazio, pela metade, feito. O nome está
/// escrito na linha.
IconData _statusIcon(ChapterStatus s) => switch (s) {
  ChapterStatus.draft => Icons.radio_button_unchecked,
  ChapterStatus.revision => Icons.contrast,
  ChapterStatus.done => Icons.check_circle,
};

class ChapterTile extends StatelessWidget {
  const ChapterTile({
    super.key,
    required this.node,
    required this.plan,
    required this.state,
    required this.words,
    required this.onTap,
    this.onLongPress,
    this.loose = false,
  });
  final BookNode node;

  /// O da cópia, com o que se mudou aqui.
  final NodePlan plan;
  final DocState state;
  final int words;

  /// Fora do manuscrito: o computador não conta as palavras nem o estado dele.
  final bool loose;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context), colors = theme.colorScheme;
    final beats = plan.beats;
    final color = labelColor(colors, node.label);
    final about = [
      ?docStateText(l10n, state),
      if (!loose) statusLabel(l10n, plan.status),
      if (!loose || words > 0) l10n.words(words),
      if (beats.isNotEmpty)
        l10n.beatsProgress(beats.where((b) => b.done).length, beats.length),
      if (node.comments > 0) l10n.commentCount(node.comments),
    ].join(' · ');
    return ListTile(
      onTap: onTap,
      onLongPress: onLongPress,
      title: Text(node.title),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (plan.synopsis.isNotEmpty)
            Text(plan.synopsis, maxLines: 2, overflow: TextOverflow.ellipsis),
          if (about.isNotEmpty)
            Text(
              about,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          if (color != null)
            Icon(
              Icons.bookmark,
              size: 20,
              color: color,
              semanticLabel: l10n.colorLabel(
                [
                  l10n.colorRed,
                  l10n.colorOrange,
                  l10n.colorGreen,
                  l10n.colorBlue,
                  l10n.colorPurple,
                ][node.label!],
              ),
            ),
          if (!loose)
            ExcludeSemantics(
              child: Icon(
                _statusIcon(plan.status),
                size: 20,
                color: plan.status == ChapterStatus.done
                    ? colors.primary
                    : colors.outline,
              ),
            ),
        ],
      ),
    );
  }
}
