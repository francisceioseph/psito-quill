// O livro, a primeira tela do app (D-140): onde se parou, o manuscrito, os
// rascunhos e a referência numa lista só; a busca; as notas.
import 'dart:async';
import 'dart:isolate';

import 'package:flutter/material.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/paragraphs.dart';

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';
import '../sync.dart';
import 'book_tiles.dart';
import 'capture_sheet.dart';
import 'lost_page.dart';
import 'page_editor.dart';
import 'page_text.dart';
import 'reader_page.dart';
import 'search_view.dart';
import 'sync_strip.dart';
import 'title_dialog.dart';

Route<void> bookRoute(Library library, PhoneSync sync, String dir) =>
    MaterialPageRoute(
      builder: (_) => BookPage(library: library, sync: sync, dir: dir),
    );

typedef OpenDoc = void Function(ReadingDoc doc, {int? at, bool write});

class BookPage extends StatefulWidget {
  const BookPage({
    super.key,
    required this.library,
    required this.sync,
    required this.dir,
  });
  final Library library;
  final PhoneSync sync;
  final String dir;

  @override
  State<BookPage> createState() => _BookPageState();
}

class _BookPageState extends State<BookPage> {
  late Book? _book;
  late int _version;
  int _tab = 0;
  static const _bookTab = 0, _findTab = 1;

  String get _folder => nameOf(widget.dir);
  int get _currentVersion => widget.library.versions[_folder] ?? 0;

  @override
  void initState() {
    super.initState();
    // Já: um `late` com valor só se leria no primeiro aviso, tarde demais.
    _version = _currentVersion;
    _book = widget.library.open(widget.dir);
    widget.library
      ..opened(widget.dir)
      ..addListener(_onLibrary);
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

  void _read(ReadingDoc doc, {int? at, bool write = false}) => unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReaderPage(
          library: widget.library,
          book: widget.library.pending.over(_folder, _book!),
          dir: widget.dir,
          doc: doc,
          at: at,
          write: write,
        ),
      ),
    ),
  );

  Future<void> _capture() => captureIdea(
    context,
    library: widget.library,
    dir: widget.dir,
    messenger: ScaffoldMessenger.of(context),
    push: Navigator.of(context).push,
    kind: _tab == _bookTab ? IdeaKind.draft : IdeaKind.note,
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
    final linked = widget.library.isLinked(_folder);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(book.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            _Count(library: widget.library, folder: _folder, book: book),
          ],
        ),
        actions: [
          if (linked && _tab == _bookTab)
            IconButton(
              tooltip: l10n.chapterNew,
              onPressed: () => unawaited(
                newChapter(
                  context,
                  library: widget.library,
                  dir: widget.dir,
                  book: book,
                  onRead: _read,
                ),
              ),
              icon: const Icon(Icons.post_add),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          SyncStrip(sync: widget.sync),
          LostBanner(library: widget.library, folder: _folder),
          Expanded(
            child: switch (_tab) {
              _bookTab => SyncPull(
                sync: widget.sync,
                child: _BookList(
                  library: widget.library,
                  dir: widget.dir,
                  book: book,
                  linked: linked,
                  onRead: _read,
                ),
              ),
              _findTab => SearchView(
                library: widget.library,
                dir: widget.dir,
                book: book,
                onOpen: _read,
              ),
              _ => _Notes(
                library: widget.library,
                dir: widget.dir,
                book: book,
                onRead: _read,
              ),
            },
          ),
        ],
      ),
      // Numa cópia solta, uma ideia não teria para onde ir.
      floatingActionButton: linked && _tab != _findTab
          ? FloatingActionButton.extended(
              onPressed: () => unawaited(_capture()),
              icon: const Icon(Icons.edit_outlined),
              label: Text(l10n.ideaNew),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.menu_book_outlined),
            selectedIcon: const Icon(Icons.menu_book),
            label: l10n.tabBook,
          ),
          NavigationDestination(
            icon: const Icon(Icons.search),
            label: l10n.find,
          ),
          NavigationDestination(
            icon: const Icon(Icons.sticky_note_2_outlined),
            selectedIcon: const Icon(Icons.sticky_note_2),
            label: l10n.tabNotes,
          ),
        ],
      ),
    );
  }
}

/// As palavras do livro e, num livro em que se escreve daqui, as de hoje.
class _Count extends StatelessWidget {
  const _Count({
    required this.library,
    required this.folder,
    required this.book,
  });
  final Library library;
  final String folder;
  final Book book;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([library, library.pending]),
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      final theme = Theme.of(context);
      final book = library.pending.over(folder, this.book);
      final words = book.chapters.fold(
        0,
        (n, c) => n + library.wordsOf(folder, c),
      );
      final goal = book.goals.daily;
      final today = library.isLinked(folder)
          ? library.writtenToday(folder, book)
          : 0;
      return Text(
        [
          l10n.words(words),
          if (goal != null && library.isLinked(folder))
            l10n.wordsTodayOf(today, goal)
          else if (today > 0)
            l10n.wordsToday(today),
        ].join(' · '),
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    },
  );
}

/// Um capítulo novo, depois de [after] ou no fim do livro: o título, e a página
/// já pronta para escrever, no estilo do texto do vizinho.
Future<void> newChapter(
  BuildContext context, {
  required Library library,
  required String dir,
  required Book book,
  BookNode? after,
  required OpenDoc onRead,
}) async {
  final l10n = AppLocalizations.of(context), folder = nameOf(dir);
  final title = await askTitle(
    context,
    heading: l10n.chapterNew,
    action: l10n.draftCreate,
  );
  if (title == null || !context.mounted) return;
  final near = after ?? library.pending.over(folder, book).chapters.lastOrNull;
  final file = near?.file;
  final like = file == null || file.startsWith('/') || file.contains('..')
      ? null
      : await _parasOf('$dir/$file');
  if (!context.mounted) return;
  final style = like == null ? bodyStyle : PageEditor.mostUsedStyle(like.paras);
  final id = library.pending.addChapter(
    folder,
    title,
    after: near?.id ?? '',
    paras: [Para(style, const [], align: ParaAlign.style)],
  );
  library.startsAt(folder, id, 0);
  onRead(
    ReadingDoc.chapter(library.pending.over(folder, book).find(id)!.$1),
    write: true,
  );
}

/// Fora da função de cima: o isolate só leva o caminho.
Future<ParaDoc?> _parasOf(String path) =>
    Isolate.run(() => readParagraphs(path));

class _BookList extends StatelessWidget {
  const _BookList({
    required this.library,
    required this.dir,
    required this.book,
    required this.linked,
    required this.onRead,
  });
  final Library library;
  final String dir;
  final Book book;
  final bool linked;
  final OpenDoc onRead;

  /// Um rascunho novo: o título, e a página já pronta para escrever.
  Future<void> _newDraft(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final title = await askTitle(
      context,
      heading: l10n.draftNew,
      action: l10n.draftCreate,
    );
    if (title == null) return;
    final id = library.pending.addDraft(nameOf(dir), title);
    onRead(ReadingDoc.fresh(id, title), write: true);
  }

  /// Segurar um capítulo: o título dele, e um novo depois.
  Future<void> _actions(
    BuildContext context,
    BookNode node, {
    required bool inBook,
  }) async {
    final l10n = AppLocalizations.of(context);
    final after = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(l10n.chapterRename),
              onTap: () => Navigator.pop(context, false),
            ),
            if (inBook)
              ListTile(
                leading: const Icon(Icons.post_add),
                title: Text(l10n.chapterNewAfter),
                onTap: () => Navigator.pop(context, true),
              ),
          ],
        ),
      ),
    );
    if (after == null || !context.mounted) return;
    if (after) {
      return newChapter(
        context,
        library: library,
        dir: dir,
        book: book,
        after: node,
        onRead: onRead,
      );
    }
    final title = await askTitle(
      context,
      heading: l10n.chapterRename,
      action: l10n.chapterRenameDo,
      title: node.title,
    );
    if (title == null || title == node.title) return;
    library.pending.putTitle(nameOf(dir), node.id, node.title, title);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([library, library.pending]),
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      final folder = nameOf(dir), pending = library.pending;
      final book = pending.over(folder, this.book);
      final lastId = library.lastRead(dir);
      final last = lastId == null ? null : book.find(lastId)?.$1;
      // Os nascidos aqui, até a cópia nova os trazer.
      final fresh = [
        for (final d in pending.draftsOf(folder))
          if (book.findAny(d.id) == null) d,
      ];
      Widget tile(BookNode n, ReadingDoc doc) => ChapterTile(
        node: n,
        plan: pending.planOf(folder, n),
        state: pending.stateOf(folder, n.id),
        words: library.wordsOf(folder, n),
        loose: !doc.inManuscript,
        onTap: () => onRead(doc),
        onLongPress: linked
            ? () => unawaited(_actions(context, n, inBook: doc.inManuscript))
            : null,
      );
      // Uma lista só; as linhas se montam ao aparecer.
      final rows = <Widget Function()>[
        if (last != null)
          () => _Continue(
            title: last.title,
            excerpt: library.excerptOf(dir),
            onTap: () => onRead(ReadingDoc.chapter(last)),
          ),
        if (book.chapters.isEmpty) () => _Nothing(l10n.noChapters),
        for (final n in book.nodes) ...[
          if (n.isPart)
            () => BookSection(n.title)
          else
            () => tile(n, ReadingDoc.chapter(n)),
          for (final c in n.children) () => tile(c, ReadingDoc.chapter(c)),
        ],
        if (linked || book.drafts.isNotEmpty || fresh.isNotEmpty)
          () => BookSection(
            l10n.drafts,
            action: !linked
                ? null
                : IconButton(
                    tooltip: l10n.draftNew,
                    onPressed: () => unawaited(_newDraft(context)),
                    icon: const Icon(Icons.add),
                  ),
          ),
        for (final d in fresh)
          () => ListTile(
            title: Text(d.title),
            subtitle: Text(l10n.draftFresh),
            onTap: () => onRead(ReadingDoc.fresh(d.id, d.title)),
          ),
        for (final n in book.drafts) () => tile(n, ReadingDoc.loose(n)),
        if (book.references.isNotEmpty) () => BookSection(l10n.references),
        for (final n in book.references) () => tile(n, ReadingDoc.loose(n)),
      ];
      return ListView.builder(
        // Curta ou não, a lista desce para sincronizar.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 88),
        itemCount: rows.length,
        itemBuilder: (context, i) => rows[i](),
      );
    },
  );
}

class _Continue extends StatelessWidget {
  const _Continue({
    required this.title,
    required this.excerpt,
    required this.onTap,
  });
  final String title;

  /// O começo do parágrafo em que se parou.
  final String excerpt;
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
                  AppLocalizations.of(context).continueIn,
                  style: theme.textTheme.labelLarge?.copyWith(color: on),
                ),
                Text(
                  title,
                  style: theme.textTheme.titleLarge?.copyWith(color: on),
                ),
                if (excerpt.isNotEmpty && excerpt != title) ...[
                  const SizedBox(height: 4),
                  Text(
                    excerpt,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(color: on),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Notes extends StatelessWidget {
  const _Notes({
    required this.library,
    required this.dir,
    required this.book,
    required this.onRead,
  });
  final Library library;
  final String dir;
  final Book book;
  final OpenDoc onRead;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library.pending,
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      final fresh = [
        for (final n in library.pending.notesOf(nameOf(dir)))
          if (!book.notes.any((x) => x.id == n.id)) n,
      ];
      if (book.notes.isEmpty && fresh.isEmpty) return _Nothing(l10n.noNotes);
      return ListView(
        padding: const EdgeInsets.only(bottom: 88),
        children: [
          for (final kind in NoteKind.values)
            if ([
                  for (final n in fresh)
                    if (n.kind == kind)
                      ListTile(
                        title: Text(n.name),
                        subtitle: Text(l10n.draftFresh),
                        onTap: () => onRead(ReadingDoc.fresh(n.id, n.name)),
                      ),
                  for (final n in book.notes)
                    if (n.kind == kind)
                      ListTile(
                        title: Text(n.name),
                        subtitle: n.aliases.isEmpty
                            ? null
                            : Text(l10n.aliases(n.aliases.join(', '))),
                        onTap: () => onRead(ReadingDoc.note(n)),
                      ),
                ]
                case final tiles when tiles.isNotEmpty) ...[
              BookSection(kindLabel(l10n, kind)),
              ...tiles,
            ],
        ],
      );
    },
  );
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
