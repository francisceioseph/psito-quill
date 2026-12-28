// O computador (D-129): parear, trazer agora e esquecer.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:psito_quill_sync/link.dart';

import '../../l10n/gen/app_localizations.dart';
import '../phone.dart';
import '../sync.dart';

/// Pergunta e pareia pelo texto [code] (o link do QR). Qualquer página da
/// web pode abrir um link desses: nada acontece sem a pessoa dizer que sim.
/// [scanned]: a pessoa acabou de ler o código aqui dentro, e a pergunta só
/// vale para trocar de computador.
Future<void> pairWith(
  BuildContext context,
  PhoneSync sync,
  String code, {
  bool scanned = false,
}) async {
  final l10n = AppLocalizations.of(context);
  final link = PairingLink.parse(code);
  if (link == null) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.computerBadCode)));
    return;
  }
  final nav = Navigator.of(context), messenger = ScaffoldMessenger.of(context);
  final yes =
      scanned && sync.computer == null ||
      (await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(l10n.computerAsk),
              content: Text(
                sync.computer == null
                    ? l10n.computerAskBody
                    : '${l10n.computerAskBody}\n\n${l10n.computerAskReplace}',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(l10n.cancel),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(l10n.computerPair),
                ),
              ],
            ),
          ) ??
          false);
  if (!yes || !await sync.pair(link)) return;
  // Sem livro nenhum para mostrar, a tela do computador diz o que falta.
  if (sync.nothingShared || !nav.mounted) return;
  nav.popUntil((r) => r.isFirst);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(switch (sync.arrived) {
          [] => l10n.computerPaired(sync.computer!.name),
          [final one] => l10n.syncArrived(one),
          final many => l10n.syncArrivedMany('${many.length}'),
        }),
      ),
    );
}

/// "Atualizado às 10:52", ou com o dia se não foi hoje.
String lastSyncText(AppLocalizations l10n, DateTime? d, {DateTime? now}) {
  if (d == null) return l10n.computerNever;
  final today = now ?? DateTime.now();
  final hour = DateFormat.Hm(l10n.localeName).format(d);
  return DateUtils.isSameDay(d, today)
      ? l10n.syncedAt(hour)
      : l10n.syncedOn(DateFormat.MMMd(l10n.localeName).format(d), hour);
}

/// Por que a última sincronização não deu certo; null se deu.
String? syncProblem(AppLocalizations l10n, PhoneSync sync) => sync.diskFailed
    ? l10n.syncDisk
    : switch (sync.error) {
        null => null,
        final e => syncErrorText(l10n, e),
      };

String syncErrorText(AppLocalizations l10n, SyncError e) => switch (e) {
  SyncError.unreachable => l10n.syncUnreachable,
  SyncError.impostor => l10n.syncImpostor,
  SyncError.refused => l10n.syncRefused,
  SyncError.version => l10n.syncVersion,
  SyncError.broken => l10n.syncBroken,
  SyncError.changed => l10n.syncChanged,
  SyncError.busy => l10n.syncBusy,
};

Route<void> computerRoute(PhoneSync sync) =>
    MaterialPageRoute<void>(builder: (_) => ComputerPage(sync: sync));

class ComputerPage extends StatelessWidget {
  const ComputerPage({super.key, required this.sync});
  final PhoneSync sync;

  Future<void> _paste(BuildContext context) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (context.mounted) await pairWith(context, sync, data?.text ?? '');
  }

  Future<void> _scan(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final code = await sync.scanCode((
        aim: l10n.computerScanAim,
        wrong: l10n.computerScanWrong,
        cancel: l10n.cancel,
      ));
      if (code == null || !context.mounted) return;
      await pairWith(context, sync, code, scanned: true);
    } on NoCameraException catch (e) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 8),
            content: Text(
              e.denied ? l10n.computerScanDenied : l10n.computerScanFailed,
            ),
          ),
        );
    }
  }

  Future<void> _forget(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.computerForget),
        content: Text(l10n.computerForgetBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.computerForget),
          ),
        ],
      ),
    );
    if (sure ?? false) sync.forget();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.computer)),
      body: ListenableBuilder(
        listenable: sync,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(24),
          children: sync.busy ? _busy(context, l10n) : _idle(context, l10n),
        ),
      ),
    );
  }

  List<Widget> _busy(BuildContext context, AppLocalizations l10n) {
    final text = Theme.of(context).textTheme;
    return [
      Semantics(
        liveRegion: true,
        child: Text(switch (sync.step) {
          SyncStep.confirming => l10n.computerCheck,
          SyncStep.bringing => l10n.computerSyncing,
          _ => l10n.computerConnecting,
        }, style: text.bodyLarge),
      ),
      const SizedBox(height: 24),
      if (sync.step == SyncStep.confirming)
        Text(
          sync.number,
          style: text.displayMedium,
          textAlign: TextAlign.center,
        )
      else
        const LinearProgressIndicator(),
    ];
  }

  List<Widget> _idle(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    const gap = SizedBox(height: 16);
    final me = sync.computer;
    final problem = syncProblem(l10n, sync);
    return [
      if (problem != null) ...[
        Semantics(
          liveRegion: true,
          child: Text(
            problem,
            style: text.bodyLarge?.copyWith(color: theme.colorScheme.error),
          ),
        ),
        gap,
      ],
      if (me == null) ...[
        Text(l10n.computerPairTitle, style: text.headlineSmall),
        gap,
        Text(l10n.computerPairHow, style: text.bodyLarge),
        gap,
        FilledButton.icon(
          onPressed: () => unawaited(_scan(context)),
          icon: const Icon(Icons.qr_code_scanner),
          label: Text(l10n.computerScan),
        ),
        const SizedBox(height: 32),
        Text(l10n.computerPasteHow, style: text.bodyMedium),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => unawaited(_paste(context)),
          child: Text(l10n.computerPaste),
        ),
      ] else ...[
        Text(l10n.computerPaired(me.name), style: text.headlineSmall),
        const SizedBox(height: 8),
        Text(lastSyncText(l10n, me.lastSync), style: text.bodyMedium),
        gap,
        if (sync.nothingShared) ...[
          Text(l10n.computerNothing, style: text.bodyLarge),
          gap,
        ],
        FilledButton(
          onPressed: () => unawaited(sync.sync(asked: false)),
          child: Text(l10n.computerSyncNow),
        ),
        gap,
        Text(l10n.computerAuto, style: text.bodyMedium),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.computerBackground),
          subtitle: Text(l10n.computerBackgroundNote),
          value: me.background,
          onChanged: sync.setBackground,
        ),
        const SizedBox(height: 32),
        if (sync.hasRemoved) ...[
          OutlinedButton(
            onPressed: () => unawaited(sync.sync()),
            child: Text(l10n.computerBringBack),
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton(
          onPressed: () => unawaited(_scan(context)),
          child: Text(l10n.computerScanOther),
        ),
        TextButton(
          onPressed: () => unawaited(_paste(context)),
          child: Text(l10n.computerPasteOther),
        ),
        TextButton(
          onPressed: () => unawaited(_forget(context)),
          child: Text(l10n.computerForget),
        ),
      ],
    ];
  }
}
