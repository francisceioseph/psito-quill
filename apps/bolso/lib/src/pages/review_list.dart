// "O que falta rever" (D-161): a fila inteira, com filtro, e os lotes que a IA
// juntou, que se decidem de uma vez.
import 'package:flutter/material.dart';
import 'package:psito_quill_book/review.dart';

import '../../l10n/gen/app_localizations.dart';
import '../theme.dart';
import 'parts.dart';
import 'review_card.dart';
import 'review_session.dart';
import 'when_text.dart';

enum _Filter { all, suggestions, comments }

/// Abre a lista. [onPick] vai a uma; [canDecide]: o computador sabe das
/// sugestões.
Future<void> showReviewList(
  BuildContext context, {
  required ReviewSession session,
  required bool canDecide,
  required ValueChanged<ReviewEntry> onPick,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.78,
    ),
    child: _ReviewList(session, canDecide, onPick),
  ),
);

class _ReviewList extends StatefulWidget {
  const _ReviewList(this.session, this.canDecide, this.onPick);
  final ReviewSession session;
  final bool canDecide;
  final ValueChanged<ReviewEntry> onPick;

  @override
  State<_ReviewList> createState() => _ReviewListState();
}

class _ReviewListState extends State<_ReviewList> {
  _Filter _filter = _Filter.all;

  /// Decidir um lote fecha a lista: o cartão mostra o que vem depois.
  void _lot(List<SuggestionEntry> all, Verdict v, String say) {
    Navigator.pop(context);
    widget.session.verdict(all, v, say);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), s = widget.session;
    final colors = Theme.of(context).colorScheme;
    final suggestions = s.suggestions.toList(), talks = s.talks.toList();
    final lots = <String, List<SuggestionEntry>>{};
    for (final e in suggestions) {
      final lot = e.suggestion.item.lot;
      if (lot.isNotEmpty) (lots[lot] ??= []).add(e);
    }
    lots.removeWhere((_, all) => all.length < 2);
    final shown = switch (_filter) {
      _Filter.all => s.left,
      _Filter.suggestions => suggestions,
      _Filter.comments => talks,
    };
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      children: [
        Semantics(
          header: true,
          child: Text(l10n.reviewListTitle, style: bookTitleStyle(colors, 24)),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (f, label) in [
              (_Filter.all, l10n.reviewAll(s.left.length)),
              (_Filter.suggestions, l10n.reviewSuggestions(suggestions.length)),
              (_Filter.comments, l10n.reviewComments(talks.length)),
            ])
              Semantics(
                selected: f == _filter,
                inMutuallyExclusiveGroup: true,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    backgroundColor: f == _filter
                        ? colors.primary
                        : colors.secondaryContainer,
                    foregroundColor: f == _filter
                        ? colors.onPrimary
                        : colors.onSecondaryContainer,
                  ),
                  onPressed: () => setState(() => _filter = f),
                  child: Text(label),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (widget.canDecide && _filter != _Filter.comments)
          for (final MapEntry(key: name, value: all) in lots.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Floating(
                radius: 20,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.reviewLot(name),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            l10n.reviewLotCount(all.length),
                            style: TextStyle(
                              fontSize: 14,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      Wrap(
                        children: [
                          TextButton(
                            onPressed: () => _lot(
                              all,
                              Verdict.accept,
                              l10n.reviewLotAccepted,
                            ),
                            child: Text(l10n.reviewAccept),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: colors.onSurface,
                            ),
                            onPressed: () => _lot(
                              all,
                              Verdict.reject,
                              l10n.reviewLotRejected,
                            ),
                            child: Text(l10n.reviewReject),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        for (final e in shown) _row(l10n, colors, e),
        if (_filter != _Filter.suggestions && s.resolved.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 20, bottom: 4),
            child: Semantics(
              header: true,
              child: Text(
                l10n.reviewResolvedOnes,
                style: TextStyle(fontSize: 13, color: colors.onSurfaceVariant),
              ),
            ),
          ),
          for (final e in s.resolved) _row(l10n, colors, e),
        ],
      ],
    );
  }

  Widget _row(AppLocalizations l10n, ColorScheme colors, ReviewEntry e) {
    final (icon, name, color) = faceOf(e, l10n, colors);
    final (text, sub) = switch (e) {
      TalkEntry(:final thread) => (
        thread.root.key.text,
        [
          thread.root.key.author.isEmpty
              ? l10n.commentYou
              : reviewAuthor(thread.root.key.author),
          if (DateTime.tryParse(thread.root.key.date) case final at?)
            whenText(l10n, at),
        ].join(' · '),
      ),
      SuggestionEntry(:final suggestion) => (
        suggestion.item.added.isEmpty
            ? l10n.reviewGoes(shownText(suggestion.item.removed, l10n))
            : shownText(suggestion.item.added, l10n),
        [
          name,
          if (suggestion.item.comment.isNotEmpty) suggestion.item.comment,
        ].join(' · '),
      ),
    };
    return Semantics(
      button: true,
      child: InkWell(
        onTap: () {
          Navigator.pop(context);
          widget.onPick(e);
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.outlineVariant)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 14,
            children: [
              Icon(icon, size: 22, color: color),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: bookTitleStyle(colors, 17),
                    ),
                    Text(
                      sub,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
