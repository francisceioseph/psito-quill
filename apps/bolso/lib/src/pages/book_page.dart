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
import '../theme.dart';
import 'book_nav.dart';
import 'book_tiles.dart';
import 'capture_sheet.dart';
import 'computer_page.dart';
import 'lost_page.dart';
import 'page_editor.dart';
import 'page_text.dart';
import 'parts.dart';
import 'proposals_page.dart';
import 'reader_page.dart';
import 'search_view.dart';
import 'size_sheet.dart';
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

  /// Onde o fechar da busca volta.
  int _before = _bookTab;

  void _go(int tab) => setState(() {
    if (_tab != _findTab) _before = _tab;
    _tab = tab;
  });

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

  /// O menu do canto: o que não é do dia a dia.
  Future<void> _menu(Book book, {required bool linked}) async {
    final l10n = AppLocalizations.of(context);
    final run = await showModalBottomSheet<VoidCallback>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        Widget row(IconData icon, String label, VoidCallback run) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          leading: Icon(icon),
          title: Text(label),
          onTap: () => Navigator.pop(context, run),
        );
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              children: [
                if (linked)
                  row(
                    Icons.post_add,
                    l10n.chapterNew,
                    () => unawaited(
                      newChapter(
                        this.context,
                        library: widget.library,
                        dir: widget.dir,
                        book: book,
                        onRead: _read,
                      ),
                    ),
                  ),
                row(Icons.format_size, l10n.textSize, _size),
                row(
                  Icons.shelves,
                  l10n.libraryTitle,
                  () => Navigator.of(this.context).popUntil((r) => r.isFirst),
                ),
                row(
                  Icons.computer,
                  l10n.computer,
                  () => unawaited(
                    Navigator.of(this.context).push(computerRoute(widget.sync)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (mounted) run?.call();
  }

  void _size() => unawaited(
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) =>
          SizeSheet(library: widget.library, folder: _folder, fonts: const {}),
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
    final linked = widget.library.isLinked(_folder);
    final header = BookHeader(
      title: book.title,
      about: _Count(library: widget.library, folder: _folder, book: book),
      action: IconButton(
        tooltip: l10n.bookMenu,
        onPressed: () => unawaited(_menu(book, linked: linked)),
        icon: const Icon(Icons.drag_handle),
      ),
    );
    return PopScope(
      canPop: _tab == _bookTab,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _go(_tab == _findTab ? _before : _bookTab);
      },
      child: Scaffold(
        // A lista passa por baixo da barra que flutua.
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              SyncStrip(sync: widget.sync),
              LostBanner(library: widget.library, folder: _folder),
              Expanded(
                child: switch (_tab) {
                  _bookTab => SyncPull(
                    sync: widget.sync,
                    child: _BookList(
                      header: header,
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
                    onClose: () => _go(_before),
                  ),
                  _ => _Notes(
                    header: header,
                    library: widget.library,
                    dir: widget.dir,
                    book: book,
                    onRead: _read,
                  ),
                },
              ),
            ],
          ),
        ),
        bottomNavigationBar: _tab == _findTab
            ? null
            : BookNav(
                tab: _tab,
                onTab: _go,
                onCapture: linked ? () => unawaited(_capture()) : null,
              ),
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
        ].join(', '),
        style: TextStyle(
          fontSize: 14,
          height: 1.43,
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
    required this.header,
    required this.library,
    required this.dir,
    required this.book,
    required this.linked,
    required this.onRead,
  });
  final Widget header;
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
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    node.title,
                    style: bookTitleStyle(Theme.of(context).colorScheme, 22),
                  ),
                  Text(
                    chapterFacts(
                      l10n,
                      library.pending.planOf(nameOf(dir), node),
                      library.wordsOf(nameOf(dir), node),
                      loose: !inBook,
                    ),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              leading: const Icon(Icons.edit_outlined),
              title: Text(l10n.chapterRename),
              onTap: () => Navigator.pop(context, false),
            ),
            if (inBook)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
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
        () => header,
        if (linked) () => ProposalsTile(library: library, dir: dir),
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
          () => BookRow(
            leading: const StatusMark(ChapterStatus.draft),
            title: d.title,
            about: l10n.draftFresh,
            onTap: () => onRead(ReadingDoc.fresh(d.id, d.title)),
          ),
        for (final n in book.drafts) () => tile(n, ReadingDoc.loose(n)),
        if (book.references.isNotEmpty) () => BookSection(l10n.references),
        for (final n in book.references) () => tile(n, ReadingDoc.loose(n)),
      ];
      return ListView.builder(
        // Curta ou não, a lista desce para sincronizar.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 16,
        ),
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
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 10),
      child: Floating(
        radius: 20,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  AppLocalizations.of(context).continueIn,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.primary,
                  ),
                ),
                Text(title, style: bookTitleStyle(colors, 22)),
                if (excerpt.isNotEmpty && excerpt != title) ...[
                  const SizedBox(height: 6),
                  Text(
                    excerpt,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.6,
                      color: colors.onSurfaceVariant,
                    ),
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
    required this.header,
    required this.library,
    required this.dir,
    required this.book,
    required this.onRead,
  });
  final Widget header;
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
      return ListView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 16,
        ),
        children: [
          header,
          if (book.notes.isEmpty && fresh.isEmpty) _Nothing(l10n.noNotes),
          for (final kind in NoteKind.values)
            if ([
                  for (final n in fresh)
                    if (n.kind == kind)
                      BookRow(
                        title: n.name,
                        about: l10n.draftFresh,
                        onTap: () => onRead(ReadingDoc.fresh(n.id, n.name)),
                      ),
                  for (final n in book.notes)
                    if (n.kind == kind)
                      BookRow(
                        title: n.name,
                        about: n.aliases.isEmpty
                            ? ''
                            : l10n.aliases(n.aliases.join(', ')),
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
