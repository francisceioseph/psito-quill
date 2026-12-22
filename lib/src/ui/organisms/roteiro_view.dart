// O Roteiro (Etapa 13, D-112): as batidas do livro inteiro, uma coluna por
// capítulo, agrupadas pela parte, no lugar da página (como a cortiça, D-084).
//
// O filtro por texto e "Todas" ou "Por fazer" escondem as batidas que não
// passam, e as colunas que ficam vazias somem (`roteiroColumns`, puro).
// Arrastar uma batida para outra coluna a move, na posição solta; pelo
// teclado, cada batida tem "Mover para o capítulo…" (o menu, a tecla Menu ou
// Shift+F10) e Alt+↑/↓ na coluna (WCAG 2.5.7).
//
// Nada fica guardado além do filtro: as batidas são as do `livro.json`, e
// mexer passa pelo BookController (grava e sobe a `revision`). As colunas
// montam só as que se veem (`ListView.builder` horizontal).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../book/beats.dart';
import '../../book/book.dart';
import '../../book/book_controller.dart';
import '../atoms/w_button.dart';
import '../atoms/w_checkbox.dart';
import '../atoms/w_label.dart';
import '../atoms/w_segmented.dart';
import '../atoms/w_text_field.dart';
import '../molecules/w_dialog.dart';
import '../molecules/w_list_row.dart';
import '../tokens/tokens.dart';

/// O que se arrasta: a batida [index] do capítulo [chapterId].
typedef BeatDrag = ({String chapterId, int index});

class RoteiroView extends StatefulWidget {
  const RoteiroView({
    super.key,
    required this.books,
    required this.onClose,
    this.onOpenChapter,
    this.currentId,
  });

  /// O capítulo da tela: o Roteiro abre nele, e a coluna dele tem fundo.
  final String? currentId;

  final BookController books;
  final VoidCallback onClose;

  /// O duplo clique no título de uma coluna abre o capítulo.
  final void Function(BookNode chapter)? onOpenChapter;

  @override
  State<RoteiroView> createState() => _RoteiroViewState();
}

class _RoteiroViewState extends State<RoteiroView> {
  final _filter = TextEditingController();
  final _scroll = ScrollController();
  bool _onlyPending = false;

  static const _columnWidth = 260.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final book = widget.books.book;
      if (!mounted || book == null || !_scroll.hasClients) return;
      final i = roteiroColumns(book)
          .indexWhere((c) => c.chapter.id == widget.currentId);
      if (i <= 0) return;
      // O capítulo anterior fica à vista, para a história seguir dele.
      _scroll.jumpTo(
        ((i - 1) * _columnWidth).clamp(0, _scroll.position.maxScrollExtent),
      );
    });
    // O filtro refaz só o Roteiro, não a página.
    _filter.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _filter.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// "Mover para o capítulo…": a janela com os capítulos; a batida vai para
  /// o fim do escolhido.
  Future<void> _moveTo(BookNode from, int index) async {
    final l10n = AppLocalizations.of(context);
    final book = widget.books.book;
    if (book == null) return;
    final target = await showWDialog<BookNode>(
      context,
      builder: (context) => WDialog(
        title: l10n.roteiroMoveTitle,
        width: 360,
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360),
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final c in book.chapters)
                if (c.id != from.id)
                  WListRow(
                    semanticLabel: c.title,
                    onPressed: () => Navigator.of(context).pop(c),
                    child: WLabel(c.title, maxLines: 1),
                  ),
            ],
          ),
        ),
        actions: [
          WDialogAction(l10n.dialogCancel, () => Navigator.of(context).pop()),
        ],
      ),
    );
    if (target == null || !mounted) return;
    widget.books.moveBeat(from.id, index, target.id, target.beats.length);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.escape) {
      widget.onClose();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final book = widget.books.book;
    if (book == null) return const SizedBox.shrink();
    final columns = roteiroColumns(
      book,
      filter: _filter.text,
      onlyPending: _onlyPending,
    );
    final header = Padding(
      padding: EdgeInsets.fromLTRB(
        t.space.xl,
        t.space.lg,
        t.space.xl,
        t.space.md,
      ),
      child: Wrap(
        spacing: t.space.md,
        runSpacing: t.space.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Semantics(
            header: true,
            child: WLabel(l10n.roteiroTitle(book.title), heading: true),
          ),
          WTextField(
            label: l10n.roteiroFilter,
            hint: l10n.roteiroFilter,
            controller: _filter,
            width: 220,
          ),
          WSegmented<bool>(
            label: l10n.roteiroShow,
            segments: [
              WSegment(false, l10n.roteiroAll),
              WSegment(true, l10n.roteiroPending),
            ],
            selected: _onlyPending,
            onChanged: (v) => setState(() => _onlyPending = v),
          ),
          WTextButton(
            label: l10n.corkBack,
            icon: Symbols.description_rounded,
            onPressed: widget.onClose,
          ),
        ],
      ),
    );
    return Focus(
      onKeyEvent: _onKey,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: l10n.commandRoteiro,
        child: ColoredBox(
          color: t.colors.surfaceContainerLow,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              Expanded(
                child: columns.isEmpty
                    ? Center(
                        child: WLabel(
                          l10n.roteiroEmpty,
                          tone: WLabelTone.muted,
                        ),
                      )
                    : ListView.builder(
                        controller: _scroll,
                        scrollDirection: Axis.horizontal,
                        padding: EdgeInsets.symmetric(horizontal: t.space.xl),
                        itemCount: columns.length,
                        itemBuilder: (context, i) => _column(
                          context,
                          columns[i],
                          // O nome da parte sobre a primeira coluna dela.
                          showPart:
                              columns[i].part != null &&
                              (i == 0 ||
                                  columns[i - 1].part != columns[i].part),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _column(
    BuildContext context,
    RoteiroColumn col, {
    required bool showPart,
  }) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final c = t.colors;
    final chapter = col.chapter;
    final progress = beatCountLabel(chapter);
    return SizedBox(
      width: _columnWidth,
      child: Padding(
        padding: EdgeInsets.only(right: t.space.md, bottom: t.space.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 20,
              child: showPart
                  ? WLabel(col.part!.title, role: WLabelRole.group, maxLines: 1)
                  : null,
            ),
            GestureDetector(
              onDoubleTap: widget.onOpenChapter == null
                  ? null
                  : () => widget.onOpenChapter!(chapter),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: WLabel(chapter.title, heading: true, maxLines: 2),
                    ),
                  ),
                  if (progress != null) WLabel(progress, role: WLabelRole.meta),
                ],
              ),
            ),
            SizedBox(height: t.space.sm),
            Expanded(
              child: DragTarget<BeatDrag>(
                // Solto na coluna, fora de um cartão: no fim.
                onAcceptWithDetails: (d) => widget.books.moveBeat(
                  d.data.chapterId,
                  d.data.index,
                  chapter.id,
                  chapter.beats.length,
                ),
                builder: (context, hover, _) => Container(
                  decoration: BoxDecoration(
                    color: hover.isNotEmpty
                        ? c.surfaceHigh
                        : chapter.id == widget.currentId
                        ? c.surfaceContainer
                        : null,
                    borderRadius: BorderRadius.circular(t.radius.panel),
                  ),
                  child: ListView(
                    children: [
                      for (final i in col.beats) _card(context, chapter, i),
                      if (col.beats.isEmpty)
                        Padding(
                          padding: EdgeInsets.all(t.space.md),
                          child: WLabel(
                            l10n.roteiroDropHere,
                            role: WLabelRole.meta,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context, BookNode chapter, int i) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final beat = chapter.beats[i];
    final drag = (chapterId: chapter.id, index: i);
    final card = WListRow(
      framed: true,
      readsChild: true,
      semanticLabel: beat.text,
      padding: EdgeInsets.all(t.space.sm),
      onSecondary: () => _moveTo(chapter, i),
      shortcuts: {
        const SingleActivator(LogicalKeyboardKey.f10, shift: true): () =>
            _moveTo(chapter, i),
        const SingleActivator(LogicalKeyboardKey.arrowUp, alt: true): () =>
            widget.books.nudgeBeat(chapter.id, i, up: true),
        const SingleActivator(LogicalKeyboardKey.arrowDown, alt: true): () =>
            widget.books.nudgeBeat(chapter.id, i, up: false),
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: WCheckbox(
              value: beat.done,
              label: beat.text,
              maxLines: 4,
              onChanged: (_) => widget.books.toggleBeat(chapter.id, i),
            ),
          ),
          WButton(
            icon: Symbols.drive_file_move_rounded,
            label: l10n.roteiroMoveOf(beat.text),
            tooltip: l10n.roteiroMove,
            onPressed: () => _moveTo(chapter, i),
          ),
        ],
      ),
    );
    return Padding(
      key: ObjectKey(beat),
      padding: EdgeInsets.only(bottom: t.space.sm),
      // Solto em cima de um cartão: no lugar dele.
      child: DragTarget<BeatDrag>(
        onWillAcceptWithDetails: (d) =>
            !(d.data.chapterId == chapter.id && d.data.index == i),
        onAcceptWithDetails: (d) => widget.books.moveBeat(
          d.data.chapterId,
          d.data.index,
          chapter.id,
          i,
        ),
        builder: (context, hover, _) => Draggable<BeatDrag>(
          data: drag,
          feedback: SizedBox(
            width: 240,
            child: Material(
              type: MaterialType.transparency,
              child: Opacity(opacity: 0.85, child: card),
            ),
          ),
          childWhenDragging: Opacity(opacity: 0.4, child: card),
          child: card,
        ),
      ),
    );
  }
}
