// O que se escreveu aqui e o computador não pôde juntar (D-132): o aviso no
// alto do livro, e a lista com o texto para copiar.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:psito_quill_book/merge.dart';

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';

class LostBanner extends StatelessWidget {
  const LostBanner({super.key, required this.library, required this.folder});
  final Library library;
  final String folder;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library.pending,
    builder: (context, _) {
      final lost = library.pending.lostOf(folder);
      if (lost.isEmpty) return const SizedBox.shrink();
      final l10n = AppLocalizations.of(context);
      return Material(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        child: ListTile(
          leading: const Icon(Icons.info_outline),
          title: Text(l10n.lostBanner(lost.length)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => _LostPage(library: library, folder: folder),
            ),
          ),
        ),
      );
    },
  );
}

class _LostPage extends StatelessWidget {
  const _LostPage({required this.library, required this.folder});
  final Library library;
  final String folder;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final lost = library.pending.lostOf(folder);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.lostTitle)),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(l10n.lostBody, style: text.bodyLarge),
          const SizedBox(height: 16),
          for (final c in lost)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    [
                      if (c.title.isNotEmpty) c.title,
                      switch (c.kind) {
                        ConflictKind.synopsis => l10n.lostSynopsis,
                        ConflictKind.beat => l10n.lostBeat,
                        ConflictKind.text => l10n.lostText,
                        ConflictKind.deleted => l10n.lostDeleted,
                        ConflictKind.comment => l10n.lostComment,
                        ConflictKind.title => l10n.lostNewTitle,
                        ConflictKind.review => l10n.lostReview,
                      },
                    ].join(': '),
                    style: text.titleSmall,
                  ),
                  if (c.text.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(c.text, style: text.bodyLarge),
                    TextButton.icon(
                      onPressed: () => unawaited(
                        Clipboard.setData(ClipboardData(text: c.text)),
                      ),
                      icon: const Icon(Icons.copy, size: 18),
                      label: Text(l10n.copy),
                    ),
                  ],
                ],
              ),
            ),
          FilledButton(
            onPressed: () {
              library.pending.dismissLost(folder);
              Navigator.pop(context);
            },
            child: Text(l10n.lostDismiss),
          ),
        ],
      ),
    );
  }
}
