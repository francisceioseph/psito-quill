// O livro: o manuscrito em árvore, as notas e o que fica fora do manuscrito.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/merge.dart';

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';
import '../pending.dart';
import '../theme.dart';
import 'doc_state.dart';
import 'lost_page.dart';
import 'page_text.dart';
import 'plan_sheet.dart';
import 'reader_page.dart';

class BookPage extends StatefulWidget {
  const BookPage({super.key, required this.library, required this.dir});
  final Library library;
  final String dir;

  @override
  State<BookPage> createState() => _BookPageState();
}

class _BookPageState extends State<BookPage> {
  late Book? _book;
  late int _version;
  int _tab = 0;

  int get _currentVersion => widget.library.versions[nameOf(widget.dir)] ?? 0;

  @override
  void initState() {
    super.initState();
    // Já: um `late` com valor só se leria no primeiro aviso, tarde demais.
    _version = _currentVersion;
    _book = widget.library.open(widget.dir);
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

  void _read(ReadingDoc doc, {bool write = false}) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ReaderPage(
            library: widget.library,
            book: _book!,
            dir: widget.dir,
            doc: doc,
            write: write,
          ),
        ),
      );

  /// Um rascunho novo: o título, e a página já pronta para escrever.
  Future<void> _newDraft() async {
    final title = await showDialog<String>(
      context: context,
      builder: (_) => const _DraftDialog(),
    );
    if (title == null || !mounted) return;
    final id = widget.library.pending.addDraft(nameOf(widget.dir), title);
    _read(ReadingDoc.fresh(id, title), write: true);
  }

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
      body: Column(
        children: [
          LostBanner(library: widget.library, folder: nameOf(widget.dir)),
          Expanded(
            child: switch (_tab) {
              0 => _Manuscript(
                library: widget.library,
                dir: widget.dir,
                book: book,
                onRead: _read,
              ),
              1 => _Notes(book: book, onRead: _read),
              _ => _Others(
                library: widget.library,
                dir: widget.dir,
                book: book,
                onRead: _read,
              ),
            },
          ),
        ],
      ),
      floatingActionButton:
          _tab == 2 && widget.library.isLinked(nameOf(widget.dir))
          ? FloatingActionButton.extended(
              onPressed: () => unawaited(_newDraft()),
              icon: const Icon(Icons.add),
              label: Text(AppLocalizations.of(context).draftNew),
            )
          : null,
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
      listenable: Listenable.merge([library, library.pending]),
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
                    plan: library.pending.planOf(nameOf(dir), n),
                    state: library.pending.stateOf(nameOf(dir), n.id),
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
  const _ChapterTile({
    required this.node,
    required this.plan,
    required this.state,
    required this.onTap,
  });
  final BookNode node;

  /// O da cópia, com o que se mudou aqui.
  final NodePlan plan;
  final DocState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final beats = plan.beats;
    final color = labelColor(theme.colorScheme, node.label);
    return ListTile(
      onTap: onTap,
      title: Text(node.title),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              statusLabel(l10n, plan.status),
              l10n.words(node.words),
              if (beats.isNotEmpty)
                l10n.beatsProgress(
                  beats.where((b) => b.done).length,
                  beats.length,
                ),
            ].join(' · '),
          ),
          if (docStateText(l10n, state) case final s?) Text(s),
          if (plan.synopsis.isNotEmpty)
            Text(
              plan.synopsis,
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
  const _Others({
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
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: library.pending,
      builder: (context, _) {
        // Os nascidos aqui, até a cópia nova os trazer.
        final fresh = [
          for (final d in library.pending.draftsOf(nameOf(dir)))
            if (book.findAny(d.id) == null) d,
        ];
        if (book.drafts.isEmpty && book.references.isEmpty && fresh.isEmpty) {
          return _Nothing(l10n.noOthers);
        }
        Widget loose(BookNode n) => ListTile(
          title: Text(n.title),
          subtitle: Text(l10n.words(n.words)),
          onTap: () => onRead(ReadingDoc.loose(n)),
        );
        return ListView(
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            if (book.drafts.isNotEmpty || fresh.isNotEmpty)
              _Section(l10n.drafts),
            for (final d in fresh)
              ListTile(
                title: Text(d.title),
                subtitle: Text(l10n.draftFresh),
                onTap: () => onRead(ReadingDoc.fresh(d.id, d.title)),
              ),
            for (final n in book.drafts) loose(n),
            if (book.references.isNotEmpty) _Section(l10n.references),
            for (final n in book.references) loose(n),
          ],
        );
      },
    );
  }
}

class _DraftDialog extends StatefulWidget {
  const _DraftDialog();
  @override
  State<_DraftDialog> createState() => _DraftDialogState();
}

class _DraftDialogState extends State<_DraftDialog> {
  final _title = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _done() {
    final t = _title.text.trim();
    if (t.isNotEmpty) Navigator.pop(context, t);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.draftNew),
      content: TextField(
        controller: _title,
        autofocus: true,
        maxLength: 80,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: l10n.draftTitle),
        onSubmitted: (_) => _done(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _done, child: Text(l10n.draftCreate)),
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
