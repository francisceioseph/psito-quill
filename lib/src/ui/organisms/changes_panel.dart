// O painel Alterações (D-089, D-158), no trilho, em três faixas: o que a
// Revisão faz (marcar, mostrar na página), a lista com as decisões de uma vez,
// e os cartões na ordem do texto, depois dos lotes da IA (D-159). O clique num
// cartão o escolhe, destaca o trecho na página e leva a ele; o clique no trecho
// escolhe o cartão.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../document/document_controller.dart';
import '../../document/review.dart';
import '../atoms/w_button.dart';
import '../atoms/w_checkbox.dart';
import '../atoms/w_label.dart';
import '../molecules/review_card.dart';
import '../molecules/side_panel.dart';
import '../molecules/w_list_row.dart';
import '../tokens/tokens.dart';

class ChangesPanel extends StatefulWidget {
  const ChangesPanel({
    super.key,
    required this.doc,
    required this.onClose,
    required this.closeLabel,
    this.onRan,
  });

  final DocumentController doc;
  final VoidCallback onClose;
  final String closeLabel;
  final VoidCallback? onRan;

  @override
  State<ChangesPanel> createState() => _ChangesPanelState();
}

class _ChangesPanelState extends State<ChangesPanel> {
  final _scroll = ScrollController();
  final _pickedKey = GlobalKey();
  int? _shown;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// O escolhido no texto pode estar longe na lista, ainda por montar: a
  /// lista vai para perto e depois acerta.
  void _reveal(int at, int count, [bool again = true]) {
    if (!mounted || !_scroll.hasClients) return;
    if (_pickedKey.currentContext case final c?) {
      Scrollable.ensureVisible(
        c,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      Scrollable.ensureVisible(
        c,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
      return;
    }
    if (!again) return;
    final p = _scroll.position;
    _scroll.jumpTo(count < 2 ? 0 : p.maxScrollExtent * at / (count - 1));
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _reveal(at, count, false),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final doc = widget.doc;
    final list = doc.review;
    final lots = reviewLots(list).entries.toList();
    final picked = doc.pickedReview;
    final at = picked == null ? -1 : list.indexWhere((r) => r.id == picked.id);
    if (picked?.id != _shown) {
      _shown = picked?.id;
      if (at >= 0) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _reveal(at + lots.length, list.length + lots.length),
        );
      }
    }
    return SidePanel(
      title: l10n.changesTitle,
      closeLabel: widget.closeLabel,
      onClose: widget.onClose,
      side: AxisDirection.left,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WCheckbox(
            value: doc.tracking,
            label: l10n.changesTracking,
            maxLines: 2,
            onChanged: doc.isOpen && !doc.readOnly ? doc.setTracking : null,
          ),
          WCheckbox(
            value: doc.showChanges,
            label: l10n.changesShow,
            onChanged: (_) => doc.toggleShowChanges(),
          ),
          Divider(height: t.space.lg, color: t.colors.outlineVariant),
          if (list.isEmpty)
            Expanded(
              child: WLabel(
                l10n.changesEmpty,
                tone: WLabelTone.muted,
                maxLines: 6,
              ),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: WLabel(
                    at < 0
                        ? l10n.changesCount(list.length)
                        : l10n.changesPosition(at + 1, list.length),
                  ),
                ),
                WButton(
                  icon: Symbols.arrow_upward_rounded,
                  label: l10n.commandPreviousChange,
                  onPressed: () => doc.nextChange(back: true),
                ),
                WButton(
                  icon: Symbols.arrow_downward_rounded,
                  label: l10n.commandNextChange,
                  onPressed: doc.nextChange,
                ),
              ],
            ),
            if (doc.canEdit) ...[
              SizedBox(height: t.space.xs),
              Row(
                children: [
                  Expanded(
                    child: WTextButton(
                      label: l10n.commandAcceptAll,
                      onPressed: doc.acceptAllChanges,
                    ),
                  ),
                  SizedBox(width: t.space.sm),
                  Expanded(
                    child: WTextButton(
                      label: l10n.commandRejectAll,
                      onPressed: doc.rejectAllChanges,
                    ),
                  ),
                ],
              ),
            ],
            SizedBox(height: t.space.sm),
            Expanded(
              child: Semantics(
                container: true,
                label: l10n.changesTitle,
                child: ListView.separated(
                  controller: _scroll,
                  itemCount: lots.length + list.length,
                  separatorBuilder: (_, _) => SizedBox(height: t.space.sm),
                  itemBuilder: (context, i) => i < lots.length
                      ? _lot(t, l10n, lots[i].key, lots[i].value.length)
                      : _card(t, list[i - lots.length], i - lots.length == at),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Um lote da IA (D-159): o nome, quantas tem e a decisão de uma vez.
  Widget _lot(QuillTokens t, AppLocalizations l10n, String name, int count) {
    final doc = widget.doc;
    return Semantics(
      key: ValueKey('lot:$name'),
      container: true,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WLabel(l10n.changesLot(name)),
                WLabel(l10n.changesCount(count), role: WLabelRole.meta),
              ],
            ),
          ),
          if (doc.canEdit) ...[
            WButton(
              icon: Symbols.done_all_rounded,
              label: l10n.changesAcceptLot(name),
              onPressed: () => doc.decideLot(name, accept: true),
            ),
            WButton(
              icon: Symbols.remove_done_rounded,
              label: l10n.changesRejectLot(name),
              onPressed: () => doc.decideLot(name, accept: false),
            ),
          ],
        ],
      ),
    );
  }

  Widget _card(QuillTokens t, ReviewItem item, bool picked) {
    final doc = widget.doc;
    final edit = doc.canEdit;
    return WListRow(
      key: picked ? _pickedKey : ValueKey(item.id),
      semanticLabel: reviewSemantics(context, item),
      framed: true,
      readsChild: true,
      selected: picked,
      accent: reviewKindColor(t.colors, item.kind),
      padding: EdgeInsets.fromLTRB(
        t.space.md + t.space.sm,
        t.space.sm,
        t.space.sm,
        t.space.sm,
      ),
      onPressed: () {
        doc.goToReview(item);
        widget.onRan?.call();
      },
      footer: Padding(
        padding: EdgeInsets.only(top: t.space.xs),
        child: ReviewFooter(
          item: item,
          onAccept: edit ? () => doc.acceptReview(item) : null,
          onReject: edit ? () => doc.rejectReview(item) : null,
        ),
      ),
      child: ReviewSummary(item: item, spoken: true),
    );
  }
}
