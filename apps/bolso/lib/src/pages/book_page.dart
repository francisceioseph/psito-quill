// O livro: o manuscrito em árvore, as notas e o que fica fora do manuscrito.
import 'package:flutter/material.dart';
import 'package:psito_quill_book/beats.dart';
import 'package:psito_quill_book/book.dart';

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';
import '../theme.dart';
import 'reader_page.dart';

class BookPage extends StatefulWidget {
  const BookPage({super.key, required this.library, required this.dir});
  final Library library;
  final String dir;

  @override
  State<BookPage> createState() => _BookPageState();
}

class _BookPageState extends State<BookPage> {
  late Book? _book = widget.library.open(widget.dir);
  late int _version = _currentVersion;
  int _tab = 0;

  int get _currentVersion => widget.library.versions[nameOf(widget.dir)] ?? 0;

  @override
  void initState() {
    super.initState();
    widget.library.addListener(_onLibrary);
  }

  @override
  void dispose() {
    widget.library.removeListener(_onLibrary);
    super.dispose();
  }

  /// O acerto trocou este livro: a árvore nova.
  void _onLibrary() {
    if (_version == _currentVersion) return;
    setState(() {
      _version = _currentVersion;
      _book = widget.library.open(widget.dir);
    });
  }

  void _read(ReadingDoc doc) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ReaderPage(
        library: widget.library,
        book: _book!,
        dir: widget.dir,
        doc: doc,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final book = _book;
    if (book == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(l10n.bookUnreadable)),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(book.title)),
      body: switch (_tab) {
        0 => _Manuscript(
          library: widget.library,
          dir: widget.dir,
          book: book,
          onRead: _read,
        ),
        1 => _Notes(book: book, onRead: _read),
        _ => _Others(book: book, onRead: _read),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.menu_book_outlined),
            selectedIcon: const Icon(Icons.menu_book),
            label: l10n.tabManuscript,
          ),
          NavigationDestination(
            icon: const Icon(Icons.sticky_note_2_outlined),
            selectedIcon: const Icon(Icons.sticky_note_2),
            label: l10n.tabNotes,
          ),
          NavigationDestination(
            icon: const Icon(Icons.folder_outlined),
            selectedIcon: const Icon(Icons.folder),
            label: l10n.tabOthers,
          ),
        ],
      ),
    );
  }
}

String statusLabel(AppLocalizations l10n, ChapterStatus s) => switch (s) {
  ChapterStatus.draft => l10n.statusDraft,
  ChapterStatus.revision => l10n.statusRevision,
  ChapterStatus.done => l10n.statusDone,
};

String _kindLabel(AppLocalizations l10n, NoteKind k) => switch (k) {
  NoteKind.character => l10n.kindCharacter,
  NoteKind.place => l10n.kindPlace,
  NoteKind.faction => l10n.kindFaction,
  NoteKind.term => l10n.kindTerm,
  NoteKind.timeline => l10n.kindTimeline,
};

class _Manuscript extends StatelessWidget {
  const _Manuscript({
    required this.library,
    required this.dir,
    required this.book,
    required this.onRead,
  });
  final Library library;
  final String dir;
  final Book book;
  final void Function(ReadingDoc) onRead;

  @override
  Widget build(BuildContext context) {
    if (book.chapters.isEmpty) {
      return _Nothing(AppLocalizations.of(context).noChapters);
    }
    // A árvore numa lista só: a parte, os capítulos dela.
    final rows = [
      for (final n in book.nodes) ...[n, ...n.children],
    ];
    return ListenableBuilder(
      listenable: library,
      builder: (context, _) {
        final lastId = library.lastRead(dir);
        final last = lastId == null ? null : book.find(lastId)?.$1;
        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 24),
          itemCount: rows.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return last == null
                  ? const SizedBox.shrink()
                  : _Continue(
                      title: last.title,
                      onTap: () => onRead(ReadingDoc.chapter(last)),
                    );
            }
            final n = rows[i - 1];
            return n.isPart
                ? _Section(n.title)
                : _ChapterTile(
                    node: n,
                    onTap: () => onRead(ReadingDoc.chapter(n)),
                  );
          },
        );
      },
    );
  }
}

class _Continue extends StatelessWidget {
  const _Continue({required this.title, required this.onTap});
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final on = theme.colorScheme.onPrimaryContainer;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Card.filled(
        color: theme.colorScheme.primaryContainer,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context).continueReading,
                  style: theme.textTheme.labelLarge?.copyWith(color: on),
                ),
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(color: on),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    ),
  );
}

class _ChapterTile extends StatelessWidget {
  const _ChapterTile({required this.node, required this.onTap});
  final BookNode node;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final p = beatProgress(node);
    final color = labelColor(theme.colorScheme, node.label);
    return ListTile(
      onTap: onTap,
      title: Text(node.title),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              statusLabel(l10n, node.status),
              l10n.words(node.words),
              if (p != null) l10n.beatsProgress(p.done, p.total),
            ].join(' · '),
          ),
          if (node.synopsis.isNotEmpty)
            Text(
              node.synopsis,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
        ],
      ),
      trailing: color == null
          ? null
          : DecoratedBox(
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: const SizedBox.square(dimension: 12),
            ),
    );
  }
}

class _Notes extends StatelessWidget {
  const _Notes({required this.book, required this.onRead});
  final Book book;
  final void Function(ReadingDoc) onRead;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (book.notes.isEmpty) return _Nothing(l10n.noNotes);
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        for (final kind in NoteKind.values)
          if (book.notes.where((n) => n.kind == kind).toList() case final notes
              when notes.isNotEmpty) ...[
            _Section(_kindLabel(l10n, kind)),
            for (final n in notes)
              ListTile(
                title: Text(n.name),
                subtitle: n.aliases.isEmpty
                    ? null
                    : Text(l10n.aliases(n.aliases.join(', '))),
                onTap: () => onRead(ReadingDoc.note(n)),
              ),
          ],
      ],
    );
  }
}

class _Others extends StatelessWidget {
  const _Others({required this.book, required this.onRead});
  final Book book;
  final void Function(ReadingDoc) onRead;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (book.drafts.isEmpty && book.references.isEmpty) {
      return _Nothing(l10n.noOthers);
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        for (final (title, nodes) in [
          (l10n.drafts, book.drafts),
          (l10n.references, book.references),
        ])
          if (nodes.isNotEmpty) ...[
            _Section(title),
            for (final n in nodes)
              ListTile(
                title: Text(n.title),
                subtitle: Text(l10n.words(n.words)),
                onTap: () => onRead(ReadingDoc.loose(n)),
              ),
          ],
      ],
    );
  }
}

class _Nothing extends StatelessWidget {
  const _Nothing(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Text(text, textAlign: TextAlign.center),
    ),
  );
}
