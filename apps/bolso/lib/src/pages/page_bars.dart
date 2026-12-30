// As duas barras da página (D-139, D-149): em cima, voltar e o título, ou
// quanto se escreveu; embaixo, ao alcance do polegar, os capítulos vizinhos, o
// plano, a letra, a Revisão e a busca. As duas ficam
// por cima do texto, somem ao rolar para a frente e voltam ao rolar para trás:
// o texto não anda com elas.
import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import 'parts.dart';

/// A altura da barra de cima.
const topBarHeight = 56.0;

/// O texto da barra de cima: discreto, para a página falar mais alto.
TextStyle topBarStyle(ColorScheme s) =>
    TextStyle(fontSize: 15, color: s.onSurfaceVariant);

/// Mostra ou esconde [child], que sai pela borda [out].
class SlidingBar extends StatelessWidget {
  const SlidingBar({
    super.key,
    required this.shown,
    required this.out,
    required this.child,
  });
  final ValueNotifier<bool> shown;
  final Offset out;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: shown,
    child: child,
    builder: (context, on, child) => ClipRect(
      child: IgnorePointer(
        ignoring: !on,
        child: ExcludeFocus(
          excluding: !on,
          child: ExcludeSemantics(
            excluding: !on,
            child: AnimatedSlide(
              offset: on ? Offset.zero : out,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
}

class TopBar extends StatelessWidget {
  const TopBar({
    super.key,
    required this.title,
    required this.onBack,
    this.menu,
    this.problem,
    this.count,
  });
  final String title;

  final VoidCallback onBack;
  final Widget? menu;

  /// No lugar do título: quanto se escreveu, só ao escrever.
  final Widget? count;

  /// O que a pessoa precisa saber agora; quase sempre nada.
  final String? problem;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: topBarHeight,
            child: Row(
              children: [
                const SizedBox(width: 4),
                BackButton(onPressed: onBack),
                Expanded(
                  child: Center(
                    child:
                        count ??
                        Semantics(
                          header: true,
                          liveRegion: true,
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: topBarStyle(theme.colorScheme),
                          ),
                        ),
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 48),
                  child: menu,
                ),
                const SizedBox(width: 4),
              ],
            ),
          ),
          if (problem case final p?)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  p,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Um capítulo vizinho: o nome e como abrir.
typedef Neighbor = ({String title, VoidCallback open});

class BottomPill extends StatelessWidget {
  const BottomPill({
    super.key,
    this.before,
    this.after,
    this.onPlan,
    required this.onSize,
    required this.toReview,
    required this.onReview,
    required this.onSearch,
  });
  final Neighbor? before, after;
  final VoidCallback? onPlan;
  final VoidCallback onSize, onReview, onSearch;

  /// Quantas sugestões e comentários esperam.
  final int toReview;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget button(IconData icon, String label, VoidCallback? run) =>
        IconButton(tooltip: label, onPressed: run, icon: Icon(icon));
    // Sem vizinho, o lugar fica: os botões não mudam de lugar entre capítulos.
    Widget go(Neighbor? n, IconData icon, String label) =>
        n == null ? const SizedBox(width: 48) : button(icon, label, n.open);
    final chapters = before != null || after != null;
    // Numa tela de 320, os seis botões só cabem com a margem menor.
    final side = MediaQuery.sizeOf(context).width < 340 ? 8.0 : 16.0;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(side, 16, side, 20),
        child: Floating(
          radius: 30,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (chapters)
                  go(
                    before,
                    Icons.chevron_left,
                    '${l10n.previousChapter}: ${before?.title}',
                  ),
                if (onPlan != null) button(Icons.checklist, l10n.plan, onPlan),
                button(Icons.format_size, l10n.textSize, onSize),
                IconButton(
                  tooltip: toReview == 0
                      ? l10n.review
                      : l10n.reviewButton(toReview),
                  onPressed: onReview,
                  icon: Badge(
                    isLabelVisible: toReview > 0,
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    textColor: Theme.of(context).colorScheme.onPrimary,
                    label: ExcludeSemantics(
                      child: Text(toReview > 99 ? '99+' : '$toReview'),
                    ),
                    child: const Icon(Icons.chat_bubble_outline),
                  ),
                ),
                button(Icons.search, l10n.findInBook, onSearch),
                if (chapters)
                  go(
                    after,
                    Icons.chevron_right,
                    '${l10n.nextChapter}: ${after?.title}',
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
