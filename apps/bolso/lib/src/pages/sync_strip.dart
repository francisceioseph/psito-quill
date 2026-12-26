// O que a sincronização tem a dizer, na estante e no livro (D-139).
import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../sync.dart';
import 'computer_page.dart';

/// Um problema que pede a pessoa, nenhum livro escolhido, ou o que se escreveu
/// e não tem como ir agora. Em dia, a caminho ou só longe de casa é o normal,
/// e o normal não se diz.
String? _syncNews(AppLocalizations l10n, PhoneSync sync) =>
    switch (sync.error) {
      _ when sync.diskFailed => l10n.syncDisk,
      // Estes não passam sozinhos.
      final SyncError e
          when e == SyncError.impostor ||
              e == SyncError.refused ||
              e == SyncError.version =>
        syncErrorText(l10n, e),
      _ when sync.nothingShared => l10n.computerNothing,
      final SyncError _ when sync.hasUnsent && !sync.busy => l10n.pendingHere(
        lastSyncText(l10n, sync.computer?.lastSync),
      ),
      _ => null,
    };

/// Um toque abre a tela do computador, onde está o resto.
class SyncStrip extends StatelessWidget {
  const SyncStrip({super.key, required this.sync});
  final PhoneSync sync;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: sync,
    builder: (context, _) {
      final text = sync.computer == null
          ? null
          : _syncNews(AppLocalizations.of(context), sync);
      if (text == null) return const SizedBox.shrink();
      return Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: InkWell(
          onTap: () => Navigator.of(context).push(computerRoute(sync)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(text),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Puxar a lista sincroniza, e diz no que deu. Sem computador, só a lista.
class SyncPull extends StatelessWidget {
  const SyncPull({super.key, required this.sync, required this.child});
  final PhoneSync sync;
  final Widget child;

  @override
  Widget build(BuildContext context) => sync.computer == null
      ? child
      : RefreshIndicator(
          onRefresh: () async {
            final l10n = AppLocalizations.of(context);
            final messenger = ScaffoldMessenger.of(context);
            await sync.sync(asked: false);
            final last = lastSyncText(l10n, sync.computer?.lastSync);
            messenger
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(
                    sync.error == SyncError.unreachable
                        ? l10n.syncAway(last)
                        : syncProblem(l10n, sync) ?? last,
                  ),
                ),
              );
          },
          child: child,
        );
}
