// A leitura de um capítulo, de uma nota ou de um texto fora do manuscrito.
//
// A lista é montada aos poucos (só os parágrafos da tela), e abre no ponto em
// que a leitura parou sem medir o que vem antes: o parágrafo guardado é o
// `center` do CustomScrollView, os de antes crescem para cima.
//
// Num livro do computador pareado, o que se escreveu aqui aparece por cima da
// cópia, e o lápis abre a escrita (`writer_page.dart`) no mesmo ponto.
import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/chapter_text.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/overlay.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_book/text_look.dart' show isWritingStyle;

import '../../l10n/gen/app_localizations.dart';
import '../fonts.dart';
import '../library.dart';
import '../theme.dart';
import '../typeset.dart';
import 'block_view.dart';
import 'doc_state.dart';
import 'plan_sheet.dart';
import 'writer_page.dart';

/// O que se lê: o id e o arquivo (relativo à pasta do livro), e a ficha do
/// capítulo, se é um.
class ReadingDoc {
  ReadingDoc.chapter(BookNode this.node)
    : id = node.id,
      note = null,
      _title = null,
      inManuscript = true;
  ReadingDoc.loose(BookNode this.node)
    : id = node.id,
      note = null,
      _title = null,
      inManuscript = false;
  ReadingDoc.note(BookNote this.note)
    : id = note.id,
      node = null,
      _title = null,
      inManuscript = false;

  /// Um rascunho nascido aqui, que a cópia do livro ainda não tem.
  ReadingDoc.fresh(this.id, String title)
    : node = null,
      note = null,
      _title = title,
      inManuscript = false;

  final String id;
  final bool inManuscript;
  final BookNode? node;
  final BookNote? note;

  final String? _title;

  String get title => node?.title ?? note?.name ?? _title!;
  String? get file => node != null ? node!.file : note?.file;
}

class ReaderPage extends StatefulWidget {
  const ReaderPage({
    super.key,
    required this.library,
    required this.book,
    required this.dir,
    required this.doc,
    this.write = false,
  });
  final Library library;
  final Book book;
  final String dir;
  final ReadingDoc doc;

  /// Já abre a escrita por cima (um rascunho novo).
  final bool write;

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  /// O espaço antes do primeiro parágrafo.
  static const _headSpace = 16.0;

  final _center = GlobalKey();
  final _scroll = ScrollController();

  /// Os parágrafos montados agora, pelo índice.
  final _built = <int, BuildContext>{};

  /// Quanto do texto já passou, de 0 a 1.
  final _progress = ValueNotifier<double>(0);

  ChapterText? _text;
  _Read? _read;
  bool _failed = false;

  /// Os caracteres até o fim de cada bloco (para o progresso).
  List<int> _ends = const [];
  int _start = 0;

  /// Cada texto tem as suas listas: uma lista reaproveitada guardaria o lugar
  /// dos parágrafos de antes, e a tela andaria.
  int _lists = 0;
  int? _firstShown;

  @override
  void initState() {
    super.initState();
    // Já: `late` com valor só o leria no primeiro aviso, tarde demais.
    _version = _currentVersion;
    widget.library.readerOpened();
    widget.library.addListener(_onLibrary);
    widget.library.fonts.addListener(_onFonts);
    unawaited(_load().then((_) => widget.write && mounted ? _write() : null));
  }

  @override
  void dispose() {
    widget.library.removeListener(_onLibrary);
    widget.library.fonts.removeListener(_onFonts);
    widget.library.readerClosed();
    _scroll.dispose();
    _progress.dispose();
    super.dispose();
  }

  String get _folder => nameOf(widget.dir);

  /// Qual cópia do livro se leu: o acerto no fundo pode trocá-la com a leitura
  /// esquecida aberta.
  late int _version;
  int get _currentVersion => widget.library.versions[_folder] ?? 0;
  late String? _file = widget.doc.file;

  void _onLibrary() {
    if (_version == _currentVersion) return;
    _version = _currentVersion;
    // O computador pode ter mudado o nome do arquivo, e o rascunho nascido
    // aqui agora tem um.
    final book = widget.library.open(widget.dir), id = widget.doc.id;
    _file =
        book?.findAny(id)?.file ??
        book?.notes.where((n) => n.id == id).firstOrNull?.file ??
        _file;
    unawaited(_load(keep: true));
  }

  /// As fontes do livro chegaram com ele aberto.
  Future<void> _onFonts() async {
    final text = _text;
    if (text == null) return;
    await widget.library.fonts.prepare(_folder, text.fonts);
    if (mounted) setState(() {});
  }

  /// O primeiro parágrafo da tela, e quanto dele já passou do alto.
  (int, double)? _top() {
    final at = _firstShown, box = _built[at]?.findRenderObject();
    if (at == null || box is! RenderBox || !box.attached) return null;
    final port = RenderAbstractViewport.maybeOf(box);
    return port is! RenderBox
        ? null
        : (at, box.localToGlobal(Offset.zero, ancestor: port as RenderBox).dy);
  }

  /// O parágrafo de [now] que está no lugar do [at] de [old].
  static int _sameSpot(ChapterText old, ChapterText now, int at) {
    if (at >= old.blocks.length) return 0;
    // O mais perto com o mesmo texto; sem ele, o que vem depois.
    for (var i = at; i < old.blocks.length && i < at + 20; i++) {
      final want = old.blocks[i].text;
      for (var far = 0; far < now.blocks.length; far++) {
        for (final k in {i - far, i + far}) {
          if (k >= 0 && k < now.blocks.length && now.blocks[k].text == want) {
            return k;
          }
        }
      }
    }
    return at.clamp(0, max(0, now.blocks.length - 1));
  }

  static bool _same(ChapterText a, ChapterText b) {
    if (a.blocks.length != b.blocks.length) return false;
    for (var i = 0; i < a.blocks.length; i++) {
      if (!a.blocks[i].sameAs(b.blocks[i])) return false;
    }
    return true;
  }

  /// Lê o arquivo e põe por cima o que se escreveu aqui. [at]: o parágrafo em
  /// que se fica; null é onde a leitura parou. [keep]: a cópia mudou debaixo
  /// de quem lê (D-137), e a tela não sai do lugar.
  Future<void> _load({int? at, bool keep = false}) async {
    final file = _file;
    // O caminho vem do `livro.json`: não sai da pasta do livro.
    final safe = file != null && !file.startsWith('/') && !file.contains('..');
    final path = '${widget.dir}/$file';
    final edit = widget.library.pending.textOf(_folder, widget.doc.id);
    final here = safe && File(path).existsSync();
    final read = here || edit != null
        ? await _parse(here ? path : null, edit?.paras, _firstChapter)
        : null;
    if (!mounted) return;
    final text = read?.text, old = _text;
    if (text != null) {
      await widget.library.fonts.prepare(_folder, text.fonts);
      if (!mounted) return;
    }
    if (keep && text != null && old != null && _same(old, text)) {
      _read = read;
      return;
    }
    final top = keep && old != null && text != null ? _top() : null;
    if (top != null) at = _sameSpot(old!, text!, top.$1);
    setState(() {
      _read = read;
      _text = text;
      _failed = text == null;
      if (text == null) return;
      var sum = 0;
      _ends = [for (final b in text.blocks) sum += b.text.length + 1];
      final point = at ?? widget.library.pointOf(widget.dir, widget.doc.id);
      _start = point < text.blocks.length ? point : 0;
      _lists++;
      // O parágrafo do começo é o zero da rolagem.
      // Sem `jumpTo`: ele se acertaria pelos limites da lista de antes.
      if (_scroll.hasClients) {
        final space = _start == 0 ? _headSpace : 0;
        // Para uma rolagem no embalo, que seguiria do lugar velho.
        _scroll.jumpTo(_scroll.position.pixels);
        _scroll.position.correctPixels(top == null ? 0 : space - top.$2);
      }
    });
    if (text != null) {
      _settleAfterFrame();
    }
  }

  /// Estático, para o isolate não levar o State junto.
  static Future<_Read?> _parse(String? path, List<Para>? now, String? first) =>
      Isolate.run(() {
        if (path == null) {
          // Um rascunho nascido aqui: a cara do primeiro capítulo, e só os
          // estilos que todo documento tem.
          final like = first == null ? null : readChapterText(first);
          final empty = ChapterText(
            const [],
            const [],
            styles: like?.styles ?? const [],
          );
          return _Read(
            overlayText(empty, const [], now!),
            const ParaDoc([], [], tracked: false),
            frames: framesOf(empty, const [], now),
            offered: const [],
            bodySize: like?.bodySize,
          );
        }
        final text = readChapterText(path), doc = readParagraphs(path);
        if (text == null || doc == null) return null;
        return _Read(
          now == null ? text : overlayText(text, doc.paras, now),
          // As assinaturas são da conferência, no computador.
          ParaDoc(doc.paras, const [], tracked: doc.tracked),
          frames: framesOf(text, doc.paras, now ?? doc.paras),
          offered: [
            for (final s in text.styles)
              if (isWritingStyle(s.name)) s.name,
          ],
        );
      });

  /// O arquivo do primeiro capítulo: um rascunho novo se parece com ele.
  String? get _firstChapter {
    for (final c in widget.book.chapters) {
      final f = c.file;
      if (f == null || f.startsWith('/') || f.contains('..')) continue;
      return '${widget.dir}/$f';
    }
    return null;
  }

  /// Escrever aqui: num livro do computador, fora de um capítulo com
  /// alterações por aceitar na Revisão.
  bool get _canWrite => widget.library.isLinked(_folder) && _read != null;

  Future<void> _write() async {
    final read = _read;
    if (read == null) return;
    final l10n = AppLocalizations.of(context);
    if (read.doc.tracked) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.writeTracked)));
      return;
    }
    final paras = read.doc.paras;
    final edit =
        widget.library.pending.textOf(_folder, widget.doc.id) ??
        TextEdit(paras, [
          for (final (i, p) in paras.indexed) (origin: i, para: p),
        ]);
    // O parágrafo do alto da tela: o que tem o mesmo texto, contando os
    // vazios que a leitura não mostra.
    final top = _firstShown ?? _start;
    var start = 0, shown = -1;
    for (final (i, p) in edit.paras.indexed) {
      if (p.text.trim().isEmpty) continue;
      if (++shown > top) break;
      start = i;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WriterPage(
          library: widget.library,
          dir: widget.dir,
          id: widget.doc.id,
          title: widget.doc.title,
          edit: edit,
          start: start,
          frames: read.frames,
          styles: {for (final s in read.text.styles) s.name: s.look},
          offered: read.offered,
          bodySize: read.bodySize ?? read.text.bodySize,
        ),
      ),
    );
    if (mounted) await _load(at: top);
  }

  Future<void> _discard() async {
    final l10n = AppLocalizations.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.writeDiscardTitle),
        content: Text(l10n.writeDiscardBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.writeDiscard),
          ),
        ],
      ),
    );
    if (!(sure ?? false) || !mounted) return;
    widget.library.pending.discard(_folder, widget.doc.id);
    // Um rascunho que nunca foi deixa de existir.
    if (_file == null &&
        widget.library.pending.textOf(_folder, widget.doc.id) == null) {
      return Navigator.pop(context);
    }
    await _load();
  }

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
    _firstShown = first;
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
                typeset: _typeset(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  TextStyle _style(BuildContext context) =>
      readingStyle(Theme.of(context).colorScheme, widget.library.textStep);

  Typeset? _typeset(BuildContext context) {
    final read = _read;
    if (!widget.library.bookLook || read == null) return null;
    return Typeset(
      Theme.of(context).colorScheme,
      fontSize: readingSizes[widget.library.textStep],
      bodyPt: read.bodySize ?? read.text.bodySize,
      fontOf: (f) => widget.library.fonts.nameFor(_folder, f),
    );
  }

  void _showSize() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => _SizeSheet(
      library: widget.library,
      folder: _folder,
      fonts: _text?.fonts ?? const {},
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final node = widget.doc.node;
    return Scaffold(
      appBar: AppBar(
        title: DocTitle(
          widget.doc.title,
          library: widget.library,
          folder: _folder,
          id: widget.doc.id,
        ),
        actions: [
          if (node != null)
            IconButton(
              tooltip: l10n.plan,
              onPressed: () => showPlanSheet(
                context,
                library: widget.library,
                dir: widget.dir,
                node: node,
              ),
              icon: const Icon(Icons.checklist),
            ),
          if (widget.library.pending.canDiscard(_folder, widget.doc.id))
            PopupMenuButton<void>(
              tooltip: l10n.moreOptions,
              itemBuilder: (_) => [
                PopupMenuItem(onTap: _showSize, child: Text(l10n.textSize)),
                PopupMenuItem(
                  onTap: () => unawaited(_discard()),
                  child: Text(l10n.writeDiscard),
                ),
              ],
            )
          else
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
      floatingActionButton: _canWrite
          ? FloatingActionButton(
              tooltip: l10n.write,
              onPressed: () => unawaited(_write()),
              child: const Icon(Icons.edit_outlined),
            )
          : null,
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
        final style = _style(context), typeset = _typeset(context);
        Widget item(int i) => _Tracked(
          index: i,
          built: _built,
          child: BlockView(
            block: text.blocks[i],
            style: style,
            typeset: typeset,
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
                  padding: const EdgeInsets.fromLTRB(24, _headSpace, 24, 0),
                  sliver: SliverList.builder(
                    key: ValueKey(_lists),
                    itemCount: _start,
                    itemBuilder: (_, i) => item(_start - 1 - i),
                  ),
                ),
                SliverPadding(
                  key: _center,
                  padding: EdgeInsets.fromLTRB(
                    24,
                    _start == 0 ? _headSpace : 0,
                    24,
                    0,
                  ),
                  sliver: SliverList.builder(
                    key: ValueKey(_lists),
                    itemCount: text.blocks.length - _start,
                    itemBuilder: (_, i) => item(_start + i),
                  ),
                ),
                if (widget.doc.inManuscript)
                  SliverToBoxAdapter(child: _neighbors(l10n)),
                const SliverSafeArea(
                  top: false,
                  sliver: SliverToBoxAdapter(child: SizedBox(height: 88)),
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

/// O que se leu do arquivo, já com o que se escreveu aqui.
class _Read {
  const _Read(
    this.text,
    this.doc, {
    required this.frames,
    required this.offered,
    this.bodySize,
  });
  final ChapterText text;
  final ParaDoc doc;

  /// A cara de cada parágrafo que vale agora, para a escrita.
  final List<TextBlock> frames;

  /// Os estilos do documento que se oferecem a quem escreve.
  final List<String> offered;

  /// O corpo do livro, quando o texto não o diz.
  final double? bodySize;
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
  const _SizeSheet({
    required this.library,
    required this.folder,
    required this.fonts,
  });
  final Library library;
  final String folder;

  /// As fontes do texto aberto.
  final Set<String> fonts;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: ListenableBuilder(
          listenable: library,
          builder: (context, _) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _size(l10n),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(value: true, label: Text(l10n.lookBook)),
                    ButtonSegment(value: false, label: Text(l10n.lookReading)),
                  ],
                  selected: {library.bookLook},
                  onSelectionChanged: (v) => library.setBookLook(v.first),
                ),
                if (library.bookLook)
                  for (final MapEntry(key: name, value: gap)
                      in library.fonts.missing(folder, fonts).entries)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
                      child: Text(switch (gap) {
                        FontGap.absent => l10n.fontAbsent(name),
                        FontGap.forbidden => l10n.fontForbidden(name),
                        null => l10n.fontNotYet(name),
                      }),
                    ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  title: Text(l10n.smartMarks),
                  subtitle: Text(l10n.smartMarksNote),
                  value: library.smartMarks,
                  onChanged: library.setSmartMarks,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _size(AppLocalizations l10n) => Row(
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
  );
}
