// Uma alteração da Revisão como cartão (D-158): o tipo com a cor dele, o que
// sai e o que entra, quem fez e quando, e a decisão. É o mesmo conteúdo no
// painel Alterações e no cartão que aparece sobre o texto. O texto fica na cor
// de sempre, pelo contraste: a cor do tipo vai no véu, no traço e no ícone.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../document/review.dart';
import '../atoms/w_button.dart';
import '../atoms/w_label.dart';
import '../tokens/tokens.dart';
import 'expandable_text.dart';

String reviewKindLabel(AppLocalizations l10n, ReviewKind k) => switch (k) {
  ReviewKind.insert => l10n.changeInsert,
  ReviewKind.delete => l10n.changeDelete,
  ReviewKind.swap => l10n.changeSwap,
  ReviewKind.move => l10n.changeMove,
  ReviewKind.format => l10n.changeFormat,
  ReviewKind.other => l10n.changeOther,
};

IconData reviewKindIcon(ReviewKind k) => switch (k) {
  ReviewKind.insert => Symbols.add_rounded,
  ReviewKind.delete => Symbols.remove_rounded,
  ReviewKind.swap => Symbols.swap_horiz_rounded,
  ReviewKind.move => Symbols.move_down_rounded,
  ReviewKind.format => Symbols.format_paint_rounded,
  ReviewKind.other => Symbols.edit_rounded,
};

/// A cor de cada tipo.
Color reviewKindColor(QuillColors c, ReviewKind k) => switch (k) {
  ReviewKind.insert => c.changeInsert,
  ReviewKind.delete => c.changeDelete,
  ReviewKind.swap => c.changeSwap,
  ReviewKind.move => c.changeMove,
  ReviewKind.format => c.changeFormat,
  ReviewKind.other => c.outline,
};

/// "hoje, 21:57", ou o dia por extenso.
String reviewWhen(BuildContext context, DateTime at) {
  final m = MaterialLocalizations.of(context);
  final time = m.formatTimeOfDay(
    TimeOfDay.fromDateTime(at),
    alwaysUse24HourFormat: true,
  );
  return DateUtils.isSameDay(at, DateTime.now())
      ? AppLocalizations.of(context).changesToday(time)
      : '${m.formatMediumDate(at)}, $time';
}

/// O trecho numa linha só: as quebras de parágrafo viram ¶.
String reviewExcerpt(AppLocalizations l10n, String text) {
  final line = text.trim().replaceAll(RegExp(r'\s*\n\s*'), ' ¶ ');
  return line.isEmpty && text.isNotEmpty ? l10n.changeBreak : line;
}

/// Tudo o que o cartão diz, para o leitor de tela.
String reviewSemantics(BuildContext context, ReviewItem item) {
  final l10n = AppLocalizations.of(context);
  final out = reviewExcerpt(l10n, item.removed),
      into = reviewExcerpt(l10n, item.added);
  return [
    reviewKindLabel(l10n, item.kind),
    if (item.kind == ReviewKind.swap) ...[
      l10n.changeRemoved(out),
      l10n.changeAdded(into),
    ] else if (out.isNotEmpty || into.isNotEmpty)
      out.isEmpty ? into : out,
    if (item.note.isNotEmpty) item.note,
    if (item.comment.isNotEmpty) item.comment,
    reviewByline(context, item),
  ].join('. ');
}

String reviewByline(BuildContext context, ReviewItem item) => [
  item.author.isEmpty
      ? AppLocalizations.of(context).commentsNoAuthor
      : reviewAuthor(item.author),
  if (item.date case final d?) reviewWhen(context, d),
  if (item.lot.isNotEmpty) item.lot,
].join(' · ');

/// O tipo, o tamanho e o que mudou.
class ReviewSummary extends StatelessWidget {
  const ReviewSummary({
    super.key,
    required this.item,
    this.maxLines = 4,
    this.spoken = false,
  });
  final ReviewItem item;

  /// As linhas de cada trecho; o resto fica no texto da página.
  final int maxLines;

  /// O cartão já diz tudo ao leitor de tela ([reviewSemantics]).
  final bool spoken;

  /// Abaixo disto, o trecho cabe no cartão e o número não ajuda.
  static const _long = 25;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final c = t.colors;
    final color = reviewKindColor(c, item.kind);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          excluding: spoken,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    reviewKindIcon(item.kind),
                    size: t.density.icon,
                    color: color,
                  ),
                  SizedBox(width: t.space.xs),
                  Expanded(
                    child: WLabel(
                      reviewKindLabel(l10n, item.kind),
                      role: WLabelRole.group,
                      tone: WLabelTone.normal,
                    ),
                  ),
                  if (item.words >= _long)
                    WLabel(l10n.changeWords(item.words), role: WLabelRole.meta),
                ],
              ),
              SizedBox(height: t.space.xs),
              if (item.removed.isNotEmpty)
                _text(t, l10n, item.removed, c.changeDelete, gone: true),
              if (item.removed.isNotEmpty && item.added.isNotEmpty)
                SizedBox(height: t.space.xs),
              if (item.added.isNotEmpty)
                _text(
                  t,
                  l10n,
                  item.added,
                  item.kind == ReviewKind.swap ? c.changeInsert : color,
                ),
              if (item.note.isNotEmpty)
                WLabel(item.note, role: WLabelRole.meta, maxLines: 2),
            ],
          ),
        ),
        if (item.comment.isNotEmpty) ...[
          SizedBox(height: t.space.xs),
          ExpandableText(
            item.comment,
            role: WLabelRole.meta,
            tone: WLabelTone.normal,
            maxLines: 4,
            spoken: spoken,
          ),
        ],
      ],
    );
  }

  Widget _text(
    QuillTokens t,
    AppLocalizations l10n,
    String text,
    Color color, {
    bool gone = false,
  }) => Text(
    reviewExcerpt(l10n, text),
    maxLines: maxLines,
    overflow: TextOverflow.ellipsis,
    style: t.font.body.copyWith(
      fontFamily: t.font.family,
      color: t.colors.onSurface,
      backgroundColor: color.withValues(alpha: 0.12),
      decoration: gone ? TextDecoration.lineThrough : TextDecoration.none,
      decorationColor: color,
      decorationThickness: 2,
    ),
  );
}

/// Quem e quando, e os botões da decisão.
class ReviewFooter extends StatelessWidget {
  const ReviewFooter({
    super.key,
    required this.item,
    this.onAccept,
    this.onReject,
    this.named = false,
  });
  final ReviewItem item;

  /// null: aqui não se decide (só leitura).
  final VoidCallback? onAccept, onReject;

  /// Os botões com o nome escrito, no cartão sobre o texto.
  final bool named;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final who = ExcludeSemantics(
      excluding: !named,
      child: WLabel(
        reviewByline(context, item),
        role: WLabelRole.meta,
        maxLines: 2,
      ),
    );
    final accept = onAccept, reject = onReject;
    if (accept == null || reject == null) return who;
    if (named) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          who,
          SizedBox(height: t.space.sm),
          Row(
            children: [
              Expanded(
                child: WTextButton(
                  icon: Symbols.check_rounded,
                  label: l10n.changesAccept,
                  onPressed: accept,
                ),
              ),
              SizedBox(width: t.space.sm),
              Expanded(
                child: WTextButton(
                  icon: Symbols.close_rounded,
                  label: l10n.changesReject,
                  onPressed: reject,
                ),
              ),
            ],
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: who),
        WButton(
          icon: Symbols.check_rounded,
          label: l10n.changesAccept,
          onPressed: accept,
        ),
        WButton(
          icon: Symbols.close_rounded,
          label: l10n.changesReject,
          onPressed: reject,
        ),
      ],
    );
  }
}
