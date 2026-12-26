// Escrever num capítulo, numa nota ou num rascunho (D-133): os parágrafos em
// lista, e o que se toca vira um campo no lugar. Enter divide, apagar no
// começo junta. Um parágrafo travado (uma nota, um link, uma tabela) se lê e
// não muda: quem o entende inteiro é o computador.
//
// Só o campo aberto existe; os outros são texto. Cada mudança vai ao diário
// (`pending.dart`) numa pausa curta, e ao sair.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:psito_quill_book/chapter_text.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/odf_text.dart' show sceneStyleName;
import 'package:psito_quill_book/overlay.dart';
import 'package:psito_quill_book/paragraphs.dart';

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';
import '../theme.dart';
import 'block_view.dart';
import 'runs_controller.dart';

/// O corpo do texto, para quem não diz o estilo.
const bodyStyle = 'Text body';

class _Item {
  _Item(this.origin, this.para);
  final int? origin;
  Para para;
  final key = GlobalKey();
}

class WriterPage extends StatefulWidget {
  const WriterPage({
    super.key,
    required this.library,
    required this.dir,
    required this.id,
    required this.title,
    required this.edit,
    this.start = 0,
    this.hasScenes = false,
  });
  final Library library;
  final String dir, id, title;

  /// O texto de agora, com a base de onde partiu.
  final TextEdit edit;

  /// O parágrafo em que se começa.
  final int start;

  /// O livro tem o estilo das cenas.
  final bool hasScenes;

  @override
  State<WriterPage> createState() => _WriterPageState();
}

class _WriterPageState extends State<WriterPage> {
  late final _items = [
    for (final e in widget.edit.now) _Item(e.origin, e.para),
  ];

  /// O estilo do texto corrido deste documento: o editável mais usado.
  late final _body = _mostUsed();

  /// O item do campo aberto.
  int? _active;
  RunsController? _field;

  /// Um por campo: o mesmo nó passado de um campo a outro já tem o foco, e o
  /// teclado não se liga ao novo.
  FocusNode? _focus;
  final _center = GlobalKey();
  late int _start = _items.isEmpty
      ? 0
      : widget.start.clamp(0, _items.length - 1);
  Timer? _save;
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    widget.library.writerOpened();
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
    _life.dispose();
    _field?.dispose();
    _focus?.dispose();
    widget.library.writerClosed();
    super.dispose();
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
    _take();
    final before = widget.library.pending.failed;
    widget.library.pending.putText(
      nameOf(widget.dir),
      widget.id,
      TextEdit(widget.edit.base, [
        for (final i in _items) (origin: i.origin, para: i.para),
      ]),
    );
    if (before != widget.library.pending.failed && mounted) setState(() {});
  }

  /// O que está no campo volta ao parágrafo dele.
  void _take() {
    final i = _active, f = _field;
    if (i == null || f == null) return;
    _items[i].para = Para(_items[i].para.style, f.runs);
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
    _take();
    _drop();
    _active = i;
    _field = RunsController(_items[i].para.runs, offset: offset)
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
    final f = _field!;
    if (f.version == _last) {
      setState(() {}); // o cursor andou: os botões
      return;
    }
    _last = f.version;
    _changed();
    setState(() {});
  }

  void _close() {
    _take();
    setState(_drop);
  }

  /// O campo pediu uma quebra: o que está depois vira parágrafos novos.
  void _split(List<List<ParaRun>> parts) {
    final i = _active!;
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
      _open(at, parts.length > 2 ? _items[at].para.text.length : 0);
    });
    _changed();
  }

  /// Apagar no começo do parágrafo: junta com o de cima.
  bool _joinUp() {
    final i = _active!;
    if (i == 0) return false;
    final above = _items[i - 1];
    _take();
    final mine = _items[i].para;
    if (above.para.locked && mine.text.isNotEmpty) return false;
    setState(() {
      _drop();
      _items.removeAt(i);
      if (i <= _start && _start > 0) _start--;
      if (above.para.locked) return;
      final at = above.para.text.length;
      above.para = Para(above.para.style, [...above.para.runs, ...mine.runs]);
      _open(i - 1, at);
    });
    _changed();
    return true;
  }

  void _setStyle(String style) {
    final i = _active;
    if (i == null) return;
    _take();
    setState(() => _items[i].para = Para(style, _items[i].para.runs));
    _changed();
  }

  void _append() => setState(() {
    _items.add(_Item(null, Para(_body, const [])));
    _open(_items.length - 1, 0);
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
          title: Text(widget.title),
          actions: [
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
            Expanded(child: _list(context, l10n)),
            if (_field != null) _tools(context, l10n),
          ],
        ),
      ),
    );
  }

  Widget _list(BuildContext context, AppLocalizations l10n) {
    final style = readingStyle(
      Theme.of(context).colorScheme,
      widget.library.textStep,
    );
    Widget item(int i) => KeyedSubtree(
      key: _items[i].key,
      child: _paragraph(context, l10n, i, style),
    );
    // Abre no parágrafo de antes, sem medir o que vem acima.
    return CustomScrollView(
      key: const Key('escrita'),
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
  ) {
    final p = _items[i].para;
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
                  style: style.copyWith(color: colors.onSurfaceVariant),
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
    final look = blockOfStyle(p.style);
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
                : TextAlign.start,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            textCapitalization: TextCapitalization.sentences,
            style: BlockView.styleOf(look, style),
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
                      block: look.withRuns([
                        for (final r in p.runs)
                          TextRun(r.text, bold: r.bold, italic: r.italic),
                      ]),
                      style: style,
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
        null => style,
      };

  Widget _tools(BuildContext context, AppLocalizations l10n) {
    final f = _field!;
    final now = _items[_active!].para.style;
    final styles = {
      _body,
      'Heading 1',
      'Heading 2',
      'Heading 3',
      if (widget.hasScenes) sceneStyleName,
      now,
    };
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
                onPressed: () => f.toggle(bold: true),
                icon: const Icon(Icons.format_bold),
              ),
              IconButton(
                tooltip: l10n.writeItalic,
                isSelected: f.isOn(bold: false),
                onPressed: () => f.toggle(bold: false),
                icon: const Icon(Icons.format_italic),
              ),
              PopupMenuButton<String>(
                tooltip: l10n.writeStyle,
                onSelected: _setStyle,
                itemBuilder: (_) => [
                  for (final s in styles)
                    CheckedPopupMenuItem(
                      value: s,
                      checked: s == now,
                      child: Text(_styleName(l10n, s)),
                    ),
                ],
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(_styleName(l10n, now)),
                ),
              ),
              const Spacer(),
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
