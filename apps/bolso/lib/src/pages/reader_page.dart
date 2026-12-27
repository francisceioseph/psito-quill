// Um capítulo, uma nota ou um texto fora do manuscrito: ler e escrever são a
// mesma página (D-139). O que se toca vira um campo no lugar, com a mesma
// letra e as mesmas medidas, e nada sai do lugar.
//
// A lista é montada aos poucos (só os parágrafos da tela), e abre no ponto em
// que a leitura parou sem medir o que vem antes: o parágrafo guardado é o
// `center` do CustomScrollView, os de antes crescem para cima.
//
// Só se escreve num livro do computador pareado. O que se muda mora no
// `page_editor.dart`.
import 'dart:async';
import 'dart:io';
import 'dart:math' show max, min;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/chapter_text.dart';
import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/overlay.dart' show headingLevel;
import 'package:psito_quill_book/paragraphs.dart';

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';
import '../pending.dart' show wordsIn;
import '../theme.dart';
import '../typeset.dart';
import 'block_view.dart';
import 'comment_card.dart';
import 'page_bars.dart';
import 'format_panel.dart';
import 'page_editor.dart';
import 'page_selection.dart';
import 'page_text.dart';
import 'plan_sheet.dart';
import 'search_view.dart';
import 'size_sheet.dart';
import 'versions_page.dart';
import 'title_dialog.dart';
import 'write_tools.dart';

class ReaderPage extends StatefulWidget {
  const ReaderPage({
    super.key,
    required this.library,
    required this.book,
    required this.dir,
    required this.doc,
    this.write = false,
    this.at,
  });
  final Library library;
  final Book book;
  final String dir;
  final ReadingDoc doc;

  /// Já abre escrevendo (um rascunho novo).
  final bool write;

  /// Abre neste parágrafo, com um realce que some (um achado da busca).
  final int? at;

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> with WidgetsBindingObserver {
  /// O espaço antes do primeiro parágrafo, fora a barra, e o dos lados.
  static const _headSpace = 16.0, _side = 28.0;

  /// O que o campo guarda para o cursor à direita do texto: ele ganha isso a
  /// mais, e as linhas quebram no mesmo lugar da leitura.
  static const _caretRoom = 3.0;

  final _center = GlobalKey();
  ScrollController? _scroll;
  late final PageEditor _editor;
  late final _selection = SelectionController(
    _editor,
    (x) => x.para.locked
        ? 0
        : BlockView.indentOf(x.look(_read!.styles), _typeset(context))
              is TextSpan
        ? 1
        : 0,
  );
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
      ..addListener(_onEditor);
    _life = AppLifecycleListener(onHide: _editor.flush);
    WidgetsBinding.instance.addObserver(this);
    widget.library.readerOpened();
    widget.library.addListener(_onLibrary);
    widget.library.fonts.addListener(_onFonts);
    unawaited(
      _load().then((_) {
        if (widget.write && mounted && _canWrite) _editor.openEmpty();
      }),
    );
  }

  @override
  void dispose() {
    _keyboardGone?.cancel();
    _selection.dispose();
    _editor
      ..removeListener(_onEditor)
      ..dispose();
    _life.dispose();
    WidgetsBinding.instance.removeObserver(this);
    widget.library.removeListener(_onLibrary);
    widget.library.fonts.removeListener(_onFonts);
    widget.library.readerClosed();
    _scroll?.dispose();
    _bars.dispose();
    super.dispose();
  }

  String get _folder => nameOf(widget.dir);

  // --------------------------------------------------------- os comentários --

  /// As conversas da cópia, pelo parágrafo: ele muda de lugar ao se escrever.
  final _threadsAt = <Key, List<BookThread>>{};

  /// As abertas do parágrafo [x], com o que se fez aqui.
  List<BookThread> _openIn(PageItem x) {
    final all = _threadsAt[x.key];
    if (all == null) return const [];
    return [
      for (final t in widget.library.pending.commentsOver(
        _folder,
        widget.doc.id,
        all,
      ))
        if (!t.resolved) t,
    ];
  }

  /// A conversa aberta no cartão; o texto continua à vista (D-149).
  CommentKey? _talk;

  /// Todas as do texto, com o que se fez aqui, e a vez da aberta (-1: nenhuma).
  (List<BookThread>, int) get _talks {
    final talk = _talk, read = _read;
    if (talk == null || read == null) return (const [], -1);
    final all = widget.library.pending.commentsOver(
      _folder,
      widget.doc.id,
      read.threads,
    );
    return (all, all.indexWhere((t) => t.root.key == talk));
  }

  void _showComments() {
    final all = _read?.threads ?? const [];
    if (all.isEmpty) {
      return _say(AppLocalizations.of(context).commentsNone);
    }
    _openTalk(all.first);
  }

  void _closeTalk() => setState(() => _talk = null);

  /// Abre a conversa [t], com o trecho dela acima do cartão.
  void _openTalk(BookThread t) {
    final at = _editor.items.indexWhere(
      (x) => _threadsAt[x.key]?.any((o) => o.root.key == t.root.key) ?? false,
    );
    var inSight = at < 0;
    if (at >= 0) {
      if (_boxOf(at) case (final RenderBox box, final RenderBox port)) {
        final top = box.localToGlobal(Offset.zero, ancestor: port).dy;
        inSight =
            top >= topBarHeight &&
            top + box.size.height <= port.size.height * 0.5;
      }
    }
    setState(() {
      _talk = t.root.key;
      _bars.value = true;
      if (inSight) return;
      _editor.start = at;
      _restart();
    });
    if (!inSight) _settleAfterFrame();
  }

  /// Onde o trecho de cada conversa está no bloco [b]: a vez dele mais perto
  /// de onde o comentário está.
  static List<(int, int)> _marksIn(TextBlock b, List<BookThread> threads) {
    final text = b.runs.map((r) => r.text).join();
    return [
      for (final t in threads)
        if (t.root.quote.isNotEmpty)
          if (_nearest(text, t.root.quote, t.offset) case final at?)
            (at, at + t.root.quote.length),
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
    final box = _editor.items[i].key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    // Um selecionado fica montado longe da tela, sem lugar nela.
    for (RenderObject? o = box; o != null; o = o.parent) {
      final d = o.parentData;
      if (d is SliverMultiBoxAdaptorParentData) {
        if (d.keptAlive) return null;
        break;
      }
    }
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
    _threadsAt
      ..clear()
      ..addAll({
        for (final t in read.threads)
          if (t.para >= 0 && t.para < _editor.items.length)
            _editor.items[t.para].key: const [],
      });
    for (final t in read.threads) {
      if (t.para < 0 || t.para >= _editor.items.length) continue;
      final k = _editor.items[t.para].key;
      _threadsAt[k] = [..._threadsAt[k]!, t];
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
    if (n is ScrollEndNotification && !_selection.rolling) _settleAfterFrame();
    // Quem usa o leitor de tela não adivinha uma barra que sumiu.
    if (n is UserScrollNotification) {
      _byHand = n.direction != ScrollDirection.idle;
      if (!_byHand) _run = 0;
    } else if (n is ScrollUpdateNotification &&
        _byHand &&
        _talk == null &&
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

  /// Um toque no parágrafo [i]: com as barras escondidas, elas voltam; à vista,
  /// escreve-se ali. [at] é o ponto do toque; null é o leitor de tela.
  void _tap(int i, Offset? at) {
    // Com um trecho selecionado, o toque só o solta.
    if (_selection.isActive) return _selection.clear();
    if (_talk != null && at != null) return _closeTalk();
    if (at != null && !_bars.value) {
      _bars.value = true;
      return;
    }
    final l10n = AppLocalizations.of(context), x = _editor.items[i];
    if (_canWrite) {
      if (x.para.locked) return _say(l10n.writeLocked);
      _editor.open(i, at == null ? x.para.text.length : _offsetAt(x, at));
    } else if (widget.library.isLinked(_folder) &&
        (_read?.doc.tracked ?? false)) {
      _say(l10n.writeTracked);
    }
  }

  /// As barras saem de cima das alças.
  void _onSelect() {
    if (_talk != null) _closeTalk();
    _editor.close();
    if (!MediaQuery.accessibleNavigationOf(context)) _bars.value = false;
  }

  /// Tira o trecho selecionado, com o desfazer à mão.
  bool _remove(PageRange r) {
    final l10n = AppLocalizations.of(context);
    if (!_editor.canRemove(r.first, r.last)) {
      _say(l10n.selectionLocked);
      return false;
    }
    final above = r.first < (_firstShown ?? 0);
    _editor.removeRange(r.first, r.from, r.last, r.to);
    if (above) {
      // O começo do trecho estava acima da tela: vai-se até ele.
      setState(() {
        _editor.start = min(r.first, _editor.items.length - 1);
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

  /// O menu do campo. "Selecionar mais" vem junto do copiar: no fim, ele
  /// ficaria atrás dos três pontos.
  Widget _fieldMenu(BuildContext context, EditableTextState field) {
    const first = {
      ContextMenuButtonType.cut,
      ContextMenuButtonType.copy,
      ContextMenuButtonType.paste,
    };
    final all = field.contextMenuButtonItems;
    return textMenu(context, field.contextMenuAnchors, [
      ...all.where((b) => first.contains(b.type)),
      ContextMenuButtonItem(
        label: AppLocalizations.of(context).selectMore,
        onPressed: _selectMore,
      ),
      ...all.where((b) => !first.contains(b.type)),
    ]);
  }

  /// Do campo para a seleção da página, a partir do parágrafo dele.
  void _selectMore() {
    final x = _editor.items[_editor.active!];
    _editor.close();
    _selectSoon(x, 8);
  }

  /// O parágrafo que era o campo leva uns quadros até entrar na seleção.
  void _selectSoon(PageItem x, int tries) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        final text = mounted && !_editor.writing ? _textOf(x) : null;
        if (text == null || !text.hasSize) return;
        final at = text.localToGlobal(
          text.getOffsetForCaret(const TextPosition(offset: 2), Rect.zero) +
              const Offset(1, 8),
        );
        if (!_selection.selectAt(x, at) && tries > 0) {
          _selectSoon(x, tries - 1);
        }
      })
      ..ensureVisualUpdate();
  }

  /// O texto de [x] como está desenhado.
  static RenderParagraph? _textOf(PageItem x) {
    RenderParagraph? text;
    void look(RenderObject o) {
      if (text != null) return;
      if (o is RenderParagraph) {
        text = o;
      } else {
        o.visitChildren(look);
      }
    }

    final o = x.key.currentContext?.findRenderObject();
    if (o != null) look(o);
    return text;
  }

  /// A posição no texto de [x] debaixo do ponto [at].
  int _offsetAt(PageItem x, Offset at) {
    final length = x.para.text.length;
    if (length == 0) return 0;
    final p = _textOf(x);
    if (p == null) return length;
    final lead = BlockView.indentOf(
      x.look(_read!.styles),
      _typeset(context, writing: true),
    );
    final offset = p.getPositionForOffset(p.globalToLocal(at)).offset;
    return (offset - (lead == null ? 0 : 1)).clamp(0, length);
  }

  void _go(
    ReadingDoc doc, {
    bool replace = false,
    int? at,
    bool write = false,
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
  void _formatRange(PageRange r) {
    final some = _editor.items.getRange(r.first, r.last + 1);
    if (some.every((x) => x.para.locked)) {
      return _say(AppLocalizations.of(context).formatLocked);
    }
    final target = RangeFormat(_editor, r), book = _styleBook(context);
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
            child: FormatPanel(target: target, book: book),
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
      canPop: !writing && _talk == null,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        if (_talk != null) return _closeTalk();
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
    final (talks, talk) = _talks;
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
              title: talk < 0 ? _title : l10n.commentCount(talks.length),
              count: _editor.writing ? _count(context, l10n) : null,
              problem: pending.failed ? l10n.writeDisk : null,
              onBack: () {
                if (_talk != null) return _closeTalk();
                _editor.close();
                Navigator.of(context).pop();
              },
              menu: _editor.writing
                  ? WriteActions(editor: _editor)
                  : talk < 0
                  ? _menu(l10n)
                  : null,
            ),
          ),
        ),
        if (talk >= 0)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: CommentCard(
              key: ValueKey(talks[talk].root.key),
              library: widget.library,
              folder: _folder,
              doc: widget.doc.id,
              thread: talks[talk],
              copy: _read!.threads.firstWhere(
                (t) => t.root.key == talks[talk].root.key,
              ),
              onBefore: talk > 0 ? () => _openTalk(talks[talk - 1]) : null,
              onNext: talk + 1 < talks.length
                  ? () => _openTalk(talks[talk + 1])
                  : null,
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
                onComments: _showComments,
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
    return ListenableBuilder(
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
    final style = _style(context), typeset = _typeset(context);
    Widget item(int i) => KeyedSubtree(
      key: items[i].key,
      // Por fora do que muda no parágrafo: um só por vez se registra.
      child: SelectionListener(
        selectionNotifier: items[i].selection,
        child: i == _lit && !_editor.writing
            ? _Glow(
                onGone: () => setState(() => _lit = null),
                child: _paragraph(context, l10n, i, style, typeset),
              )
            : _paragraph(context, l10n, i, style, typeset),
      ),
    );
    // O lado direito é do parágrafo: a marca de um comentário mora ali.
    const sides = EdgeInsets.only(left: _side);
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: Scrollbar(
        controller: _scroll,
        // O Ctrl+Z de um teclado de verdade: o do campo não conhece os
        // parágrafos nem o negrito.
        child: Actions(
          actions: {
            UndoTextIntent: CallbackAction<UndoTextIntent>(
              onInvoke: (_) => _editor.undo(),
            ),
            RedoTextIntent: CallbackAction<RedoTextIntent>(
              onInvoke: (_) => _editor.redo(),
            ),
          },
          // Um toque na margem também traz as barras.
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            excludeFromSemantics: true,
            onTap: () => _bars.value = true,
            child: PageSelection(
              controller: _selection
                ..scroll = _scroll
                ..onScrolled = _settleAfterFrame,
              canWrite: _canWrite,
              onStart: _onSelect,
              onEnd: () => _bars.value = true,
              onRemove: _remove,
              onFormat: _formatRange,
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
                        padding: const EdgeInsets.fromLTRB(
                          _side - 12,
                          8,
                          12,
                          0,
                        ),
                        child: SelectionContainer.disabled(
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
                    ),
                  if (widget.doc.inManuscript)
                    SliverToBoxAdapter(
                      child: SelectionContainer.disabled(
                        child: _neighbors(l10n),
                      ),
                    ),
                  const SliverSafeArea(
                    top: false,
                    sliver: SliverToBoxAdapter(child: SizedBox(height: 100)),
                  ),
                ],
              ),
            ),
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
    Typeset? typeset,
  ) {
    final read = _read!, x = _editor.items[i];
    const side = EdgeInsets.only(right: _side - _caretRoom);
    if (i == _editor.active) {
      return Padding(padding: side, child: _fieldOf(context, x, style));
    }
    var blocks = x.shown(read.styles);
    final locked = x.para.locked, empty = blocks.isEmpty;
    final open = _openIn(x);
    // Com uma conversa aberta, só o trecho dela.
    final marked = _talk == null
        ? open
        : [
            for (final t in _threadsAt[x.key] ?? const <BookThread>[])
              if (t.root.key == _talk) t,
          ];
    if (empty) {
      if (!x.touched) return const SizedBox.shrink();
      // Um vazio que se acabou de fazer ocupa a linha dele.
      blocks = [
        x.look(read.styles).withRuns(const [TextRun('\u200b')]),
      ];
    }
    final body = Padding(
      padding: const EdgeInsets.only(right: _caretRoom),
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
            ),
        ],
      ),
    );
    final writable = _canWrite && !locked;
    final Widget text = Semantics(
      label: empty ? l10n.writeEmpty : null,
      hint: writable ? l10n.writeTapHint : null,
      onTap: writable ? () => _tap(i, null) : null,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        excludeFromSemantics: true,
        onTapUp: (d) => _tap(i, d.globalPosition),
        child: !locked || !_editor.writing
            ? body
            : Stack(
                clipBehavior: Clip.none,
                children: [
                  body,
                  // Na margem, para o texto não mudar de largura.
                  Positioned(
                    right: _caretRoom - _side + 2,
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
      ),
    );
    final page = Padding(padding: side, child: text);
    if (_editor.writing) {
      // O foco (D-141): só o que se escreve fica aceso.
      return widget.library.focusMode
          ? Opacity(opacity: 0.35, child: page)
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
              color: Theme.of(context).colorScheme.primary,
              onPressed: () => _openTalk(open.first),
              icon: const Icon(Icons.chat_bubble_outline, size: 18),
            ),
          ),
        ],
      ),
    );
  }

  /// O campo no lugar do parágrafo: a mesma letra, o mesmo recuo, os mesmos
  /// espaços e a mesma largura de linha.
  Widget _fieldOf(BuildContext context, PageItem x, TextStyle style) {
    final look = x.look(_read!.styles);
    final page = _typeset(context, writing: true);
    _editor.field!.lead = BlockView.indentOf(look, page);
    return BlockView.place(
      look,
      style.fontSize!,
      page,
      TextField(
        key: const Key('campo'),
        controller: _editor.field,
        focusNode: _editor.focus,
        maxLines: null,
        textAlign: BlockView.alignOf(look, page),
        strutStyle: StrutStyle.disabled,
        keyboardType: TextInputType.multiline,
        textInputAction: TextInputAction.newline,
        textCapitalization: TextCapitalization.sentences,
        style: BlockView.fieldStyle(look, style, page),
        // Sem ficar debaixo da barra de cima.
        scrollPadding: const EdgeInsets.fromLTRB(20, topBarHeight + 12, 20, 24),
        decoration: const InputDecoration.collapsed(hintText: null),
        contextMenuBuilder: (context, field) => _fieldMenu(context, field),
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
