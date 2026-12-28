// A primeira tela: os livros que estão no telefone.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';
import '../phone.dart';
import '../sync.dart';
import '../theme.dart';
import 'book_page.dart';
import 'book_tiles.dart';
import 'computer_page.dart';
import 'parts.dart';
import 'sync_strip.dart';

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
          // Com o computador pareado, os livros vêm de lá.
          floatingActionButton: paired || library.books.isEmpty
              ? null
              : FloatingActionButton.extended(
                  onPressed: library.bringing ? null : () => _bring(context),
                  icon: const Icon(Icons.add),
                  label: bringLabel,
                ),
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                BookHeader(
                  title: l10n.libraryTitle,
                  action: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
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
                ),
                SyncStrip(sync: sync),
                Expanded(
                  child: library.books.isEmpty
                      ? _Empty(
                          paired: paired,
                          bringing: library.bringing,
                          onBring: () => _bring(context),
                          onPair: () => _computer(context),
                        )
                      : SyncPull(sync: sync, child: _books(context)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _books(BuildContext context) => ListView.builder(
    // Curta ou não, a lista desce para sincronizar.
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(24, 16, 24, 96),
    itemCount: library.books.length,
    itemBuilder: (context, i) {
      final b = library.books[i];
      return _BookCard(
        book: b,
        onOpen: b.title == null
            ? null
            : () => Navigator.of(context).push(bookRoute(library, sync, b.dir)),
        onRemove: () => _remove(context, b),
      );
    },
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
    final colors = Theme.of(context).colorScheme;
    final small = TextStyle(fontSize: 14, color: colors.onSurfaceVariant);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Floating(
        radius: 20,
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
                        style: bookTitleStyle(colors, 22),
                      ),
                      if (book.author.isNotEmpty)
                        Text(book.author, style: small),
                      const SizedBox(height: 4),
                      Text(
                        book.title == null
                            ? l10n.bookUnreadable
                            : l10n.words(book.words),
                        style: small,
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<void>(
                  tooltip: l10n.moreOptions,
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      onTap: onRemove,
                      child: Text(l10n.removeBook),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
