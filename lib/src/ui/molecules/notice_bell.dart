// O sino das notificações (D-168): abre o painel, com um ponto quando há algo
// que não foi visto. Ouve só o centro, e a barra em volta não se refaz.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../notices/notice_center.dart';
import '../atoms/w_button.dart';
import '../tokens/tokens.dart';

class NoticeBell extends StatelessWidget {
  const NoticeBell({super.key, required this.center, required this.onPressed});

  final NoticeCenter center;
  final VoidCallback onPressed;

  static const dotKey = ValueKey('ponto-do-sino');

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: center,
    builder: (context, _) {
      final t = QuillTokens.of(context);
      final l10n = AppLocalizations.of(context);
      final unread = center.unread;
      return Stack(
        children: [
          WToggle(
            icon: Symbols.notifications_rounded,
            label: unread == 0 ? l10n.noticesTitle : l10n.noticesUnread(unread),
            value: center.open,
            onPressed: onPressed,
          ),
          if (unread > 0)
            Positioned(
              key: dotKey,
              top: t.space.sm,
              right: t.space.sm,
              child: IgnorePointer(
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: center.unreadProblem
                        ? t.colors.danger
                        : t.colors.primary,
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}
