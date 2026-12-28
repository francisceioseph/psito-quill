// As duas barras da página (D-139): em cima, voltar e o título; embaixo, ao
// alcance do polegar, os capítulos vizinhos, o plano, a busca e a letra. As duas ficam
// por cima do texto, somem ao rolar para a frente e voltam ao rolar para trás:
// o texto não anda com elas.
import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../theme.dart';

/// A altura da barra de cima.
const topBarHeight = 56.0;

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
    required this.progress,
    required this.onBack,
    this.menu,
    this.problem,
    this.count,
  });
  final String title;

  /// Quanto do texto já passou, de 0 a 1.
  final ValueNotifier<double> progress;
  final VoidCallback onBack;
  final Widget? menu;

  /// Embaixo do título: quanto se escreveu, só ao escrever.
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
            height: topBarHeight - 2,
            child: Row(
              children: [
                const SizedBox(width: 4),
                BackButton(onPressed: onBack),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      ?count,
                    ],
                  ),
                ),
                SizedBox(width: 48, child: menu),
                const SizedBox(width: 4),
              ],
            ),
          ),
          ExcludeSemantics(
            child: ValueListenableBuilder(
              valueListenable: progress,
              builder: (context, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 2,
                backgroundColor: Colors.transparent,
              ),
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
    required this.onSearch,
  });
  final Neighbor? before, after;
  final VoidCallback? onPlan;
  final VoidCallback onSize, onSearch;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    Widget button(IconData icon, String label, VoidCallback? run) =>
        IconButton(tooltip: label, onPressed: run, icon: Icon(icon));
    // Sem vizinho, o lugar fica: os botões não mudam de lugar entre capítulos.
    Widget go(Neighbor? n, IconData icon, String label) =>
        n == null ? const SizedBox(width: 48) : button(icon, label, n.open);
    final chapters = before != null || after != null;
    return SafeArea(
      top: false,
      child: Padding(
        // Numa tela de 320, os cinco botões só cabem assim.
        padding: const EdgeInsets.fromLTRB(8, 16, 8, 16),
        child: Center(
          heightFactor: 1,
          child: Material(
            color: floatingColor(colors),
            elevation: 4,
            surfaceTintColor: Colors.transparent,
            shape: const StadiumBorder(),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 12,
                children: [
                  if (chapters)
                    go(
                      before,
                      Icons.chevron_left,
                      '${l10n.previousChapter}: ${before?.title}',
                    ),
                  if (onPlan != null)
                    button(Icons.checklist, l10n.plan, onPlan),
                  button(Icons.search, l10n.findInBook, onSearch),
                  button(Icons.format_size, l10n.textSize, onSize),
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
      ),
    );
  }
}
