// A camada dos avisos (D-168) por cima da página: o aviso no canto de cima, à
// direita, ou o painel aberto no lugar dele. Só ela ouve o centro: a página
// embaixo não se refaz nem muda de lugar quando um aviso chega.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../notices/notice_center.dart';
import '../molecules/notice_toast.dart';
import '../tokens/tokens.dart';
import 'notices_panel.dart';

class NoticeLayer extends StatelessWidget {
  const NoticeLayer({
    super.key,
    required this.center,
    required this.child,
    this.onClosePanel,
    this.onlyProblems = false,
  });

  final NoticeCenter center;
  final Widget child;

  /// null: aqui o painel não abre (o zen, a Leitura).
  final VoidCallback? onClosePanel;

  /// No zen, só as falhas: o resto espera no painel.
  final bool onlyProblems;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Stack(
      fit: StackFit.expand,
      children: [
        child,
        ListenableBuilder(
          listenable: center,
          builder: (context, _) => _over(context, box.maxWidth),
        ),
      ],
    ),
  );

  Widget _over(BuildContext context, double room) {
    final gap = QuillTokens.of(context).space.lg;
    if (onClosePanel case final close? when center.open) {
      return Positioned(
        top: 0,
        right: 0,
        bottom: 0,
        width: math.min(NoticesPanel.width, room),
        child: RepaintBoundary(
          child: NoticesPanel(center: center, onClose: close),
        ),
      );
    }
    return Positioned(
      top: gap,
      right: gap,
      width: math.min(NoticesPanel.width, math.max(0, room - 2 * gap)),
      child: RepaintBoundary(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final n in center.toasts)
              if (n.problem || !onlyProblems)
                Padding(
                  key: ValueKey(n.id),
                  padding: EdgeInsets.only(bottom: gap / 2),
                  child: NoticeToast(notice: n, center: center),
                ),
          ],
        ),
      ),
    );
  }
}
