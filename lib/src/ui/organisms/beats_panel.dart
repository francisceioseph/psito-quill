// O painel Batidas (Etapa 13, D-112): o plano do capítulo da tela, à
// direita, no lugar do Formatar.
//
// A lista de batidas com caixas de marcar, o campo "Nova batida" (Enter
// adiciona), arrastar para reordenar e Alt+↑/↓ pelo teclado (WCAG 2.5.7), o
// progresso, e "Neste capítulo": as notas citadas no texto, calculadas
// quando o painel abre (pela cópia da busca) e soltas quando ele fecha.
//
// O painel não guarda as batidas: elas moram no `BookNode.beats`, e cada
// mudança passa pelo BookController, que grava o `livro.json` e sobe a
// `revision` (a chave do memo, D-037). O texto do "Nova batida" é do campo:
// digitar não avisa ninguém.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../book/beats.dart';
import '../../book/book.dart';
import '../../book/book_controller.dart';
import '../../book/notes.dart';
import '../atoms/w_button.dart';
import '../atoms/w_checkbox.dart';
import '../atoms/w_chip.dart';
import '../atoms/w_label.dart';
import '../atoms/w_text_field.dart';
import '../molecules/side_panel.dart';
import '../tokens/tokens.dart';

class BeatsPanel extends StatefulWidget {
  const BeatsPanel({
    super.key,
    required this.books,
    required this.chapterId,
    required this.closeLabel,
    required this.onClose,
    this.mentions,
    this.onOpenNote,
    this.onRemoved,
  });

  final BookController books;

  /// O capítulo (ou rascunho) da tela; null fora do livro.
  final String? chapterId;
  final String closeLabel;
  final VoidCallback onClose;

  /// "Neste capítulo": pedido uma vez, quando o painel abre ou o capítulo
  /// muda. null: sem a seção.
  final Future<List<BookNote>> Function()? mentions;

  /// Uma nota de "Neste capítulo" ou de um `[[Nome]]` numa batida.
  final void Function(BookNote note)? onOpenNote;

  /// Uma batida saiu: quem mostra o aviso com "Desfazer" (a barra de aviso).
  final void Function(VoidCallback undo)? onRemoved;

  @override
  State<BeatsPanel> createState() => _BeatsPanelState();
}

class _BeatsPanelState extends State<BeatsPanel> {
  final _newBeat = TextEditingController();
  final _newFocus = FocusNode(debugLabel: 'nova batida');

  /// A batida em edição (o texto vai num campo no lugar da caixa).
  Beat? _editing;
  final _edit = TextEditingController();

  /// As notas citadas no capítulo: só enquanto o painel está aberto.
  List<BookNote>? _mentioned;
  int _mentionsAsk = 0;

  @override
  void initState() {
    super.initState();
    _askMentions();
  }

  @override
  void didUpdateWidget(BeatsPanel old) {
    super.didUpdateWidget(old);
    if (old.chapterId != widget.chapterId) {
      _editing = null;
      _askMentions();
    }
  }

  void _askMentions() {
    final ask = widget.mentions;
    _mentioned = null;
    if (ask == null || widget.chapterId == null) return;
    // A última pergunta vale: trocar de capítulo no meio descarta a velha.
    final mine = ++_mentionsAsk;
    unawaited(
      ask().then((list) {
        if (!mounted || mine != _mentionsAsk) return;
        setState(() => _mentioned = list);
      }),
    );
  }

  @override
  void dispose() {
    _newBeat.dispose();
    _newFocus.dispose();
    _edit.dispose();
    super.dispose();
  }

  BookNode? get _chapter {
    final id = widget.chapterId;
    return id == null ? null : widget.books.book?.findAny(id);
  }

  void _add() {
    final id = widget.chapterId;
    if (id == null) return;
    if (widget.books.addBeat(id, _newBeat.text)) _newBeat.clear();
    _newFocus.requestFocus();
  }

  void _remove(int i) {
    final undo = widget.books.removeBeat(widget.chapterId!, i);
    if (undo != null) widget.onRemoved?.call(undo);
  }

  void _startEdit(Beat b) {
    _edit.text = b.text;
    setState(() => _editing = b);
  }

  void _endEdit(int i, {required bool keep}) {
    if (keep) widget.books.editBeat(widget.chapterId!, i, _edit.text);
    setState(() => _editing = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final chapter = _chapter;
    return SidePanel(
      title: l10n.beatsTitle,
      closeLabel: widget.closeLabel,
      onClose: widget.onClose,
      child: chapter == null || chapter.isPart
          ? WLabel(l10n.beatsNoChapter, tone: WLabelTone.muted)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(l10n, t, chapter),
                SizedBox(height: t.space.sm),
                Expanded(child: _list(l10n, t, chapter)),
                SizedBox(height: t.space.sm),
                WTextField(
                  label: l10n.beatsNew,
                  hint: l10n.beatsNewHint,
                  controller: _newBeat,
                  focusNode: _newFocus,
                  onSubmitted: (_) => _add(),
                ),
                if (widget.mentions != null) _inThisChapter(l10n, t),
              ],
            ),
    );
  }

  Widget _header(AppLocalizations l10n, QuillTokens t, BookNode chapter) {
    final p = beatProgress(chapter);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: WLabel(chapter.title, role: WLabelRole.meta, maxLines: 1),
            ),
            if (p != null)
              WLabel(
                l10n.beatsProgress(p.done, p.total),
                role: WLabelRole.meta,
              ),
          ],
        ),
        if (p != null) ...[
          SizedBox(height: t.space.xs),
          _ProgressBar(value: p.done / p.total),
        ],
      ],
    );
  }

  Widget _list(AppLocalizations l10n, QuillTokens t, BookNode chapter) {
    if (chapter.beats.isEmpty) {
      return WLabel(l10n.beatsEmpty, tone: WLabelTone.muted);
    }
    final id = chapter.id;
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      itemCount: chapter.beats.length,
      // O índice já vem sem o item tirado; o `moveBeat` conta antes de
      // tirar (como o soltar do Roteiro).
      onReorderItem: (from, to) =>
          widget.books.moveBeat(id, from, id, to > from ? to + 1 : to),
      itemBuilder: (context, i) {
        final b = chapter.beats[i];
        return _BeatRow(
          key: ObjectKey(b),
          index: i,
          beat: b,
          editing: identical(_editing, b),
          editController: _edit,
          notes: widget.books.book?.notes ?? const [],
          onToggle: () => widget.books.toggleBeat(id, i),
          onEdit: () => _startEdit(b),
          onEndEdit: (keep) => _endEdit(i, keep: keep),
          onRemove: () => _remove(i),
          onNudge: (up) => widget.books.nudgeBeat(id, i, up: up),
          onOpenNote: widget.onOpenNote,
        );
      },
    );
  }

  Widget _inThisChapter(AppLocalizations l10n, QuillTokens t) {
    final list = _mentioned;
    return Padding(
      padding: EdgeInsets.only(top: t.space.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: WLabel(l10n.beatsInThisChapter, role: WLabelRole.group),
          ),
          SizedBox(height: t.space.xs),
          if (list == null)
            WLabel(l10n.beatsInThisChapterWait, role: WLabelRole.meta)
          else if (list.isEmpty)
            WLabel(l10n.beatsInThisChapterNone, role: WLabelRole.meta)
          else
            Wrap(
              spacing: t.space.sm,
              runSpacing: t.space.xs,
              children: [
                for (final n in list)
                  WChip(
                    label: n.name,
                    onPressed: widget.onOpenNote == null
                        ? null
                        : () => widget.onOpenNote!(n),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Uma batida: a caixa de marcar (o nome dela é o texto), a alça de
/// arrastar, editar e remover; Alt+↑/↓ move com o foco em qualquer parte da
/// linha. A chave é a batida (ObjectKey): mover leva o foco junto.
class _BeatRow extends StatelessWidget {
  const _BeatRow({
    super.key,
    required this.index,
    required this.beat,
    required this.editing,
    required this.editController,
    required this.notes,
    required this.onToggle,
    required this.onEdit,
    required this.onEndEdit,
    required this.onRemove,
    required this.onNudge,
    this.onOpenNote,
  });

  final int index;
  final Beat beat;
  final bool editing;
  final TextEditingController editController;
  final List<BookNote> notes;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final ValueChanged<bool> onEndEdit;
  final VoidCallback onRemove;
  final ValueChanged<bool> onNudge;
  final void Function(BookNote note)? onOpenNote;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final links = [for (final name in noteLinks(beat.text)) ?_noteNamed(name)];
    final Widget body = editing
        ? CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): () =>
                  onEndEdit(false),
            },
            child: WTextField(
              label: l10n.beatsEdit,
              controller: editController,
              autofocus: true,
              onSubmitted: (_) => onEndEdit(true),
            ),
          )
        : WCheckbox(
            value: beat.done,
            label: beat.text,
            onChanged: (_) => onToggle(),
          );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowUp, alt: true): () =>
            onNudge(true),
        const SingleActivator(LogicalKeyboardKey.arrowDown, alt: true): () =>
            onNudge(false),
        const SingleActivator(LogicalKeyboardKey.f2): onEdit,
        const SingleActivator(LogicalKeyboardKey.delete): onRemove,
      },
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: t.space.xs / 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReorderableDragStartListener(
              index: index,
              child: MouseRegion(
                cursor: SystemMouseCursors.grab,
                child: Padding(
                  padding: EdgeInsets.all(t.space.xs),
                  // A alternativa pelo teclado é o Alt+↑/↓: a alça é só
                  // para o mouse.
                  child: ExcludeSemantics(
                    child: Icon(
                      Symbols.drag_indicator_rounded,
                      size: t.density.icon,
                      color: t.colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  body,
                  if (links.isNotEmpty && !editing)
                    Wrap(
                      spacing: t.space.xs,
                      children: [
                        for (final n in links)
                          WButton(
                            icon: Symbols.link_rounded,
                            label: n.name,
                            showLabel: true,
                            flat: true,
                            onPressed: onOpenNote == null
                                ? null
                                : () => onOpenNote!(n),
                          ),
                      ],
                    ),
                ],
              ),
            ),
            if (!editing) ...[
              WButton(
                icon: Symbols.edit_rounded,
                label: l10n.beatsEditOf(beat.text),
                tooltip: l10n.beatsEdit,
                onPressed: onEdit,
              ),
              WButton(
                icon: Symbols.delete_outline_rounded,
                label: l10n.beatsRemoveOf(beat.text),
                tooltip: l10n.beatsRemove,
                onPressed: onRemove,
              ),
            ],
          ],
        ),
      ),
    );
  }

  BookNote? _noteNamed(String name) {
    final key = foldName(name);
    for (final n in notes) {
      if (n.names.any((x) => foldName(x) == key)) return n;
    }
    return null;
  }
}

/// A barra do progresso, nas cores dos tokens.
class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final c = QuillTokens.of(context).colors;
    return ExcludeSemantics(
      child: SizedBox(
        height: 4,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: Stack(
            children: [
              Positioned.fill(child: ColoredBox(color: c.surfaceHighest)),
              FractionallySizedBox(
                widthFactor: value.clamp(0, 1),
                child: ColoredBox(color: c.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
