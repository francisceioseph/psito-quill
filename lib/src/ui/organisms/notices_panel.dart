// O painel Notificações (D-168): os avisos da sessão, do mais novo para o mais
// velho. Abre por cima do que houver à direita: a página não muda de largura.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../notices/notice_center.dart';
import '../atoms/w_button.dart';
import '../atoms/w_label.dart';
import '../molecules/notice_toast.dart';
import '../molecules/side_panel.dart';
import '../tokens/tokens.dart';

class NoticesPanel extends StatefulWidget {
  const NoticesPanel({super.key, required this.center, required this.onClose});

  final NoticeCenter center;
  final VoidCallback onClose;

  static const width = 320.0;

  @override
  State<NoticesPanel> createState() => _NoticesPanelState();
}

class _NoticesPanelState extends State<NoticesPanel> {
  // A pessoa o abriu: o teclado entra nele, e o Esc o fecha.
  final _focus = FocusScopeNode(debugLabel: 'notificações');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final items = widget.center.items;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
      },
      child: FocusScope(
        node: _focus,
        child: DecoratedBox(
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: t.colors.onSurface.withValues(alpha: 0.18),
                blurRadius: 12,
              ),
            ],
          ),
          child: SidePanel(
            title: l10n.noticesTitle,
            closeLabel: l10n.noticesClose,
            onClose: widget.onClose,
            child: items.isEmpty
                ? Align(
                    alignment: Alignment.topLeft,
                    child: WLabel(
                      l10n.noticesEmpty,
                      tone: WLabelTone.muted,
                      maxLines: null,
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      WTextButton(
                        label: l10n.noticesClear,
                        icon: Symbols.clear_all_rounded,
                        onPressed: widget.center.clear,
                      ),
                      SizedBox(height: t.space.sm),
                      Expanded(
                        child: ListView.separated(
                          itemCount: items.length,
                          separatorBuilder: (_, _) => Divider(
                            height: t.space.lg,
                            color: t.colors.outlineVariant,
                          ),
                          itemBuilder: (_, i) => _NoticeRow(items[i]),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _NoticeRow extends StatelessWidget {
  const _NoticeRow(this.notice);
  final Notice notice;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final n = notice;
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(n.at),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    return Semantics(
      container: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NoticeIcon(problem: n.problem),
          SizedBox(width: t.space.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WLabel(n.text, maxLines: null),
                SizedBox(height: t.space.xs),
                WLabel(
                  n.count == 1 ? time : l10n.noticeRepeated(time, n.count),
                  role: WLabelRole.meta,
                ),
                if (n.keepsAction && n.action != null)
                  WTextButton(label: n.actionLabel!, onPressed: n.action),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
