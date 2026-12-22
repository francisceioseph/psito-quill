// A leitura de um capítulo, de uma nota ou de um texto fora do manuscrito.
//
// A lista é montada aos poucos (só os parágrafos da tela), e abre no ponto em
// que a leitura parou sem medir o que vem antes: o parágrafo guardado é o
// `center` do CustomScrollView, os de antes crescem para cima.
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/chapter_text.dart';

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';
import '../theme.dart';
import 'block_view.dart';
import 'plan_sheet.dart';

/// O que se lê: o id e o arquivo (relativo à pasta do livro), e a ficha do
/// capítulo, se é um.
class ReadingDoc {
  ReadingDoc.chapter(BookNode this.node)
    : id = node.id,
      note = null,
      inManuscript = true;
  ReadingDoc.loose(BookNode this.node)
    : id = node.id,
      note = null,
      inManuscript = false;
  ReadingDoc.note(BookNote this.note)
    : id = note.id,
      node = null,
      inManuscript = false;

  final String id;
  final bool inManuscript;
  final BookNode? node;
  final BookNote? note;

  String get title => node?.title ?? note!.name;
  String? get file => node != null ? node!.file : note!.file;
}

class ReaderPage extends StatefulWidget {
  const ReaderPage({
    super.key,
    required this.library,
    required this.book,
    required this.dir,
    required this.doc,
  });
  final Library library;
  final Book book;
  final String dir;
  final ReadingDoc doc;

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  final _center = GlobalKey();
  final _scroll = ScrollController();

  /// Os parágrafos montados agora, pelo índice.
  final _built = <int, BuildContext>{};

  /// Quanto do texto já passou, de 0 a 1.
  final _progress = ValueNotifier<double>(0);

  ChapterText? _text;
  bool _failed = false;

  /// Os caracteres até o fim de cada bloco (para o progresso).
  List<int> _ends = const [];
  int _start = 0;

  @override
  void initState() {
    super.initState();
    widget.library.readerOpened();
    _load();
  }

  @override
  void dispose() {
    widget.library.readerClosed();
    _scroll.dispose();
    _progress.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final file = widget.doc.file;
    // O caminho vem do `livro.json`: não sai da pasta do livro.
    final safe = file != null && !file.startsWith('/') && !file.contains('..');
    final path = '${widget.dir}/$file';
    final text = safe && File(path).existsSync() ? await _parse(path) : null;
    if (!mounted) return;
    setState(() {
      _text = text;
      _failed = text == null;
      if (text == null) return;
      var sum = 0;
      _ends = [for (final b in text.blocks) sum += b.text.length + 1];
      final point = widget.library.pointOf(widget.dir, widget.doc.id);
      _start = point < text.blocks.length ? point : 0;
    });
    if (text != null) {
      _settleAfterFrame();
    }
  }

  /// Estático, para o isolate não levar o State junto.
  static Future<ChapterText?> _parse(String path) =>
      Isolate.run(() => readChapterText(path));

  /// O fim da rolagem chega antes do quadro que põe os parágrafos no lugar.
  void _settleAfterFrame() => WidgetsBinding.instance
    ..addPostFrameCallback((_) => _settle())
    ..ensureVisualUpdate();

  /// Depois de rolar: guarda o primeiro parágrafo da tela e o progresso.
  void _settle() {
    if (!mounted || _built.isEmpty || _ends.isEmpty) return;
    int? first, last;
    for (final MapEntry(key: i, value: c) in _built.entries) {
      final box = c.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final port = RenderAbstractViewport.maybeOf(box);
      if (port is! RenderBox) continue;
      final top = box
          .localToGlobal(Offset.zero, ancestor: port as RenderBox)
          .dy;
      final height = (port as RenderBox).size.height;
      if (top + box.size.height <= 1 || top >= height) continue;
      if (first == null || i < first) first = i;
      if (last == null || i > last) last = i;
    }
    if (first == null || last == null) return;
    _progress.value = _ends[last] / _ends.last;
    widget.library.keepPoint(
      widget.dir,
      widget.doc.id,
      first,
      isChapter: widget.doc.inManuscript,
    );
  }

  void _go(ReadingDoc doc, {bool replace = false}) {
    final route = MaterialPageRoute<void>(
      builder: (_) => ReaderPage(
        library: widget.library,
        book: widget.book,
        dir: widget.dir,
        doc: doc,
      ),
    );
    if (replace) {
      Navigator.of(context).pushReplacement(route);
    } else {
      Navigator.of(context).push(route);
    }
  }

  /// Um toque num link: só os do livro abrem (`quill:nota/<id>`,
  /// `quill:capitulo/<id>`). Os da internet não levam a lugar nenhum: o app
  /// não usa a rede.
  void _followLink(String href) {
    final m = _bookLink.firstMatch(href);
    if (m == null) return;
    final id = m[2]!;
    if (m[1] == 'nota') {
      for (final n in widget.book.notes) {
        if (n.id == id) return _go(ReadingDoc.note(n));
      }
    } else {
      final chapter = widget.book.find(id)?.$1;
      if (chapter != null && !chapter.isPart) {
        return _go(ReadingDoc.chapter(chapter));
      }
      final loose = widget.book.findAny(id);
      if (loose != null && !loose.isPart) return _go(ReadingDoc.loose(loose));
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).linkGone)),
      );
  }

  static final _bookLink = RegExp(r'^quill:(nota|capitulo)/(.+)$');

  void _showNote(int index, String label) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.footnote(label),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              BlockView(
                block: TextBlock(BlockKind.paragraph, _text!.notes[index]),
                style: _style(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  TextStyle _style(BuildContext context) =>
      readingStyle(Theme.of(context).colorScheme, widget.library.textStep);

  void _showSize() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => _SizeSheet(library: widget.library),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final node = widget.doc.node;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.doc.title),
        actions: [
          if (node != null)
            IconButton(
              tooltip: l10n.plan,
              onPressed: () => showPlanSheet(context, node),
              icon: const Icon(Icons.checklist),
            ),
          IconButton(
            tooltip: l10n.textSize,
            onPressed: _showSize,
            icon: const Icon(Icons.format_size),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(2),
          child: ExcludeSemantics(
            child: ValueListenableBuilder(
              valueListenable: _progress,
              builder: (context, v, _) =>
                  LinearProgressIndicator(value: v, minHeight: 2),
            ),
          ),
        ),
      ),
      body: _body(context, l10n),
    );
  }

  Widget _body(BuildContext context, AppLocalizations l10n) {
    if (_failed) return _Message(l10n.chapterUnreadable);
    final text = _text;
    // Um capítulo se lê em milissegundos: sem animação de espera.
    if (text == null) return const SizedBox.shrink();
    if (text.blocks.isEmpty) return _Message(l10n.chapterEmpty);
    return ListenableBuilder(
      listenable: widget.library,
      builder: (context, _) {
        final style = _style(context);
        Widget item(int i) => _Tracked(
          index: i,
          built: _built,
          child: BlockView(
            block: text.blocks[i],
            style: style,
            onLink: _followLink,
            onNote: _showNote,
          ),
        );
        return NotificationListener<ScrollEndNotification>(
          onNotification: (_) {
            _settleAfterFrame();
            return false;
          },
          child: Scrollbar(
            controller: _scroll,
            child: CustomScrollView(
              key: const Key('leitura'),
              controller: _scroll,
              center: _center,
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                  sliver: SliverList.builder(
                    itemCount: _start,
                    itemBuilder: (_, i) => item(_start - 1 - i),
                  ),
                ),
                SliverPadding(
                  key: _center,
                  padding: EdgeInsets.fromLTRB(24, _start == 0 ? 16 : 0, 24, 0),
                  sliver: SliverList.builder(
                    itemCount: text.blocks.length - _start,
                    itemBuilder: (_, i) => item(_start + i),
                  ),
                ),
                if (widget.doc.inManuscript)
                  SliverToBoxAdapter(child: _neighbors(l10n)),
                const SliverSafeArea(
                  top: false,
                  sliver: SliverToBoxAdapter(child: SizedBox(height: 32)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// No fim do capítulo: o próximo e o anterior.
  Widget _neighbors(AppLocalizations l10n) {
    final all = widget.book.chapters.toList();
    final at = all.indexWhere((c) => c.id == widget.doc.id);
    final before = at > 0 ? all[at - 1] : null;
    final after = at >= 0 && at + 1 < all.length ? all[at + 1] : null;
    Widget row(String label, BookNode n, IconData icon) => ListTile(
      title: Text(n.title),
      subtitle: Text(label),
      trailing: Icon(icon),
      onTap: () => _go(ReadingDoc.chapter(n), replace: true),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: Column(
        children: [
          const Divider(),
          if (after != null)
            row(l10n.nextChapter, after, Icons.arrow_forward)
          else
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l10n.endOfBook),
            ),
          if (before != null)
            row(l10n.previousChapter, before, Icons.arrow_back),
        ],
      ),
    );
  }
}

/// Um parágrafo que se registra enquanto está montado, para o [_settle] achar
/// o primeiro da tela sem percorrer a árvore.
class _Tracked extends StatefulWidget {
  const _Tracked({
    required this.index,
    required this.built,
    required this.child,
  });
  final int index;
  final Map<int, BuildContext> built;
  final Widget child;

  @override
  State<_Tracked> createState() => _TrackedState();
}

class _TrackedState extends State<_Tracked> {
  @override
  void initState() {
    super.initState();
    widget.built[widget.index] = context;
  }

  @override
  void dispose() {
    if (identical(widget.built[widget.index], context)) {
      widget.built.remove(widget.index);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Message extends StatelessWidget {
  const _Message(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Text(text, textAlign: TextAlign.center),
    ),
  );
}

class _SizeSheet extends StatelessWidget {
  const _SizeSheet({required this.library});
  final Library library;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: ListenableBuilder(
          listenable: library,
          builder: (context, _) => Row(
            children: [
              IconButton(
                tooltip: l10n.smaller,
                onPressed: library.textStep == 0
                    ? null
                    : () => library.setTextStep(library.textStep - 1),
                icon: const Icon(Icons.text_decrease),
              ),
              Expanded(
                child: Slider(
                  value: library.textStep.toDouble(),
                  max: Library.maxTextStep.toDouble(),
                  divisions: Library.maxTextStep,
                  label: '${readingSizes[library.textStep].round()}',
                  onChanged: (v) => library.setTextStep(v.round()),
                ),
              ),
              IconButton(
                tooltip: l10n.larger,
                onPressed: library.textStep == Library.maxTextStep
                    ? null
                    : () => library.setTextStep(library.textStep + 1),
                icon: const Icon(Icons.text_increase),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
