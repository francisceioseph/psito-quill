// O cartão de uma alteração sobre o texto (D-158): o mouse para no trecho
// marcado, e o cartão diz o que mudou, quem e quando, com o aceitar e o
// rejeitar. Fica enquanto o mouse estiver nele ou no trecho, e o Esc o tira
// (WCAG 1.4.13). Pelo teclado, o caminho é o painel ou os comandos.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../document/document_controller.dart';
import '../../document/review.dart';
import '../molecules/review_card.dart';
import '../tokens/tokens.dart';

/// Onde o cartão aponta: a linha do trecho sob o mouse e o que se vê da
/// página, em pixels da página.
typedef ReviewSpot = ({int id, Rect line, Rect visible});

class ReviewHover {
  ReviewHover(this.doc);
  final DocumentController doc;

  static const wait = Duration(milliseconds: 350),
      grace = Duration(milliseconds: 250);

  final spot = ValueNotifier<ReviewSpot?>(null);
  final cardKey = GlobalKey();
  Timer? _timer;

  /// O cartão tem o ponto [global]: o clique é dele, não do motor.
  bool holds(Offset global) {
    final box = cardKey.currentContext?.findRenderObject() as RenderBox?;
    return box != null &&
        box.attached &&
        (Offset.zero & box.size).contains(box.globalToLocal(global));
  }

  /// O mouse está em [twips]; [place] dá os pixels quando for a hora.
  void over(
    Offset twips,
    Offset global,
    ReviewSpot? Function(ReviewItem item, Rect line) place,
  ) {
    if (!doc.hasChanges || !doc.showChanges) return hide();
    if (holds(global)) {
      _timer?.cancel();
      return;
    }
    final now = doc.reviewAt(twips);
    if (now != null && now.id == spot.value?.id) {
      _timer?.cancel();
      return;
    }
    _timer?.cancel();
    if (now == null && spot.value != null) {
      _timer = Timer(grace, hide);
      return;
    }
    _timer = Timer(wait, () => _show(twips, place));
  }

  void _show(
    Offset twips,
    ReviewSpot? Function(ReviewItem item, Rect line) place, [
    bool again = true,
  ]) {
    if (!doc.changesFresh) {
      // A lista vem na volta seguinte do motor.
      doc.peekChanges();
      if (again) _timer = Timer(grace, () => _show(twips, place, false));
      return;
    }
    final item = doc.reviewAt(twips);
    if (item == null) return;
    for (final c in item.changes) {
      for (final r in c.range) {
        if (r.contains(twips)) {
          spot.value = place(item, r);
          return;
        }
      }
    }
  }

  void leave() {
    _timer?.cancel();
    if (spot.value != null) _timer = Timer(grace, hide);
  }

  void hide() {
    _timer?.cancel();
    spot.value = null;
  }

  void dispose() {
    _timer?.cancel();
    spot.dispose();
  }
}

class ReviewHoverLayer extends StatelessWidget {
  const ReviewHoverLayer({super.key, required this.hover, this.onDone});
  final ReviewHover hover;

  /// A pessoa decidiu: o foco volta ao texto.
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: hover.spot,
    builder: (context, spot, _) {
      final doc = hover.doc;
      if (spot == null || !doc.changesFresh) return const SizedBox.shrink();
      final item = doc.review.where((r) => r.id == spot.id).firstOrNull;
      if (item == null) return const SizedBox.shrink();
      return CustomSingleChildLayout(
        delegate: _Beside(spot),
        child: _card(context, doc, item),
      );
    },
  );

  Widget _card(BuildContext context, DocumentController doc, ReviewItem item) {
    final t = QuillTokens.of(context);
    final c = t.colors;
    void Function()? decide(void Function(ReviewItem) run) => doc.canEdit
        ? () {
            hover.hide();
            run(item);
            onDone?.call();
          }
        : null;
    final modern = t.component == ComponentStyle.modern;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: AppLocalizations.of(context).changesTitle,
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        child: DecoratedBox(
          key: hover.cardKey,
          decoration: BoxDecoration(
            color: c.surfaceContainerLow,
            borderRadius: BorderRadius.circular(t.radius.control),
            border: Border.all(
              color: reviewKindColor(c, item.kind),
              width: modern ? 1 : 2,
            ),
          ),
          child: Padding(
            padding: EdgeInsets.all(t.space.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Um motivo comprido, aberto, rola; os botões ficam à vista.
                Flexible(
                  child: SingleChildScrollView(
                    child: ReviewSummary(
                      key: ValueKey(item.id),
                      item: item,
                      maxLines: 3,
                    ),
                  ),
                ),
                SizedBox(height: t.space.xs),
                ReviewFooter(
                  item: item,
                  named: true,
                  onAccept: decide(doc.acceptReview),
                  onReject: decide(doc.rejectReview),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Embaixo da linha, ou em cima se ali houver pouco lugar, sempre dentro do que
/// se vê. O lado não depende do tamanho do cartão: abrir o motivo não o faz
/// pular de lado e fugir do mouse.
class _Beside extends SingleChildLayoutDelegate {
  const _Beside(this.spot);
  final ReviewSpot spot;
  static const _width = 320.0, _room = 260.0;

  double get _under => spot.visible.bottom - spot.line.bottom;
  double get _over => spot.line.top - spot.visible.top;
  bool get _below => _under >= _room || _under >= _over;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tightFor(
        width: math.min(_width, math.max(0, spot.visible.width - 16)),
      ).copyWith(maxHeight: math.max(0, _below ? _under : _over));

  @override
  Offset getPositionForChild(Size size, Size child) {
    final v = spot.visible, l = spot.line;
    final y = _below ? l.bottom : l.top - child.height;
    return Offset(
      l.left.clamp(v.left + 8, math.max(v.left + 8, v.right - child.width - 8)),
      y,
    );
  }

  @override
  bool shouldRelayout(_Beside old) => old.spot != spot;
}
