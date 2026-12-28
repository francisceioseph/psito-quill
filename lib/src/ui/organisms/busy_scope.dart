// Ocupado sem janelas (Etapa 8, D-066): enquanto o motor abre ou salva, os
// cliques param, o cursor do mouse vira o de espera e um véu leve cobre a
// área de edição. O progresso fica no rodapé, que não é coberto.
//
// O véu espera um pouco antes de surgir (D-145): um salvar rápido não faz a
// tela piscar. Num trabalho que a pessoa não pediu ([quiet]), nem surge.
//
// A árvore é a mesma com e sem o véu: o filho não é remontado (a página
// guardaria a rolagem e o foco de outro jeito).
import 'package:flutter/material.dart';

import '../tokens/tokens.dart';

class BusyScope extends StatelessWidget {
  const BusyScope({
    super.key,
    required this.busy,
    this.quiet = false,
    required this.child,
  });

  /// O véu, para os testes.
  static const veilKey = ValueKey('veu');

  /// Quanto o véu espera, e quanto leva para surgir.
  static const wait = Duration(milliseconds: 400);
  static const _fade = Duration(milliseconds: 200);

  final bool busy, quiet;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final all = wait + _fade;
    return Stack(
      fit: StackFit.expand,
      children: [
        AbsorbPointer(absorbing: busy, child: child),
        if (busy && !quiet)
          Positioned.fill(
            child: MouseRegion(
              cursor: SystemMouseCursors.wait,
              opaque: true,
              child: ExcludeSemantics(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 0.35),
                  duration: all,
                  curve: Interval(wait.inMilliseconds / all.inMilliseconds, 1),
                  builder: (context, alpha, _) => ColoredBox(
                    key: veilKey,
                    color: t.colors.surface.withValues(alpha: alpha),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
