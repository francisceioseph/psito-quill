// Um capítulo, uma nota ou um texto fora do manuscrito: ler e escrever são a
// mesma página (D-139), com um cursor e uma seleção só (D-150): começar a
// escrever não muda o desenho de nada.
//
// A lista é montada aos poucos (só os parágrafos da tela), e abre no ponto em
// que a leitura parou sem medir o que vem antes: o parágrafo guardado é o
// `center` do CustomScrollView, os de antes crescem para cima.
//
// Só se escreve num livro do computador pareado. O que se muda mora no
// `page_editor.dart`, e os dedos são da `page_touch.dart`.
import 'dart:async';
import 'dart:io';
import 'dart:math' show max, min;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/chapter_text.dart';
import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/overlay.dart' show headingLevel;
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_book/review.dart' show ReviewKind;

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';
import '../pending.dart' show wordsIn;
import '../sync.dart';
import '../theme.dart';
import '../typeset.dart';
import 'block_view.dart';
import 'page_bars.dart';
import 'format_panel.dart';
import 'page_editor.dart';
import 'page_item.dart';
import 'page_marks.dart';
import 'page_text.dart';
import 'page_touch.dart';
import 'plan_sheet.dart';
import 'review_card.dart';
import 'review_list.dart';
import 'review_session.dart';
import 'search_view.dart';
import 'size_sheet.dart';
import 'sync_mark.dart';
import 'title_dialog.dart';
import 'typing.dart';
import 'versions_page.dart';
import 'write_tools.dart';

class ReaderPage extends StatefulWidget {
  const ReaderPage({
    super.key,
    required this.library,
    required this.book,
    required this.dir,
    required this.doc,
    this.write = false,
    this.review = false,
    this.at,
  });
  final Library library;
  final Book book;
  final String dir;
  final ReadingDoc doc;

  /// Já abre escrevendo (um rascunho novo).
  final bool write;

  /// Já abre na primeira coisa por rever.
  final bool review;

  /// Abre neste parágrafo, com um realce que some (um achado da busca).
  final int? at;

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> with WidgetsBindingObserver {
  /// O espaço antes do primeiro parágrafo, fora a barra, e o dos lados.
  static const _headSpace = 16.0, _side = 28.0;

  final _center = GlobalKey();
  ScrollController? _scroll;
  late final PageEditor _editor;
  final _touch = GlobalKey<PageTouchState>();
  late final AppLifecycleListener _life;

  /// As barras à vista.
  final _bars = ValueNotifier(true);

  PageText? _read;

  /// O que o computador conta neste texto fora dos parágrafos.
  int _uncounted = 0;
  bool _failed = false;

  /// Cada texto tem as suas listas: uma lista reaproveitada guardaria o lugar
  /// dos parágrafos de antes, e a tela andaria.
  int _lists = 0;
  int? _firstShown;

  @override
  void initState() {
    super.initState();
    // Já: `late` com valor só o leria no primeiro aviso, tarde demais.
    _version = _currentVersion;
    _editor = PageEditor(widget.library, _folder, widget.doc.id)
      ..onFar = _restartLower
      ..onRefused = _refused
      ..addListener(_onEditor);
    _life = AppLifecycleListener(onHide: _editor.flush);
    WidgetsBinding.instance.addObserver(this);
    _review.addListener(_onReview);
    widget.library.pending.addListener(_onPending);
    widget.library.readerOpened();
    widget.library.addListener(_onLibrary);
    widget.library.fonts.addListener(_onFonts);
    unawaited(
      _load().then((_) {
        if (widget.write && mounted && _canWrite) _editor.openEmpty();
        if (widget.review && mounted) _openReview();
      }),
    );
  }

  @override
  void dispose() {
    _keyboardGone?.cancel();
    _editor
      ..removeListener(_onEditor)
      ..dispose();
    _life.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _review
      ..removeListener(_onReview)
      ..dispose();
    widget.library.pending.removeListener(_onPending);
    widget.library.removeListener(_onLibrary);
    widget.library.fonts.removeListener(_onFonts);
    widget.library.readerClosed();
    _scroll?.dispose();
    _bars.dispose();
    super.dispose();
  }

  String get _folder => nameOf(widget.dir);

  // ---------------------------------------------------- a Revisão (D-161) --

  late final ReviewSession _review = ReviewSession(
    widget.library.pending,
    _folder,
    widget.doc.id,
  );

  bool _can(String what) =>
      widget.library.isLinked(_folder) &&
      (widget.library.desk?.can(what) ?? false);

  /// O texto como as decisões o deixaram.
  void _onReview() {
    for (final x in _editor.items) {
      final now = _review.blocksOf(x);
      if (identical(now, x.blocks)) continue;
      x.blocks = now;
    }
    if (_review.current case final e?) {
      _show(e);
    } else if (_review.finished) {
      _bars.value = true;
      unawaited(_findNext());
    }
    setState(() {});
  }

  void _openReview() {
    _bars.value = true;
    if (_review.left.firstOrNull case final e?) return _review.open(e);
    final n = _review.sum;
    if (n.yes + n.no + n.resolved + n.removed > 0) return _review.finish();
    if (_review.resolved.isNotEmpty) return _showList();
    _say(AppLocalizations.of(context).reviewNone);
  }

  void _showList() => unawaited(
    showReviewList(
      context,
      session: _review,
      canDecide: _can('revisao'),
      onPick: _review.open,
    ),
  );

  /// Deixa o trecho de [e] entre o aviso do alto e o cartão.
  void _show(ReviewEntry e, {bool again = false}) {
    final item = e.item;
    final at = item == null ? -1 : _editor.items.indexOf(item);
    _bars.value = true;
    if (at < 0) return;
    const room = 96.0;
    var down = 0.0;
    if (_boxOf(at) case (final RenderBox box, final RenderBox port)) {
      final top = box.localToGlobal(Offset.zero, ancestor: port).dy;
      // Num parágrafo comprido, mais ou menos a linha dele.
      final part = e.offset / max(1, item!.plain.length);
      down = box.size.height * part.clamp(0.0, 1.0);
      final y = top + down;
      if (y >= topBarHeight + (_review.undo == null ? 0 : room) &&
          y <= port.size.height * 0.45) {
        return;
      }
    } else if (!again) {
      // Longe, ainda não tem altura: vai até ele, e aí se acerta.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _review.current?.id == e.id) {
          setState(() => _show(e, again: true));
        }
      });
    }
    _editor.start = at;
    _restart(at == 0 && down < room ? null : down - topBarHeight - room);
    _settleAfterFrame();
  }

  void _undoReview() {
    if (!_review.undoLast()) {
      _say(AppLocalizations.of(context).reviewUndoLate);
    }
  }

  /// O próximo capítulo com algo por rever, e quanto; se não há depois deste,
  /// desde o começo.
  (BookNode, int)? _next;
  Future<void> _findNext() async {
    _next = null;
    if (!widget.doc.inManuscript) return;
    final all = _copy.chapters.toList();
    final here = all.indexWhere((c) => c.id == widget.doc.id);
    final rest = [
      for (final c in [...all.skip(here + 1), ...all.take(max(0, here))])
        if (c.file case final f? when !f.startsWith('/') && !f.contains('..'))
          c,
    ];
    final pending = widget.library.pending;
    final found = await nextToReview(
      [for (final c in rest) '${widget.dir}/${c.file}'],
      [for (final c in rest) pending.verdictsOf(_folder, c.id).keys.toSet()],
      [
        for (final c in rest)
          {
            for (final x in pending.commentsIn(_folder, c.id))
              if (x.action == CommentAction.resolve ||
                  x.action == CommentAction.remove)
                x.at,
          },
      ],
    );
    if (!mounted || found == null) return;
    setState(() => _next = (rest[found.$1], found.$2));
  }

  /// O comentário que se escreve agora.
  CommentAnchor? _commenting;

  /// Comentar o trecho selecionado: o do primeiro parágrafo dele.
  void _comment() {
    final a = _editor.from, b = _editor.to;
    final x = _editor.items[a.para];
    final end = b.para == a.para ? b.offset : x.plain.length;
    final raw = x.keptIn(a.offset, end), quote = raw.trim();
    if (quote.isEmpty) return;
    final anchor = (
      para: a.para,
      text: x.para.text,
      quote: quote,
      offset: x.keptIn(0, a.offset).length + raw.length - raw.trimLeft().length,
    );
    _touch.currentState?.clear();
    _review.close();
    setState(() {
      _commenting = anchor;
      _bars.value = true;
    });
    _show(TalkEntry(x, 0, _asThread(anchor)));
  }

  static BookThread _asThread(CommentAnchor a) => BookThread(
    BookComment(const (author: '', date: '', text: ''), quote: a.quote),
    const [],
    resolved: false,
    para: a.para,
    offset: a.offset,
  );

  void _saveComment(String text) {
    widget.library.pending.addComment(
      _folder,
      widget.doc.id,
      _commenting!,
      text,
    );
    _review.refresh();
    setState(() => _commenting = null);
  }

  /// A cor de um trecho que a Revisão marca; o da sugestão aberta tem fundo.
  TextStyle? _tint(TextRun r) {
    final c = ReviewColors.of(Theme.of(context).colorScheme);
    final kind = r.changes.map(_review.kindOf).nonNulls.firstOrNull;
    if (kind == null) return null;
    final open = _review.isCurrent(r);
    if (r.gone) {
      return TextStyle(
        color: c.delete,
        backgroundColor: open ? c.deleteWash : null,
        decoration: TextDecoration.lineThrough,
      );
    }
    final (color, style) = switch (kind) {
      ReviewKind.move || ReviewKind.other => (c.format, null),
      ReviewKind.format => (null, TextDecorationStyle.dotted),
      _ => (c.insert, null),
    };
    return TextStyle(
      color: color,
      backgroundColor: open ? c.insertWash : null,
      decoration: TextDecoration.underline,
      decorationStyle: style,
    );
  }

  /// O que está marcado debaixo do dedo.
  ReviewEntry? _markAt(Pos p) {
    if (_editor.writing || p.para >= _editor.items.length) return null;
    final x = _editor.items[p.para];
    var at = 0;
    for (final b in x.shown(_read!.styles)) {
      final length = b.runs.fold(0, (n, r) => n + r.text.length);
      if (p.offset > at + length) {
        at += length;
        continue;
      }
      var run = at;
      for (final r in b.runs) {
        final end = run + r.text.length;
        if (p.offset >= run && p.offset < end) {
          if (_review.entryOf(r) case final e?) return e;
        }
        run = end;
      }
      for (final e in _review.talks) {
        if (!identical(e.item, x)) continue;
        for (final (from, to) in _marksIn(b, [e.thread])) {
          if (p.offset - at >= from && p.offset - at < to) return e;
        }
      }
      return null;
    }
    return null;
  }

  /// Onde o trecho de cada conversa está no bloco [b]: a vez dele mais perto
  /// de onde o comentário está.
  static List<(int, int)> _marksIn(TextBlock b, List<BookThread> threads) {
    // O trecho não conta o que a Revisão quer tirar do meio dele.
    final text = StringBuffer(), where = <int>[];
    var at = 0;
    for (final r in b.runs) {
      if (!r.gone) {
        text.write(r.text);
        where.addAll([for (var i = 0; i < r.text.length; i++) at + i]);
      }
      at += r.text.length;
    }
    final said = text.toString();
    return [
      for (final t in threads)
        if (t.root.quote.isNotEmpty)
          if (_nearest(said, t.root.quote, t.offset) case final at?)
            (where[at], where[at + t.root.quote.length - 1] + 1),
    ];
  }

  static int? _nearest(String text, String part, int want) {
    int? best;
    for (var i = text.indexOf(part); i >= 0; i = text.indexOf(part, i + 1)) {
      if (best == null || (i - want).abs() < (best - want).abs()) best = i;
    }
    return best;
  }

  Future<void> _showVersions() async {
    _editor.close();
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => VersionsPage(
          library: widget.library,
          folder: _folder,
          doc: widget.doc.id,
          title: _title,
          now: [for (final x in _editor.items) x.para],
        ),
      ),
    );
  }

  // -------------------------------------------------- os capítulos (D-147) --

  /// A cópia do livro, e ela com os capítulos e os títulos daqui.
  late Book _copy = widget.book;
  Book get _book => widget.library.pending.over(_folder, _copy);

  String get _title => _book.findAny(widget.doc.id)?.title ?? widget.doc.title;

  Future<void> _rename() async {
    final l10n = AppLocalizations.of(context), was = _title;
    _editor.close();
    final title = await askTitle(
      context,
      heading: l10n.chapterRename,
      action: l10n.chapterRenameDo,
      title: was,
    );
    if (title == null || title == was || !mounted) return;
    widget.library.pending.putTitle(_folder, widget.doc.id, was, title);
  }

  Future<void> _newChapter() async {
    final l10n = AppLocalizations.of(context);
    _editor.close();
    final title = await askTitle(
      context,
      heading: l10n.chapterNew,
      action: l10n.draftCreate,
    );
    if (title == null || !mounted) return;
    final id = widget.library.pending.addChapter(
      _folder,
      title,
      after: widget.doc.id,
      paras: [Para(_editor.body, const [], align: ParaAlign.style)],
    );
    widget.library.startsAt(_folder, id, 0);
    _go(ReadingDoc.chapter(_book.find(id)!.$1), replace: true, write: true);
  }

  /// Do cursor em diante, vira o capítulo seguinte.
  Future<void> _split() async {
    final l10n = AppLocalizations.of(context);
    final x = _editor.items[_editor.active!], offset = _editor.offset;
    _editor.close();
    final tail = _editor.tailFrom(x, offset);
    if (tail == null) return _say(l10n.chapterSplitNothing);
    final first = tail.first;
    final title = await askTitle(
      context,
      heading: l10n.chapterSplit,
      action: l10n.chapterSplitDo,
      title: headingLevel(first.style) == null ? '' : first.text.trim(),
    );
    if (title == null || !mounted) return;
    // A sincronização pode ter trocado o texto com a pergunta aberta.
    final rest = _editor.tailFrom(x, offset);
    if (rest == null || _editor.writing) return;
    final id = widget.library.pending.addChapter(
      _folder,
      title,
      after: widget.doc.id,
      source: widget.doc.id,
      paras: rest,
    );
    widget.library.startsAt(_folder, id, wordsIn(rest));
    _editor.cutFrom(x, offset);
    _settleAfterFrame();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.chapterSplitDone(title)),
          persist: false,
          action: SnackBarAction(
            label: l10n.open,
            onPressed: () {
              final node = mounted ? _book.find(id)?.$1 : null;
              if (node != null) _go(ReadingDoc.chapter(node), replace: true);
            },
          ),
        ),
      );
  }

  /// O menu do canto; null se não há nada para ele.
  Widget? _menu(AppLocalizations l10n) {
    final library = widget.library;
    final linked = library.isLinked(_folder);
    final items = <PopupMenuEntry<void>>[
      if (linked && widget.doc.node != null)
        PopupMenuItem(
          onTap: () => unawaited(_rename()),
          child: Text(l10n.chapterRename),
        ),
      if (linked && widget.doc.inManuscript)
        PopupMenuItem(
          onTap: () => unawaited(_newChapter()),
          child: Text(l10n.chapterNewAfter),
        ),
      if (_file != null &&
          _read != null &&
          library.isLinked(_folder) &&
          (library.desk?.can('versoes') ?? false))
        PopupMenuItem(
          onTap: () => unawaited(_showVersions()),
          child: Text(l10n.versions),
        ),
      if (library.pending.canDiscard(_folder, widget.doc.id))
        PopupMenuItem(
          onTap: () => unawaited(_discard()),
          child: Text(l10n.writeDiscard),
        ),
    ];
    return items.isEmpty
        ? null
        : PopupMenuButton<void>(
            tooltip: l10n.moreOptions,
            itemBuilder: (_) => items,
          );
  }

  // --------------------------------------------------------------- o texto --

  /// Qual cópia do livro se leu: a sincronização pode trocá-la com a página
  /// aberta.
  late int _version;
  int get _currentVersion => widget.library.versions[_folder] ?? 0;
  late String? _file = widget.doc.file ?? _fileIn(widget.book);

  /// O arquivo do documento em [book]: o que nasceu aqui ganha um depois.
  String? _fileIn(Book? book) {
    final id = widget.doc.id;
    return book?.findAny(id)?.file ??
        book?.notes.where((n) => n.id == id).firstOrNull?.file;
  }

  String? _fileIdOf(String id) => _copy.findAny(id)?.file;

  /// O parágrafo com o realce.
  late int? _lit = widget.at;

  /// A cópia mudou enquanto se escrevia: lê-se de novo ao parar.
  bool _stale = false;

  void _onLibrary() {
    if (_version == _currentVersion) return;
    _version = _currentVersion;
    // O computador pode ter mudado o nome do arquivo, e o rascunho nascido
    // aqui agora tem um.
    _copy = widget.library.open(widget.dir) ?? _copy;
    _file = _fileIn(_copy) ?? _file;
    unawaited(_load(keep: true));
  }

  /// O que se escreve num parágrafo muda o lugar dos comentários daqui.
  void _onPending() => _review.refresh();

  void _onEditor() {
    if (_editor.writing) {
      _bars.value = true;
    } else if (_stale) {
      unawaited(_load(keep: true));
    }
    setState(() {});
  }

  /// As fontes do livro chegaram com ele aberto.
  Future<void> _onFonts() async {
    final read = _read;
    if (read == null) return;
    await widget.library.fonts.prepare(_folder, read.fonts);
    if (mounted) setState(() {});
  }

  /// O primeiro parágrafo da tela, e onde o alto dele está.
  (int, double)? _top() {
    final at = _firstShown;
    return at == null || at >= _editor.items.length
        ? null
        : switch (_boxOf(at)) {
            (final RenderBox box, final RenderBox port) => (
              at,
              box.localToGlobal(Offset.zero, ancestor: port).dy,
            ),
            _ => null,
          };
  }

  /// O lugar montado do parágrafo [i], e a janela da lista.
  (RenderBox, RenderBox)? _boxOf(int i) {
    final box = _editor.items[i].box;
    if (box == null || !box.hasSize) return null;
    final port = RenderAbstractViewport.maybeOf(box);
    return port is RenderBox ? (box, port! as RenderBox) : null;
  }

  /// O parágrafo de [now] que está no lugar do [at] de [old].
  static int _sameSpot(List<PageItem> old, List<PageItem> now, int at) {
    // O mais perto com o mesmo texto; sem ele, o que vem depois.
    for (var i = at; i < old.length && i < at + 20; i++) {
      final want = old[i].para.text;
      if (want.trim().isEmpty) continue;
      for (var far = 0; far < now.length; far++) {
        for (final k in {i - far, i + far}) {
          if (k < 0 || k >= now.length || now[k].para.text != want) continue;
          // O próprio mudou: é o que está o mesmo tanto antes do achado.
          return (k - (i - at)).clamp(0, now.length - 1);
        }
      }
    }
    return now.isEmpty ? 0 : at.clamp(0, now.length - 1);
  }

  /// Lê o arquivo e põe por cima o que se escreveu aqui. [keep]: a cópia mudou
  /// debaixo de quem lê (D-137), e a tela não sai do lugar.
  Future<void> _load({bool keep = false}) async {
    if (_editor.writing) {
      _stale = true;
      return;
    }
    _stale = false;
    // O resto de um dividido se lê por cima do capítulo de onde saiu.
    final source = _file == null
        ? widget.library.pending.sourceOf(_folder, widget.doc.id)
        : null;
    final file = _file ?? (source == null ? null : _fileIdOf(source));
    // O caminho vem do `livro.json`: não sai da pasta do livro.
    final safe = file != null && !file.startsWith('/') && !file.contains('..');
    final path = '${widget.dir}/$file';
    final edit = widget.library.pending.textOf(_folder, widget.doc.id);
    final here = safe && File(path).existsSync();
    final read = here || edit != null
        ? await PageText.read(here ? path : null, edit?.paras, _firstChapter)
        : null;
    if (!mounted) return;
    if (read != null) {
      await widget.library.fonts.prepare(_folder, read.fonts);
      if (!mounted) return;
    }
    // Começou a escrever enquanto se lia: fica o que está na tela.
    if (_editor.writing) {
      _stale = true;
      return;
    }
    if (read == null) {
      setState(() {
        _read = null;
        _failed = true;
      });
      return;
    }
    // As notas de rodapé e as caixas o computador conta, e os parágrafos não.
    final node = widget.library.open(widget.dir)?.findAny(widget.doc.id);
    _uncounted = node == null || node.words == 0
        ? 0
        : node.words - wordsIn(read.doc.paras);
    final base = edit?.base ?? read.doc.paras;
    final items = [
      for (final (i, p) in (edit?.paras ?? read.doc.paras).indexed)
        PageItem(
          edit == null ? i : edit.now[i].origin,
          p,
          frame: read.frames[i],
          blocks: read.blocks[i],
        ),
    ];
    final old = _editor.items, top = keep ? _top() : null;
    final at = top != null
        ? _sameSpot(old, items, top.$1)
        : widget.at != null && _read == null
        ? widget.at!.clamp(0, items.isEmpty ? 0 : items.length - 1)
        : _itemOf(
            read.blocks,
            widget.library.pointOf(widget.dir, widget.doc.id),
          );
    _read = read;
    _failed = false;
    _editor.put(items, base, at: at);
    _review.put(read, _editor.items);
    for (final x in _editor.items) {
      x.blocks = _review.blocksOf(x);
    }
    // O mesmo texto, com outra cara ou nem isso: a lista continua.
    if (!identical(_editor.items, items)) {
      _settleAfterFrame();
      return;
    }
    setState(() => _restart(top == null ? null : -top.$2));
    _settleAfterFrame();
  }

  /// A lista recomeça no parágrafo do começo, que é o zero da rolagem: ele fica
  /// logo abaixo da barra ou, com [pixels], onde estava.
  void _restart([double? pixels]) {
    _lists++;
    final to = pixels ?? -topBarHeight - (_editor.start == 0 ? _headSpace : 0);
    final scroll = _scroll;
    if (scroll == null || !scroll.hasClients) {
      scroll?.dispose();
      _scroll = ScrollController(initialScrollOffset: to);
      return;
    }
    // Para uma rolagem no embalo, que seguiria do lugar velho. Sem `jumpTo` no
    // fim: ele se acertaria pelos limites da lista de antes.
    scroll
      ..jumpTo(scroll.position.pixels)
      ..position.correctPixels(to);
  }

  /// Um campo que estava longe: fica no meio da tela, com o de antes à vista.
  void _restartLower() {
    final scroll = _scroll;
    final room = scroll != null && scroll.hasClients
        ? scroll.position.viewportDimension * 0.3
        : 0.0;
    // Perto do começo do texto não há tanto acima.
    _editor.start < 20 ? _restart() : _restart(-topBarHeight - room);
  }

  /// O ponto guardado conta os blocos que se veem: o parágrafo do bloco
  /// [point].
  static int _itemOf(List<List<TextBlock>> blocks, int point) {
    var n = 0;
    for (final (i, b) in blocks.indexed) {
      n += b.length;
      if (n > point) return i;
    }
    return 0;
  }

  /// O arquivo do primeiro capítulo: um rascunho novo se parece com ele.
  String? get _firstChapter {
    for (final c in _book.chapters) {
      final f = c.file;
      if (f == null || f.startsWith('/') || f.contains('..')) continue;
      return '${widget.dir}/$f';
    }
    return null;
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
    _editor.close();
    widget.library.pending.discard(_folder, widget.doc.id);
    // Um rascunho que nunca foi deixa de existir.
    if (_file == null &&
        widget.library.pending.textOf(_folder, widget.doc.id) == null) {
      return Navigator.pop(context);
    }
    await _load(keep: true);
  }

  // -------------------------------------------------------------- a rolagem --

  /// O fim da rolagem chega antes do quadro que põe os parágrafos no lugar.
  void _settleAfterFrame() => WidgetsBinding.instance
    ..addPostFrameCallback((_) => _settle())
    ..ensureVisualUpdate();

  /// Depois de rolar: guarda o primeiro parágrafo da tela.
  void _settle() {
    final read = _read;
    if (!mounted || read == null) return;
    int? first;
    for (var i = 0; i < _editor.items.length; i++) {
      final boxes = _boxOf(i);
      if (boxes == null) continue;
      final (box, port) = boxes;
      if (box.size.height == 0) continue;
      final top = box.localToGlobal(Offset.zero, ancestor: port).dy;
      // O alto da janela fica debaixo da barra.
      if (top + box.size.height <= topBarHeight + 1) continue;
      if (top >= port.size.height) continue;
      first = i;
      break;
    }
    if (first == null) return;
    _firstShown = first;
    var point = 0;
    for (final x in _editor.items.take(first)) {
      point += x.shown(read.styles).length;
    }
    widget.library.keepPoint(
      widget.dir,
      widget.doc.id,
      point,
      isChapter: widget.doc.inManuscript,
      text: _editor.items[first].para.text,
    );
  }

  /// Quanto se rolou no mesmo sentido, e se foi o dedo.
  double _run = 0;
  bool _byHand = false;

  /// As barras só obedecem depois disto no mesmo sentido: o dedo treme, e o
  /// Android devolve uma fração para trás no fim do arrasto.
  static const _barsAfter = 24.0;

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    if (n is ScrollEndNotification &&
        !(_touch.currentState?.dragging ?? false)) {
      _settleAfterFrame();
    }
    // Quem usa o leitor de tela não adivinha uma barra que sumiu.
    if (n is UserScrollNotification) {
      _byHand = n.direction != ScrollDirection.idle;
      if (!_byHand) _run = 0;
    } else if (n is ScrollUpdateNotification &&
        _byHand &&
        !_review.isOpen &&
        !_editor.writing &&
        !MediaQuery.accessibleNavigationOf(context)) {
      final delta = n.scrollDelta ?? 0;
      _run = delta.sign == _run.sign ? _run + delta : delta;
      if (_run.abs() >= _barsAfter) _bars.value = _run < 0;
      // No começo do texto elas estão sempre à vista.
      if (n.metrics.extentBefore == 0) _bars.value = true;
    }
    return false;
  }

  // -------------------------------------------------------------- a escrita --

  /// Só num livro do computador: só dele o texto tem para onde ir.
  bool get _canWrite =>
      widget.library.isLinked(_folder) && _read != null && !_read!.doc.tracked;

  /// O teclado foi embora sem avisar (o voltar do Android): para de escrever.
  /// Um instante depois, porque ele também pisca ao trocar de campo.
  Timer? _keyboardGone;
  bool _keyboard = false;

  @override
  void didChangeMetrics() {
    final up = View.of(context).viewInsets.bottom > 0, was = _keyboard;
    _keyboard = up;
    if (up) {
      // Só o que sobe do nada tira o painel: ao descer, o Android encolhe o
      // teclado aos poucos, e no meio do caminho ele ainda ocupa a tela.
      if (!was) _editor.keyboardUp();
      _keyboardGone?.cancel();
      _keyboardGone = null;
    } else if (was && _editor.writing) {
      _keyboardGone = Timer(const Duration(milliseconds: 400), () {
        final state = WidgetsBinding.instance.lifecycleState;
        // Um painel no lugar do teclado: a escrita continua.
        if (mounted &&
            state == AppLifecycleState.resumed &&
            _editor.panel == null) {
          _editor.close();
        }
      });
    }
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  /// Um toque no texto, no lugar [at]: com as barras escondidas, elas voltam; à
  /// vista, escreve-se ali. [seen] é false para o leitor de tela.
  void _tap(
    Pos at, {
    TextAffinity affinity = TextAffinity.downstream,
    bool seen = true,
  }) {
    if (seen && _commenting == null) {
      if (_markAt(at) case final e?) return _review.open(e);
    }
    if (_review.isOpen && seen) return _review.close();
    if (seen && !_bars.value) {
      _bars.value = true;
      return;
    }
    final l10n = AppLocalizations.of(context);
    if (_commenting != null) return;
    if (_canWrite) {
      if (_editor.items[at.para].para.locked) {
        return _say(l10n.writeLocked);
      }
      _editor.open(at.para, at.offset, affinity: affinity);
    } else if (widget.library.isLinked(_folder) &&
        (_read?.doc.tracked ?? false)) {
      _say(l10n.writeTracked);
    }
  }

  /// Uma mudança encostou no que só o computador muda.
  void _refused() {
    unawaited(HapticFeedback.heavyImpact());
    final l10n = AppLocalizations.of(context);
    _say(_editor.collapsed ? l10n.writeLocked : l10n.selectionLocked);
  }

  /// Lendo, há um trecho selecionado: as barras saem de cima das alças.
  void _onSelection(bool some) {
    if (some) _review.close();
    if (!MediaQuery.accessibleNavigationOf(context)) _bars.value = !some;
    setState(() {});
  }

  /// Tira o trecho selecionado, com o desfazer à mão.
  bool _remove() {
    final l10n = AppLocalizations.of(context), first = _editor.from.para;
    final above = first < (_firstShown ?? 0);
    if (!_editor.removeSelected()) return false;
    if (above) {
      // O começo do trecho estava acima da tela: vai-se até ele.
      setState(() {
        _editor.start = min(first, _editor.items.length - 1);
        _restart();
      });
    }
    _settleAfterFrame();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.selectionRemoved),
          persist: false,
          action: SnackBarAction(
            label: l10n.writeUndo,
            onPressed: () {
              if (mounted) _editor.undoClosed();
            },
          ),
        ),
      );
    return true;
  }

  void _go(
    ReadingDoc doc, {
    bool replace = false,
    int? at,
    bool write = false,
    bool review = false,
  }) {
    _editor.close();
    final route = MaterialPageRoute<void>(
      builder: (_) => ReaderPage(
        library: widget.library,
        book: _book,
        dir: widget.dir,
        doc: doc,
        at: at,
        write: write,
        review: review,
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
      for (final n in _book.notes) {
        if (n.id == id) return _go(ReadingDoc.note(n));
      }
    } else {
      final chapter = _book.find(id)?.$1;
      if (chapter != null && !chapter.isPart) {
        return _go(ReadingDoc.chapter(chapter));
      }
      final loose = _book.findAny(id);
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
                block: TextBlock(BlockKind.paragraph, _read!.notes[index]),
                style: _style(context),
                typeset: _typeset(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// O capítulo de antes e o de depois.
  (BookNode?, BookNode?) get _around {
    if (!widget.doc.inManuscript) return (null, null);
    final all = _book.chapters.toList();
    final at = all.indexWhere((c) => c.id == widget.doc.id);
    return (
      at > 0 ? all[at - 1] : null,
      at >= 0 && at + 1 < all.length ? all[at + 1] : null,
    );
  }

  // ---------------------------------------------------------------- a tela --

  TextStyle _style(BuildContext context) =>
      readingStyle(Theme.of(context).colorScheme, widget.library.textStep);

  /// [writing]: uma fonte que só se deixa ver não serve num campo.
  Typeset? _typeset(BuildContext context, {bool writing = false}) {
    final read = _read;
    if (!widget.library.bookLook || read == null) return null;
    return Typeset(
      Theme.of(context).colorScheme,
      fontSize: readingSizes[widget.library.textStep],
      bodyPt: read.bodySize,
      fontOf: (f) => widget.library.fonts.nameFor(_folder, f, writing: writing),
      justify: widget.library.bookAlign,
    );
  }

  StyleBook _styleBook(BuildContext context, {bool writing = false}) =>
      StyleBook(
        styles: _read!.styles,
        offered: _read!.offered,
        body: _editor.body,
        typeset: _typeset(context, writing: writing),
        justifies: widget.library.bookLook && widget.library.bookAlign,
      );

  /// O painel Formatar para o trecho selecionado.
  void _formatSelected() {
    if (_editor.picked.isEmpty) {
      return _say(AppLocalizations.of(context).formatLocked);
    }
    final book = _styleBook(context);
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        // O texto continua à vista: é nele que se vê a mudança.
        barrierColor: Colors.transparent,
        builder: (context) => ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.45,
          ),
          child: SafeArea(
            child: FormatPanel(editor: _editor, book: book),
          ),
        ),
      ),
    );
  }

  void _search() => unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SearchPage(
          library: widget.library,
          dir: widget.dir,
          book: widget.library.open(widget.dir) ?? widget.book,
          onOpen: _go,
        ),
      ),
    ),
  );

  void _showSize() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => SizeSheet(
      library: widget.library,
      folder: _folder,
      fonts: _read?.fonts ?? const {},
    ),
  );

  @override
  Widget build(BuildContext context) {
    final writing = _editor.writing;
    return PopScope(
      canPop:
          !writing &&
          !_review.isOpen &&
          _commenting == null &&
          _editor.collapsed,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        if (_commenting != null) return setState(() => _commenting = null);
        if (_review.isOpen) return _review.close();
        if (!writing) return _touch.currentState?.clear();
        // O voltar tira o painel antes de encerrar a escrita.
        _editor.panel != null ? _editor.showKeyboard() : _editor.close();
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: Listenable.merge([
              widget.library,
              widget.library.pending,
            ]),
            builder: (context, _) => Column(
              children: [
                Expanded(child: _page(context)),
                if (writing && _read != null)
                  WriteTools(
                    editor: _editor,
                    book: _styleBook(context, writing: true),
                    onSplit: widget.doc.inManuscript
                        ? () => unawaited(_split())
                        : null,
                    onNewChapter: widget.doc.inManuscript
                        ? () => unawaited(_newChapter())
                        : null,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _page(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final node = widget.doc.node, pending = widget.library.pending;
    final (before, after) = _around;
    final open = _review.current, waiting = _review.left.length;
    final marked = _review.suggestions.isNotEmpty;
    Neighbor? neighbor(BookNode? n) => n == null
        ? null
        : (
            title: n.title,
            open: () => _go(ReadingDoc.chapter(n), replace: true),
          );
    return Stack(
      children: [
        Positioned.fill(child: _body(context, l10n)),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: SlidingBar(
            shown: _bars,
            out: const Offset(0, -1),
            child: TopBar(
              title: _review.clean
                  ? l10n.reviewCleanTitle
                  : open != null && waiting > 0
                  ? l10n.reviewLeft(waiting)
                  : _title,
              count: _editor.writing ? _count(context, l10n) : null,
              problem: pending.failed ? l10n.writeDisk : null,
              onBack: () {
                if (_commenting != null) {
                  return setState(() => _commenting = null);
                }
                if (_review.isOpen) return _review.close();
                _editor.close();
                Navigator.of(context).pop();
              },
              menu: _editor.writing
                  ? WriteActions(editor: _editor)
                  : marked || _review.clean
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: _review.clean
                              ? l10n.reviewMarks
                              : l10n.reviewClean,
                          isSelected: _review.clean,
                          onPressed: () => _review.clean = !_review.clean,
                          icon: const Icon(Icons.visibility_outlined),
                          selectedIcon: const Icon(
                            Icons.visibility_off_outlined,
                          ),
                        ),
                        if (!_review.isOpen) ?_menu(l10n),
                      ],
                    )
                  : _review.isOpen
                  ? null
                  : _menu(l10n),
            ),
          ),
        ),
        if (_review.undo case final u? when _review.isOpen)
          Positioned(
            left: 16,
            right: 16,
            top: topBarHeight + 4,
            child: UndoPill(say: u.say, onUndo: _undoReview),
          ),
        if (_commenting case final a?)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: NewCommentCard(
              quote: a.quote,
              onSave: _saveComment,
              onCancel: () => setState(() => _commenting = null),
            ),
          )
        else if (open != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ReviewCard(
              key: ValueKey(open.id),
              library: widget.library,
              session: _review,
              entry: open,
              onGo: _review.open,
              onList: _showList,
            ),
          )
        else if (_review.finished)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ReviewDoneCard(
              session: _review,
              chapter: widget.doc.inManuscript,
              next: switch (_next) {
                (final BookNode n, final int count) => l10n.reviewNextChapter(
                  n.title,
                  count,
                ),
                null => null,
              },
              onNext: () => _go(
                ReadingDoc.chapter(_next!.$1),
                replace: true,
                review: true,
              ),
              onRead: _review.close,
              onList: _showList,
            ),
          )
        else if (!_editor.writing)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SlidingBar(
              shown: _bars,
              out: const Offset(0, 1),
              child: BottomPill(
                before: neighbor(before),
                after: neighbor(after),
                onSize: _showSize,
                toReview: waiting,
                onReview: _openReview,
                onSearch: _search,
                onPlan: node == null
                    ? null
                    : () => showPlanSheet(
                        context,
                        library: widget.library,
                        dir: widget.dir,
                        node: node,
                      ),
              ),
            ),
          ),
      ],
    );
  }

  /// As palavras do texto, pela conta do computador, e as de agora.
  Widget _count(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final words = ListenableBuilder(
      listenable: _editor.tools,
      builder: (context, _) {
        final now = _editor.wordsNow;
        return Text(
          [
            l10n.words(max(0, _editor.words + _uncounted)),
            if (now > 0) l10n.wordsNow(now),
          ].join(', '),
          // Numa linha só: um livro grande não estoura a barra.
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: topBarStyle(theme.colorScheme),
        );
      },
    );
    // Só se escreve num livro que vem do computador: há com quem se acertar.
    final sync = widget.library.desk;
    if (sync is! PhoneSync) return words;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: words),
        SyncMark(
          sync: sync,
          pending: widget.library.pending,
          folder: _folder,
          doc: widget.doc.id,
        ),
      ],
    );
  }

  Widget _body(BuildContext context, AppLocalizations l10n) {
    if (_failed) return _Message(l10n.chapterUnreadable);
    final read = _read;
    // Um capítulo se lê em milissegundos: sem animação de espera.
    if (read == null) return const SizedBox.shrink();
    final items = _editor.items, start = _editor.start;
    if (!_editor.writing &&
        !items.any((x) => x.touched || x.shown(read.styles).isNotEmpty)) {
      return _Message(
        l10n.chapterEmpty,
        action: _canWrite ? l10n.write : null,
        onAction: _editor.openEmpty,
      );
    }
    final style = _style(context);
    Widget item(int i) {
      final x = items[i];
      // O que se digita num parágrafo só desenha a ele.
      final text = ListenableBuilder(
        listenable: x.turn,
        builder: (context, _) => _paragraph(context, l10n, i, style),
      );
      return ItemBox(
        key: x.key,
        item: x,
        child: i == _lit && !_editor.writing
            ? _Glow(onGone: () => setState(() => _lit = null), child: text)
            : text,
      );
    }

    // O lado direito é do parágrafo: a marca de um comentário mora ali.
    const sides = EdgeInsets.only(left: _side);
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: Scrollbar(
        controller: _scroll,
        child: PageTouch(
          key: _touch,
          editor: _editor,
          scroll: _scroll!,
          canWrite: _canWrite,
          onTap: (at, affinity) => _tap(at, affinity: affinity),
          onMargin: () => _bars.value = true,
          onSelection: _onSelection,
          onRemove: _remove,
          onFormat: _formatSelected,
          onComment: _can('revisao') ? _comment : null,
          onScrolled: _settleAfterFrame,
          child: CustomScrollView(
            key: const Key('leitura'),
            controller: _scroll,
            center: _center,
            slivers: [
              SliverPadding(
                padding:
                    sides +
                    const EdgeInsets.only(top: topBarHeight + _headSpace),
                sliver: SliverList.builder(
                  key: ValueKey(_lists),
                  itemCount: start,
                  itemBuilder: (_, i) => item(start - 1 - i),
                ),
              ),
              SliverPadding(
                key: _center,
                padding: sides,
                sliver: SliverList.builder(
                  key: ValueKey(_lists),
                  itemCount: items.length - start,
                  itemBuilder: (_, i) => item(start + i),
                ),
              ),
              if (_canWrite)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(_side - 12, 8, 12, 0),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: _editor.append,
                        icon: const Icon(Icons.add),
                        label: Text(l10n.writeAppend),
                      ),
                    ),
                  ),
                ),
              if (widget.doc.inManuscript)
                SliverToBoxAdapter(child: _neighbors(l10n)),
              const SliverSafeArea(
                top: false,
                sliver: SliverToBoxAdapter(child: SizedBox(height: 100)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _paragraph(
    BuildContext context,
    AppLocalizations l10n,
    int i,
    TextStyle style,
  ) {
    final read = _read!, x = _editor.items[i];
    final active = i == _editor.active;
    const side = EdgeInsets.only(right: _side);
    var blocks = x.shown(read.styles);
    final locked = x.para.locked, empty = blocks.isEmpty;
    final open = _review.talksIn(x);
    // Com uma conversa aberta, só o trecho dela.
    final marked = switch ((_commenting, _review.current)) {
      (final CommentAnchor a, _) => [if (a.para == i) _asThread(a)],
      (_, TalkEntry(:final thread, :final item)) => [
        if (identical(item, x)) thread,
      ],
      _ => _review.clean ? const <BookThread>[] : open,
    };
    if (empty) {
      if (!x.touched) return const SizedBox.shrink();
      // Um vazio que se acabou de fazer ocupa a linha dele.
      blocks = [
        x.look(read.styles).withRuns(const [TextRun('\u200b')]),
      ];
    }
    final typeset = _typeset(context, writing: active);
    final body = FieldSemantics(
      editor: _editor,
      item: x,
      active: active && !locked,
      onCopy: ({bool cut = false}) => _touch.currentState?.copy(cut: cut),
      onPaste: () => _touch.currentState?.paste(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final b in blocks)
            BlockView(
              block: b,
              style: style,
              typeset: typeset,
              onLink: _followLink,
              onNote: _showNote,
              marks: blocks.length == 1 && marked.isNotEmpty
                  ? _marksIn(b, marked)
                  : const [],
              tint: _tint,
            ),
        ],
      ),
    );
    final writable = _canWrite && !locked;
    final Widget text = Semantics(
      label: empty && !active ? l10n.writeEmpty : null,
      hint: writable ? l10n.writeTapHint : null,
      onTap: writable && !active
          ? () => _tap(Pos(i, x.para.text.length), seen: false)
          : null,
      child: !locked || !_editor.writing
          ? body
          : Stack(
              clipBehavior: Clip.none,
              children: [
                body,
                // Na margem, para o texto não mudar de largura.
                Positioned(
                  right: 2 - _side,
                  top: 4,
                  child: Icon(
                    Icons.lock_outline,
                    size: 18,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    semanticLabel: l10n.writeLocked,
                  ),
                ),
              ],
            ),
    );
    final page = Padding(padding: side, child: text);
    if (_editor.writing) {
      // O foco (D-141): só o que se escreve fica aceso.
      final lit = i >= _editor.from.para && i <= _editor.to.para;
      return widget.library.focusMode
          ? Opacity(opacity: lit ? 1 : 0.35, child: page)
          : page;
    }
    if (open.isEmpty) return page;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Stack(
        children: [
          page,
          Positioned(
            right: 0,
            top: 0,
            child: IconButton(
              tooltip: l10n.commentCount(open.length),
              padding: const EdgeInsets.only(left: 26),
              color: ReviewColors.of(Theme.of(context).colorScheme).comment,
              onPressed: () => _review.open(
                _review.talks.firstWhere((e) => identical(e.item, x)),
              ),
              icon: const Icon(Icons.chat_bubble_outline, size: 18),
            ),
          ),
        ],
      ),
    );
  }

  /// No fim do capítulo: o próximo e o anterior.
  Widget _neighbors(AppLocalizations l10n) {
    final (before, after) = _around;
    final colors = Theme.of(context).colorScheme;
    Widget row(String label, BookNode n, IconData icon) => ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: _side),
      title: Text(
        label,
        style: TextStyle(fontSize: 13, color: colors.onSurfaceVariant),
      ),
      subtitle: Text(n.title, style: bookTitleStyle(colors, 18)),
      trailing: Icon(icon),
      onTap: () => _go(ReadingDoc.chapter(n), replace: true),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: Column(
        children: [
          const Divider(indent: _side, endIndent: _side),
          if (after != null)
            row(l10n.nextChapter, after, Icons.chevron_right)
          else
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                l10n.endOfBook,
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
            ),
          if (before != null)
            row(l10n.previousChapter, before, Icons.chevron_left),
        ],
      ),
    );
  }
}

/// O realce de onde a busca parou: some sozinho.
class _Glow extends StatelessWidget {
  const _Glow({required this.child, required this.onGone});
  final Widget child;
  final VoidCallback onGone;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 1, end: 0),
    duration: const Duration(milliseconds: 2600),
    curve: Curves.easeInCubic,
    onEnd: onGone,
    child: child,
    builder: (context, v, child) => ColoredBox(
      color: Theme.of(context).colorScheme.secondaryContainer
          .withValues(alpha: v),
      child: child,
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          Text(text, textAlign: TextAlign.center),
          if (action case final a?)
            FilledButton(onPressed: onAction, child: Text(a)),
        ],
      ),
    ),
  );
}
