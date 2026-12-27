// As linhas do livro: o título de uma seção, um capítulo e um texto solto, e
// os nomes que elas dizem.
import 'dart:math';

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

/// O alto do livro: o nome dele, o que está embaixo, e o menu do canto.
class BookHeader extends StatelessWidget {
  const BookHeader({
    super.key,
    required this.title,
    this.about,
    required this.action,
  });
  final String title;
  final Widget? about;
  final Widget action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 16, 12, 0),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: bookTitleStyle(
                    Theme.of(context).colorScheme,
                    32,
                  ).copyWith(height: 1.19),
                ),
              ),
              ?about,
            ],
          ),
        ),
        action,
      ],
    ),
  );
}

class BookSection extends StatelessWidget {
  const BookSection(this.title, {super.key, this.action});
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 14, 12, 2),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: TextStyle(
                fontSize: 13,
                height: 1.54,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
        ?action,
      ],
    ),
  );
}

/// Uma linha da lista: o título com a letra do livro, e uma frase embaixo.
class BookRow extends StatelessWidget {
  const BookRow({
    super.key,
    this.leading,
    required this.title,
    this.about = '',
    this.trailing,
    required this.onTap,
    this.onLongPress,
  });
  final Widget? leading, trailing;
  final String title, about;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 58),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
              child: Row(
                spacing: 14,
                children: [
                  ?leading,
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: bookTitleStyle(colors, 18)),
                        if (about.isNotEmpty)
                          Text(
                            about,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.43,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// O estado pela forma, e não pela cor: tracejado (sem texto), vazio (rascunho),
/// pela metade (revisão) e feito. O leitor de tela diz o nome.
class StatusMark extends StatelessWidget {
  const StatusMark(this.status, {super.key, this.empty = false});
  final ChapterStatus status;
  final bool empty;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bare = empty && status == ChapterStatus.draft;
    return Semantics(
      label: bare ? l10n.statusEmpty : statusLabel(l10n, status),
      child: CustomPaint(
        size: const Size.square(18),
        painter: _StatusPainter(
          status,
          bare: bare,
          colors: Theme.of(context).colorScheme,
        ),
      ),
    );
  }
}

class _StatusPainter extends CustomPainter {
  const _StatusPainter(this.status, {required this.bare, required this.colors});
  final ChapterStatus status;
  final bool bare;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    const center = Offset(9, 9);
    final ring = Rect.fromCircle(center: center, radius: 7.2);
    final fill = Paint()..color = colors.primary;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = colors.primary;
    if (bare) {
      line
        ..strokeWidth = 1.4
        ..color = colors.onSurfaceVariant;
      const dashes = 9;
      for (var i = 0; i < dashes; i++) {
        canvas.drawArc(ring, i * 2 * pi / dashes, 0.28, false, line);
      }
      return;
    }
    switch (status) {
      case ChapterStatus.draft:
        canvas.drawOval(ring, line);
      case ChapterStatus.revision:
        canvas
          ..drawOval(ring, line)
          ..drawArc(ring, -pi / 2, pi, true, fill);
      case ChapterStatus.done:
        canvas
          ..drawCircle(center, 8, fill)
          ..drawPath(
            Path()
              ..moveTo(5.5, 9.2)
              ..lineTo(7.9, 11.6)
              ..lineTo(12.5, 6.6),
            line
              ..strokeWidth = 1.8
              ..color = colors.onPrimary,
          );
    }
  }

  @override
  bool shouldRepaint(_StatusPainter old) =>
      old.status != status || old.bare != bare || old.colors != colors;
}

/// Tudo o que se sabe de um capítulo, numa linha: o que a lista não mostra.
String chapterFacts(
  AppLocalizations l10n,
  NodePlan plan,
  int words, {
  required bool loose,
}) => [
  if (!loose) statusLabel(l10n, plan.status),
  if (!loose || words > 0) l10n.words(words),
  if (plan.beats.isNotEmpty)
    l10n.beatsProgress(
      plan.beats.where((b) => b.done).length,
      plan.beats.length,
    ),
].join(', ');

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
    final colors = Theme.of(context).colorScheme;
    final beats = plan.beats, done = beats.where((b) => b.done).length;
    final color = labelColor(colors, node.label);
    final small = TextStyle(fontSize: 13, color: colors.onSurfaceVariant);
    final about = plan.synopsis.isNotEmpty
        ? plan.synopsis
        : loose
        ? l10n.looseText
        : words == 0
        ? l10n.noText
        : l10n.words(words);
    final marks = [
      if (node.comments > 0)
        Semantics(
          label: l10n.commentCount(node.comments),
          excludeSemantics: true,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 3,
            children: [
              Icon(
                Icons.chat_bubble_outline,
                size: 14,
                color: colors.onSurfaceVariant,
              ),
              Text('${node.comments}', style: small),
            ],
          ),
        ),
      if (color != null)
        Icon(
          Icons.bookmark,
          size: 16,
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
      if (beats.isNotEmpty)
        Text(
          '$done/${beats.length}',
          semanticsLabel: l10n.beatsProgress(done, beats.length),
          style: small,
        ),
    ];
    return BookRow(
      leading: StatusMark(
        loose ? ChapterStatus.draft : plan.status,
        empty: !loose && words == 0,
      ),
      title: node.title,
      about: [?docStateText(l10n, state), about].join(' · '),
      trailing: marks.isEmpty
          ? null
          : Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: marks),
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}
