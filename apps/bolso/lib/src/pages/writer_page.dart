// Escrever num capítulo, numa nota ou num rascunho (D-133): os parágrafos em
// lista, e o que se toca vira um campo no lugar. Enter divide, apagar no
// começo junta. Um parágrafo travado (uma nota, um link, uma tabela) se lê e
// não muda: quem o entende inteiro é o computador.
//
// Só o campo aberto existe; os outros são texto. Cada mudança vai ao diário
// (`pending.dart`) numa pausa curta, e ao sair.
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:psito_quill_book/chapter_text.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/odf_text.dart' show sceneStyleName;
import 'package:psito_quill_book/overlay.dart';
import 'package:psito_quill_book/paragraphs.dart';

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';
import '../theme.dart';
import '../typeset.dart';
import 'block_view.dart';
import 'doc_state.dart';
import 'runs_controller.dart';

/// O corpo do texto, para quem não diz o estilo.
const bodyStyle = 'Text body';

class _Item {
  _Item(this.origin, this.para, [this.frame]) : _style = para.style;

  /// O lugar dele na base; null é novo. Muda quando o texto vai ao computador
  /// no meio da escrita.
  int? origin;
  Para para;

  /// A cara do parágrafo como veio, enquanto o estilo dele for o mesmo.
  final TextBlock? frame;
  final String _style;
  TextBlock? get ownFrame => para.style == _style ? frame : null;
  final key = GlobalKey();
}

/// Onde estava o cursor: o parágrafo e a posição; null sem campo aberto.
typedef _Caret = ({int at, int offset})?;

typedef _Was = (_Item, Para);

/// Um passo do desfazer: os parágrafos [before] viraram [after] em [at]. Só o
/// trecho mudado: um capítulo longo não se copia a cada passo.
typedef _Step = ({
  int at,
  List<_Was> before,
  List<_Was> after,
  _Caret from,
  _Caret to,
});

/// Quantos passos se desfazem.
const _maxSteps = 200;

class WriterPage extends StatefulWidget {
  const WriterPage({
    super.key,
    required this.library,
    required this.dir,
    required this.id,
    required this.title,
    required this.edit,
    this.start = 0,
    this.frames = const [],
    this.styles = const {},
    this.offered = const [],
    this.bodySize = 12,
  });
  final Library library;
  final String dir, id, title;

  /// O texto de agora, com a base de onde partiu.
  final TextEdit edit;

  /// O parágrafo em que se começa.
  final int start;

  /// A cara de cada parágrafo de [edit].
  final List<TextBlock> frames;

  /// Os estilos do documento, os que se oferecem, e o corpo em pontos.
  final Map<String, TextLook> styles;
  final List<String> offered;
  final double bodySize;

  @override
  State<WriterPage> createState() => _WriterPageState();
}

class _WriterPageState extends State<WriterPage> implements LiveText {
  late final _items = [
    for (final (i, e) in widget.edit.now.indexed)
      _Item(
        e.origin,
        e.para,
        i < widget.frames.length ? widget.frames[i] : null,
      ),
  ];

  /// De onde o texto partiu; o que já foi ao computador vira a base nova.
  late var _base = widget.edit.base;

  String get _folder => nameOf(widget.dir);

  /// O estilo do texto corrido deste documento: o editável mais usado.
  late final _body = _mostUsed();

  /// O item do campo aberto.
  int? _active;
  RunsController? _field;

  /// Um por campo: o mesmo nó passado de um campo a outro já tem o foco, e o
  /// teclado não se liga ao novo.
  FocusNode? _focus;
  final _center = GlobalKey();
  final _scroll = ScrollController();

  final _done = <_Step>[], _undone = <_Step>[];

  /// O parágrafo do campo, e o cursor, antes do que se está digitando; null
  /// se nada mudou desde o último passo.
  _Was? _typing;
  int _typingFrom = 0;
  int _offset = 0;
  bool _shrinking = false;
  Timer? _pause;
  late int _start = _items.isEmpty
      ? 0
      : widget.start.clamp(0, _items.length - 1);
  Timer? _save;
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    widget.library.live = this;
    _life = AppLifecycleListener(onHide: _flush);
    // Um texto vazio já abre pronto para escrever.
    if (_items.length == 1 && !_items.first.para.locked) {
      if (_items.first.para.runs.isEmpty) _open(0, 0);
    } else if (_items.isEmpty) {
      _items.add(_Item(null, Para(_body, const [])));
      _open(0, 0);
    }
  }

  @override
  void dispose() {
    _flush();
    _pause?.cancel();
    _life.dispose();
    _scroll.dispose();
    _field?.dispose();
    _focus?.dispose();
    if (identical(widget.library.live, this)) widget.library.live = null;
    super.dispose();
  }

  @override
  void flush() => _flush();

  /// O que está na tela acabou de ir: daqui em diante, muda-se a partir dele.
  @override
  void rebase() {
    final here = _items.toSet();
    for (final s in [..._done, ..._undone]) {
      for (final (i, _) in [...s.before, ...s.after]) {
        // Um que o desfazer traga de volta é novo para esta base.
        if (!here.contains(i)) i.origin = null;
      }
    }
    for (final (i, x) in _items.indexed) {
      x.origin = i;
    }
    _base = [for (final x in _items) x.para];
  }

  String _mostUsed() {
    final count = <String, int>{};
    for (final i in _items) {
      final p = i.para;
      if (p.locked || p.text.isEmpty || headingLevel(p.style) != null) continue;
      count[p.style] = (count[p.style] ?? 0) + 1;
    }
    var best = bodyStyle, n = 0;
    count.forEach((s, c) {
      if (c > n) (best, n) = (s, c);
    });
    return best;
  }

  // ------------------------------------------------------------- guardar --

  void _changed() {
    _save?.cancel();
    _save = Timer(const Duration(milliseconds: 400), _flush);
  }

  void _flush() {
    if (_save == null) return;
    _save!.cancel();
    _save = null;
    final before = widget.library.pending.failed;
    widget.library.pending.putText(
      _folder,
      widget.id,
      TextEdit(_base, [
        for (final i in _items) (origin: i.origin, para: i.para),
      ]),
    );
    if (before != widget.library.pending.failed && mounted) setState(() {});
  }

  // ------------------------------------------------------------ desfazer --

  void _push(_Step s) {
    _undone.clear();
    _done.add(s);
    if (_done.length > _maxSteps) _done.removeAt(0);
  }

  /// O que se digitou até aqui vira um passo.
  void _commit() {
    _pause?.cancel();
    final was = _typing;
    _typing = null;
    if (was == null || was.$1.para == was.$2) return;
    final i = _active!;
    _push((
      at: i,
      before: [was],
      after: [(was.$1, was.$1.para)],
      from: (at: i, offset: _typingFrom),
      to: (at: i, offset: _offset),
    ));
  }

  _Caret get _caret => _active == null ? null : (at: _active!, offset: _offset);

  bool get _canUndo => _done.isNotEmpty || _typing != null;

  void _undo() {
    _commit();
    if (_done.isEmpty) return setState(() {});
    final s = _done.removeLast();
    _undone.add(s);
    _put(s.at, s.after.length, s.before, s.from);
  }

  void _redo() {
    _commit();
    if (_undone.isEmpty) return;
    final s = _undone.removeLast();
    _done.add(s);
    _put(s.at, s.before.length, s.after, s.to);
  }

  /// Põe [now] no lugar dos [count] parágrafos em [at], com o cursor em
  /// [caret], à vista.
  void _put(int at, int count, List<_Was> now, _Caret caret) {
    bool built(int i) =>
        i >= 0 && i < _items.length && _items[i].key.currentContext != null;
    var near = false;
    for (var i = at - 1; i <= at + count; i++) {
      near |= built(i);
    }
    setState(() {
      _drop();
      _items.replaceRange(at, at + count, [for (final (i, _) in now) i]);
      for (final (i, p) in now) {
        i.para = p;
      }
      if (at < _start) _start += now.length - count;
      _start = _start.clamp(0, _items.length);
      if (!near) {
        // Longe da tela: a lista recomeça ali.
        _start = at.clamp(0, _items.length);
        _scroll.jumpTo(0);
      }
      if (caret != null) _open(caret.at, caret.offset);
    });
    _changed();
  }

  // -------------------------------------------------------------- editar --

  /// Fecha o campo. Quem chama pode ser ele mesmo, no meio de uma mudança:
  /// ele só se desfaz depois do quadro.
  void _drop() {
    final f = _field, n = _focus;
    _field = null;
    _focus = null;
    _active = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      f?.dispose();
      n?.dispose();
    });
  }

  /// Abre o campo no parágrafo [i], com o cursor em [offset].
  void _open(int i, int offset) {
    _commit();
    _drop();
    _active = i;
    _offset = offset;
    _field = RunsController(_items[i].para.runs, offset: offset)
      ..smart = widget.library.smartMarks
      ..onSmart = _commit
      ..onNewLine = _split
      ..onStartDeleted = _joinUp
      ..addListener(_onField);
    _last = _field!.version;
    final node = _focus = FocusNode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && node == _focus) node.requestFocus();
    });
  }

  String _last = '';
  void _onField() {
    final f = _field!, i = _items[_active!];
    final before = _offset;
    if (f.selection.isValid) _offset = max(0, f.selection.extentOffset - 1);
    if (f.version == _last) {
      setState(() {}); // o cursor andou: os botões
      return;
    }
    _last = f.version;
    final was = i.para, now = Para(was.style, f.runs);
    // Um passo é uma frase, ou o que se fez até uma pausa; apagar não se
    // mistura com escrever.
    final shrinks = now.text.length < was.text.length;
    if (_typing != null && shrinks != _shrinking) {
      final at = _offset;
      _offset = before;
      _commit();
      _offset = at;
    }
    _shrinking = shrinks;
    if (_typing == null) {
      _typing = (i, was);
      _typingFrom = before;
      _undone.clear();
    }
    i.para = now;
    _pause?.cancel();
    if (!shrinks &&
        _offset - _typingFrom > 2 &&
        _offset <= now.text.length &&
        now.text[_offset - 1] == ' ' &&
        '.!?…'.contains(now.text[_offset - 2])) {
      _commit();
    } else {
      _pause = Timer(const Duration(seconds: 1), _commit);
    }
    _changed();
    setState(() {});
  }

  void _toggle({required bool bold}) {
    _commit();
    _field!.toggle(bold: bold);
    _commit();
  }

  void _close() => setState(() {
    _commit();
    _drop();
  });

  /// O campo pediu uma quebra: o que está depois vira parágrafos novos.
  void _split(List<List<ParaRun>> parts) {
    _commit();
    final i = _active!, from = _caret, was = (_items[i], _items[i].para);
    final style = _items[i].para.style;
    // Depois de um título ou de uma cena vem o texto.
    final next = headingLevel(style) != null || style == sceneStyleName
        ? _body
        : style;
    setState(() {
      _items[i].para = Para(style, parts.first);
      _drop();
      _items.insertAll(i + 1, [
        for (final p in parts.skip(1)) _Item(null, Para(next, p)),
      ]);
      final at = i + parts.length - 1;
      if (i < _start) _start += parts.length - 1;
      final offset = parts.length > 2 ? _items[at].para.text.length : 0;
      _push((
        at: i,
        before: [was],
        after: [for (final x in _items.getRange(i, at + 1)) (x, x.para)],
        from: from,
        to: (at: at, offset: offset),
      ));
      _open(at, offset);
    });
    _changed();
  }

  /// Apagar no começo do parágrafo: junta com o de cima.
  bool _joinUp() {
    final i = _active!;
    if (i == 0) return false;
    final above = _items[i - 1];
    _commit();
    final mine = _items[i].para;
    final before = [(above, above.para), (_items[i], mine)], from = _caret;
    if (above.para.locked && mine.text.isNotEmpty) return false;
    setState(() {
      _drop();
      _items.removeAt(i);
      if (i <= _start && _start > 0) _start--;
      final at = above.para.text.length, locked = above.para.locked;
      if (!locked) {
        above.para = Para(above.para.style, [...above.para.runs, ...mine.runs]);
      }
      final to = locked ? null : (at: i - 1, offset: at);
      _push((
        at: i - 1,
        before: before,
        after: [(above, above.para)],
        from: from,
        to: to,
      ));
      if (to != null) _open(to.at, to.offset);
    });
    _changed();
    return true;
  }

  void _setStyle(String style) {
    final i = _active;
    if (i == null) return;
    _commit();
    final x = _items[i], was = x.para;
    if (style == was.style) return;
    setState(() => x.para = Para(style, was.runs));
    _push((
      at: i,
      before: [(x, was)],
      after: [(x, x.para)],
      from: _caret,
      to: _caret,
    ));
    _changed();
  }

  void _append() => setState(() {
    _commit();
    final x = _Item(null, Para(_body, const [])), at = _items.length;
    _items.add(x);
    _push((
      at: at,
      before: const [],
      after: [(x, x.para)],
      from: _caret,
      to: (at: at, offset: 0),
    ));
    _open(at, 0);
  });

  // --------------------------------------------------------------- a tela --

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      onPopInvokedWithResult: (popped, _) {
        if (popped) _flush();
      },
      child: Scaffold(
        appBar: AppBar(
          title: DocTitle(
            widget.title,
            library: widget.library,
            folder: _folder,
            id: widget.id,
          ),
          actions: [
            IconButton(
              tooltip: l10n.writeUndo,
              onPressed: _canUndo ? _undo : null,
              icon: const Icon(Icons.undo),
            ),
            IconButton(
              tooltip: l10n.writeRedo,
              onPressed: _undone.isEmpty ? null : _redo,
              icon: const Icon(Icons.redo),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.writeDone),
            ),
          ],
        ),
        body: Column(
          children: [
            if (widget.library.pending.failed)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    l10n.writeDisk,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            Expanded(
              // O Ctrl+Z de um teclado de verdade: o do campo não conhece os
              // parágrafos nem o negrito.
              child: Actions(
                actions: {
                  UndoTextIntent: CallbackAction<UndoTextIntent>(
                    onInvoke: (_) => _undo(),
                  ),
                  RedoTextIntent: CallbackAction<RedoTextIntent>(
                    onInvoke: (_) => _redo(),
                  ),
                },
                child: _list(context, l10n),
              ),
            ),
            if (_field != null) _tools(context, l10n),
          ],
        ),
      ),
    );
  }

  Typeset? _typeset(BuildContext context) => widget.library.bookLook
      ? Typeset(
          Theme.of(context).colorScheme,
          fontSize: readingSizes[widget.library.textStep],
          bodyPt: widget.bodySize,
          fontOf: (f) =>
              widget.library.fonts.nameFor(_folder, f, writing: true),
        )
      : null;

  /// Um bloco vazio com a cara de [x].
  TextBlock _frameOf(_Item x) =>
      x.ownFrame ?? blockOfStyle(x.para.style, widget.styles[x.para.style]);

  Widget _list(BuildContext context, AppLocalizations l10n) {
    final typeset = _typeset(context);
    final style = readingStyle(
      Theme.of(context).colorScheme,
      widget.library.textStep,
    );
    Widget item(int i) => KeyedSubtree(
      key: _items[i].key,
      child: _paragraph(context, l10n, i, style, typeset),
    );
    // Abre no parágrafo de antes, sem medir o que vem acima.
    return CustomScrollView(
      key: const Key('escrita'),
      controller: _scroll,
      center: _center,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          sliver: SliverList.builder(
            itemCount: _start,
            itemBuilder: (_, i) => item(_start - 1 - i),
          ),
        ),
        SliverPadding(
          key: _center,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
          sliver: SliverList.builder(
            itemCount: _items.length - _start,
            itemBuilder: (_, i) => item(_start + i),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 48),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: _append,
                icon: const Icon(Icons.add),
                label: Text(l10n.writeAppend),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _paragraph(
    BuildContext context,
    AppLocalizations l10n,
    int i,
    TextStyle style,
    Typeset? typeset,
  ) {
    final p = _items[i].para, look = _frameOf(_items[i]);
    final colors = Theme.of(context).colorScheme;
    if (p.locked) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: MergeSemantics(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  p.text.isEmpty ? '—' : p.text,
                  style: BlockView.styleOf(
                    look,
                    style,
                    typeset,
                  ).copyWith(color: colors.onSurfaceVariant),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 8, top: 4),
                child: Tooltip(
                  message: l10n.writeLocked,
                  triggerMode: TooltipTriggerMode.tap,
                  child: Icon(
                    Icons.lock_outline,
                    size: 20,
                    color: colors.onSurfaceVariant,
                    semanticLabel: l10n.writeLocked,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (i == _active) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainer,
            borderRadius: BorderRadius.circular(8),
          ),
          child: TextField(
            key: const Key('campo'),
            controller: _field,
            focusNode: _focus,
            maxLines: null,
            textAlign: look.align == BlockAlign.center
                ? TextAlign.center
                : typeset?.alignOf(look.look) ?? TextAlign.start,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            textCapitalization: TextCapitalization.sentences,
            style: BlockView.styleOf(look, style, typeset),
            decoration: const InputDecoration(
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.all(8),
            ),
          ),
        ),
      );
    }
    final empty = p.text.isEmpty;
    return Semantics(
      button: true,
      hint: l10n.writeTapHint,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => setState(() => _open(i, p.text.length)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: SizedBox(
              width: double.infinity,
              child: empty
                  ? Text(
                      '¶',
                      style: style.copyWith(color: colors.outline),
                      semanticsLabel: l10n.writeEmpty,
                    )
                  : BlockView(
                      block: look.withRuns(
                        runsOf(
                          p,
                          typeset == null ? const TextLook() : look.look,
                        ),
                      ),
                      style: style,
                      typeset: typeset,
                    ),
            ),
          ),
        ),
      ),
    );
  }

  String _styleName(AppLocalizations l10n, String style) =>
      switch (headingLevel(style)) {
        final int n => l10n.writeHeading(n),
        null when style == sceneStyleName => l10n.writeScene,
        null when style == _body => l10n.writeBody,
        null => switch (style) {
          'Text body' => l10n.styleTextBody,
          'Title' => l10n.styleTitle,
          'Subtitle' => l10n.styleSubtitle,
          'Quote' || 'Quotations' => l10n.styleQuote,
          'Intense Quote' => l10n.styleStrongQuote,
          'Standard' => l10n.styleStandard,
          'No Spacing' => l10n.styleNoSpacing,
          _ => style,
        },
      };

  /// Os estilos do menu: o texto, os títulos, a cena e os outros do livro.
  List<String> _offered(AppLocalizations l10n, String now) {
    final first = [
      _body,
      'Heading 1',
      'Heading 2',
      'Heading 3',
      if (widget.offered.contains(sceneStyleName)) sceneStyleName,
    ];
    final rest =
        {...widget.offered, now}.where((s) => !first.contains(s)).toList()
          ..sort(
            (a, b) => _styleName(
              l10n,
              a,
            ).toLowerCase().compareTo(_styleName(l10n, b).toLowerCase()),
          );
    return [...first, ...rest];
  }

  Widget _tools(BuildContext context, AppLocalizations l10n) {
    final f = _field!;
    final now = _items[_active!].para.style;
    final typeset = _typeset(context);
    final plain = Theme.of(context).textTheme.bodyLarge!;

    /// O nome do estilo com a letra dele, num tamanho que cabe no menu.
    TextStyle look(String s) {
      final l = widget.styles[s];
      if (typeset == null || l == null) return plain;
      final t = typeset.styleOf(l);
      return t.copyWith(fontSize: t.fontSize!.clamp(14, 22), height: 1.2);
    }

    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 52,
          child: Row(
            children: [
              const SizedBox(width: 8),
              IconButton(
                tooltip: l10n.writeBold,
                isSelected: f.isOn(bold: true),
                onPressed: () => _toggle(bold: true),
                icon: const Icon(Icons.format_bold),
              ),
              IconButton(
                tooltip: l10n.writeItalic,
                isSelected: f.isOn(bold: false),
                onPressed: () => _toggle(bold: false),
                icon: const Icon(Icons.format_italic),
              ),
              IconButton(
                tooltip: l10n.writeDash,
                onPressed: () {
                  _commit();
                  f.insertDash();
                },
                icon: const Icon(Icons.horizontal_rule),
              ),
              Flexible(
                child: PopupMenuButton<String>(
                  tooltip: l10n.writeStyle,
                  onSelected: _setStyle,
                  itemBuilder: (_) => [
                    for (final s in _offered(l10n, now))
                      CheckedPopupMenuItem(
                        value: s,
                        checked: s == now,
                        child: Text(_styleName(l10n, s), style: look(s)),
                      ),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      _styleName(l10n, now),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: l10n.writeHideKeyboard,
                onPressed: _close,
                icon: const Icon(Icons.keyboard_hide_outlined),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }
}
