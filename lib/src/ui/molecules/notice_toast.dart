// Um aviso no canto da tela (D-168): pequeno, sem tomar o foco do texto. Some
// sozinho; com o mouse por cima, espera. Uma falha fica até a pessoa fechar.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../notices/notice_center.dart';
import '../atoms/bevel_decoration.dart';
import '../atoms/w_button.dart';
import '../atoms/w_label.dart';
import '../tokens/tokens.dart';

class NoticeToast extends StatefulWidget {
  const NoticeToast({super.key, required this.notice, required this.center});

  final Notice notice;
  final NoticeCenter center;

  /// Quanto fica; com um botão, o tempo de ler e decidir.
  static const stays = Duration(seconds: 5), staysToAct = Duration(seconds: 8);

  @override
  State<NoticeToast> createState() => _NoticeToastState();
}

class _NoticeToastState extends State<NoticeToast> {
  Timer? _timer;
  late DateTime _at = widget.notice.at;

  @override
  void initState() {
    super.initState();
    _wait();
  }

  @override
  void didUpdateWidget(NoticeToast old) {
    super.didUpdateWidget(old);
    // O mesmo aviso de novo: o tempo recomeça.
    if (widget.notice.at == _at) return;
    _at = widget.notice.at;
    _wait();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _wait() {
    _timer?.cancel();
    final n = widget.notice;
    if (n.problem) return;
    _timer = Timer(
      n.action == null ? NoticeToast.stays : NoticeToast.staysToAct,
      () => widget.center.dismiss(n),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final c = t.colors;
    final l10n = AppLocalizations.of(context);
    final n = widget.notice;
    final bevel = t.component == ComponentStyle.bevel;
    return Semantics(
      container: true,
      liveRegion: !n.spoken,
      child: MouseRegion(
        onEnter: (_) => _timer?.cancel(),
        onExit: (_) => _wait(),
        child: Container(
          padding: EdgeInsets.fromLTRB(
            t.space.lg,
            t.space.sm,
            t.space.sm,
            t.space.sm,
          ),
          decoration: bevel
              ? BevelDecoration(colors: c, fill: c.surfaceLowest)
              : BoxDecoration(
                  color: c.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(t.radius.panel),
                  border: Border.all(
                    color: n.problem ? c.danger : c.outlineVariant,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: c.onSurface.withValues(alpha: 0.18),
                      blurRadius: 12,
                    ),
                  ],
                ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                children: [
                  NoticeIcon(problem: n.problem),
                  SizedBox(width: t.space.md),
                  // O que não couber se lê inteiro no painel.
                  Expanded(child: WLabel(n.text, maxLines: n.problem ? 4 : 2)),
                  SizedBox(width: t.space.sm),
                  WButton(
                    icon: Symbols.close_rounded,
                    label: l10n.noticeDismiss,
                    flat: true,
                    onPressed: () => widget.center.dismiss(n, seen: true),
                  ),
                ],
              ),
              if (n.action case final action?)
                WTextButton(
                  label: n.actionLabel!,
                  onPressed: () {
                    widget.center.dismiss(n, seen: true);
                    action();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// O ícone do tipo; o da falha tem nome para o leitor de tela.
class NoticeIcon extends StatelessWidget {
  const NoticeIcon({super.key, required this.problem});
  final bool problem;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    return Icon(
      problem ? Symbols.error_rounded : Symbols.info_rounded,
      size: t.density.icon,
      color: problem ? t.colors.danger : t.colors.onSurfaceVariant,
      semanticLabel: problem
          ? AppLocalizations.of(context).noticeProblem
          : null,
    );
  }
}
