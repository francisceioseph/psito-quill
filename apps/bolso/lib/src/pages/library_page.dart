// A primeira tela: os livros que estão no telefone.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';
import '../phone.dart';
import '../sync.dart';
import 'book_page.dart';
import 'computer_page.dart';

class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key, required this.library, required this.sync});
  final Library library;
  final PhoneSync sync;

  void _computer(BuildContext context) =>
      unawaited(Navigator.of(context).push(computerRoute(sync)));

  Future<void> _bring(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    String? message;
    try {
      final title = await library.bring();
      if (title != null) message = l10n.bringDone(title);
    } on NotABookException {
      message = l10n.bringNotABook;
    } on PlatformException {
      message = l10n.bringFailed;
    } on Exception {
      message = l10n.bringFailed;
    }
    if (message == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _remove(BuildContext context, ShelfBook book) async {
    final l10n = AppLocalizations.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.removeBookTitle(book.title ?? nameOf(book.dir))),
        content: Text(
          library.pending.hasUnsent(nameOf(book.dir))
              ? '${l10n.removeBookBody}\n\n${l10n.removeBookUnsent}'
              : l10n.removeBookBody,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.removeBook),
          ),
        ],
      ),
    );
    if (sure ?? false) library.remove(book.dir);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([library, sync, library.pending]),
      builder: (context, _) {
        final paired = sync.computer != null;
        final bringLabel = Text(
          library.bringing ? l10n.bringing : l10n.bringBook,
        );
        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.libraryTitle),
            actions: [
              IconButton(
                tooltip: l10n.computer,
                onPressed: () => _computer(context),
                icon: const Icon(Icons.computer),
              ),
              if (paired)
                PopupMenuButton<void>(
                  tooltip: l10n.moreOptions,
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      enabled: !library.bringing,
                      onTap: () => unawaited(_bring(context)),
                      child: bringLabel,
                    ),
                  ],
                ),
            ],
          ),
          // Com o computador pareado, os livros vêm de lá.
          floatingActionButton: paired || library.books.isEmpty
              ? null
              : FloatingActionButton.extended(
                  onPressed: library.bringing ? null : () => _bring(context),
                  icon: const Icon(Icons.add),
                  label: bringLabel,
                ),
          body: Column(
            children: [
              if (paired)
                if (_syncNews(l10n, sync) case final news?)
                  _SyncStrip(text: news, onOpen: () => _computer(context)),
              Expanded(
                child: library.books.isEmpty
                    ? _Empty(
                        paired: paired,
                        bringing: library.bringing,
                        onBring: () => _bring(context),
                        onPair: () => _computer(context),
                      )
                    : _books(context, paired: paired),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _books(BuildContext context, {required bool paired}) {
    final list = ListView.builder(
      // Curta ou não, a lista desce para sincronizar.
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      itemCount: library.books.length,
      itemBuilder: (context, i) {
        final b = library.books[i];
        return _BookCard(
          book: b,
          onOpen: b.title == null
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => BookPage(library: library, dir: b.dir),
                  ),
                ),
          onRemove: () => _remove(context, b),
        );
      },
    );
    if (!paired) return list;
    return RefreshIndicator(
      onRefresh: () async {
        final l10n = AppLocalizations.of(context);
        final messenger = ScaffoldMessenger.of(context);
        await sync.sync(asked: false);
        // Quem puxou a lista quer saber no que deu.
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
      child: list,
    );
  }
}

/// O que a sincronização tem a dizer: um problema que pede a pessoa, nenhum
/// livro escolhido, ou o que se escreveu e não tem como ir agora. Em dia, a
/// caminho ou só longe de casa é o normal, e o normal não se diz (D-139).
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
class _SyncStrip extends StatelessWidget {
  const _SyncStrip({required this.text, required this.onOpen});
  final String text;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surfaceContainer,
    child: InkWell(
      onTap: onOpen,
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
}

class _Empty extends StatelessWidget {
  const _Empty({
    required this.paired,
    required this.bringing,
    required this.onBring,
    required this.onPair,
  });
  final VoidCallback onPair;
  final bool paired, bringing;
  final VoidCallback onBring;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            Text(
              l10n.libraryEmptyTitle,
              style: text.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              paired ? l10n.libraryEmptyPaired : l10n.libraryEmptyBody,
              style: text.bodyLarge,
              textAlign: TextAlign.center,
            ),
            if (!paired) ...[
              const SizedBox(height: 24),
              FilledButton(
                onPressed: onPair,
                child: Text(l10n.computerPairTitle),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: bringing ? null : onBring,
                child: Text(bringing ? l10n.bringing : l10n.bringBook),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BookCard extends StatelessWidget {
  const _BookCard({
    required this.book,
    required this.onOpen,
    required this.onRemove,
  });
  final ShelfBook book;
  final VoidCallback? onOpen;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Card.filled(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 4, 16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      book.title ?? nameOf(book.dir),
                      style: text.titleLarge,
                    ),
                    if (book.author.isNotEmpty)
                      Text(book.author, style: text.bodyMedium),
                    const SizedBox(height: 4),
                    Text(
                      book.title == null
                          ? l10n.bookUnreadable
                          : l10n.words(book.words),
                      style: text.bodyMedium,
                    ),
                  ],
                ),
              ),
              PopupMenuButton<void>(
                tooltip: l10n.moreOptions,
                itemBuilder: (_) => [
                  PopupMenuItem(onTap: onRemove, child: Text(l10n.removeBook)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
