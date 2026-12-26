// As Preferências do telefone (D-129): ligar, os telefones pareados e os
// livros que vão para eles.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../sync/phone_service.dart';
import '../atoms/w_button.dart';
import '../atoms/w_label.dart';
import '../atoms/w_switch.dart';
import '../molecules/w_dialog.dart';
import '../tokens/tokens.dart';
import 'phone_pairing_dialog.dart';

class PhoneSection extends StatelessWidget {
  const PhoneSection({super.key, required this.service, this.openBookDir});
  final PhoneService service;
  final String? openBookDir;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _switch(
            context,
            l10n.prefPhoneOn,
            service.enabled,
            (v) => unawaited(service.setEnabled(v)),
          ),
          SizedBox(height: t.space.xs),
          WLabel(l10n.prefPhoneOnNote, role: WLabelRole.meta, maxLines: 4),
          SizedBox(height: t.space.lg),
          if (service.state == PhoneServiceState.failed)
            WLabel(l10n.phoneFailed, tone: WLabelTone.danger, maxLines: 3),
          if (service.state == PhoneServiceState.on) ...[
            ..._phones(context, l10n, t),
            SizedBox(height: t.space.lg),
            ..._books(context, l10n, t),
            SizedBox(height: t.space.lg),
            WLabel(
              l10n.phonePort('${service.port}'),
              role: WLabelRole.meta,
              maxLines: 2,
            ),
          ],
        ],
      ),
    );
  }

  static Widget _switch(
    BuildContext context,
    String label,
    bool value,
    ValueChanged<bool> onChanged,
  ) => Row(
    children: [
      WSwitch(value: value, label: label, onChanged: onChanged),
      SizedBox(width: QuillTokens.of(context).space.md),
      Flexible(child: ExcludeSemantics(child: WLabel(label, maxLines: 2))),
    ],
  );

  List<Widget> _phones(
    BuildContext context,
    AppLocalizations l10n,
    QuillTokens t,
  ) {
    final when = DateFormat.MMMd(l10n.localeName).add_Hm();
    return [
      WLabel(l10n.phonePhones, tone: WLabelTone.muted),
      SizedBox(height: t.space.sm),
      if (service.phones.isEmpty) WLabel(l10n.phoneNone),
      for (final p in service.phones)
        Padding(
          padding: EdgeInsets.only(bottom: t.space.xs),
          child: Row(
            children: [
              Expanded(
                child: MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      WLabel(p.name),
                      WLabel(switch (p.lastSync) {
                        null => l10n.phoneNeverSynced,
                        final d => l10n.phoneLastSync(when.format(d)),
                      }, role: WLabelRole.meta),
                    ],
                  ),
                ),
              ),
              WTextButton(
                label: l10n.phoneForget,
                pill: false,
                onPressed: () => unawaited(_forget(context, l10n, p)),
              ),
            ],
          ),
        ),
      SizedBox(height: t.space.sm),
      WTextButton(
        label: l10n.phonePair,
        onPressed: () => unawaited(
          showPhonePairing(context, service, openBookDir: openBookDir),
        ),
      ),
    ];
  }

  Future<void> _forget(
    BuildContext context,
    AppLocalizations l10n,
    PairedPhone p,
  ) async {
    final sure = await showWDialog<bool>(
      context,
      builder: (context) => WDialog(
        title: l10n.phoneForgetTitle(p.name),
        width: 420,
        content: WLabel(l10n.phoneForgetBody, maxLines: 4),
        actions: [
          WDialogAction(l10n.dialogCancel, () => Navigator.pop(context)),
          WDialogAction(
            l10n.phoneForget,
            () => Navigator.pop(context, true),
            kind: WDialogActionKind.danger,
          ),
        ],
      ),
    );
    if (sure ?? false) service.forget(p);
  }

  List<Widget> _books(
    BuildContext context,
    AppLocalizations l10n,
    QuillTokens t,
  ) {
    // O livro aberto e os já escolhidos: tirar um não pede para abri-lo.
    final dirs = {?openBookDir, for (final b in service.sharedBooks) b.dir};
    return [
      WLabel(l10n.phoneBooks, tone: WLabelTone.muted),
      SizedBox(height: t.space.sm),
      if (dirs.isEmpty) WLabel(l10n.phoneNoBooks),
      for (final d in dirs)
        Padding(
          padding: EdgeInsets.only(bottom: t.space.xs),
          child: _switch(
            context,
            sharedBookName(d),
            service.isShared(d),
            (v) => service.share(d, v),
          ),
        ),
      SizedBox(height: t.space.xs),
      WLabel(l10n.phoneBooksNote, role: WLabelRole.meta, maxLines: 3),
    ];
  }
}
