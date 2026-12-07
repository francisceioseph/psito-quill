// A Ficha de uma nota (Etapa 13, D-114): à direita, com a nota na tela.
//
// O nome, o tipo e os apelidos ficam no `livro.json` (o corpo é o ODT na
// aba). Mudar o nome muda o título da aba e a lista, e não o arquivo
// (D-082). Embaixo, as ligações (`note_links_section.dart`): "Aparece em" e
// "Citada por"; e, numa linha do tempo, os eventos (os itens de lista do
// texto, "quando: o quê").
//
// Os campos gravam ao sair deles ou no Enter, nunca a cada tecla: o
// `livro.json` e a `revision` do livro mudam uma vez por edição.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../book/book.dart';
import '../../book/book_controller.dart';
import '../../book/notes.dart';
import '../atoms/w_button.dart';
import '../atoms/w_dropdown.dart';
import '../atoms/w_label.dart';
import '../atoms/w_text_field.dart';
import '../molecules/side_panel.dart';
import '../tokens/tokens.dart';
import 'note_links_section.dart';
import 'notes_panel.dart' show noteKindIcon, noteKindLabel;

class NoteSheetPanel extends StatefulWidget {
  const NoteSheetPanel({
    super.key,
    required this.books,
    required this.noteId,
    required this.closeLabel,
    required this.onClose,
    required this.links,
    this.timeline,
    this.onDelete,
  });

  final BookController books;
  final String noteId;
  final String closeLabel;
  final VoidCallback onClose;

  /// "Aparece em" e "Citada por".
  final NoteLinks links;

  /// Os eventos da linha do tempo, do texto da aba (a cópia da busca).
  final Future<List<TimelineEvent>> Function()? timeline;

  /// "Mandar a nota para a lixeira".
  final VoidCallback? onDelete;

  @override
  State<NoteSheetPanel> createState() => _NoteSheetPanelState();
}

class _NoteSheetPanelState extends State<NoteSheetPanel> {
  final _name = TextEditingController();
  final _aliases = TextEditingController();
  final _nameFocus = FocusNode(debugLabel: 'nome da nota');
  final _aliasesFocus = FocusNode(debugLabel: 'apelidos da nota');
  List<TimelineEvent>? _events;

  BookNote? get _note => widget.books.noteById(widget.noteId);

  @override
  void initState() {
    super.initState();
    _load();
    _nameFocus.addListener(() {
      if (!_nameFocus.hasFocus) _saveName();
    });
    _aliasesFocus.addListener(() {
      if (!_aliasesFocus.hasFocus) _saveAliases();
    });
  }

  @override
  void didUpdateWidget(NoteSheetPanel old) {
    super.didUpdateWidget(old);
    if (old.noteId != widget.noteId) _load();
  }

  void _load() {
    final n = _note;
    _name.text = n?.name ?? '';
    _aliases.text = n?.aliases.join(', ') ?? '';
    _events = null;
    final timeline = widget.timeline;
    if (n?.kind == NoteKind.timeline && timeline != null) {
      final id = widget.noteId;
      timeline().then((e) {
        if (mounted && id == widget.noteId) setState(() => _events = e);
      });
    }
  }

  void _saveName() => widget.books.renameNote(widget.noteId, _name.text);

  void _saveAliases() =>
      widget.books.setNoteAliases(widget.noteId, splitAliases(_aliases.text));

  @override
  void dispose() {
    _name.dispose();
    _aliases.dispose();
    _nameFocus.dispose();
    _aliasesFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final note = _note;
    return SidePanel(
      title: l10n.noteSheetTitle,
      closeLabel: widget.closeLabel,
      onClose: widget.onClose,
      child: note == null
          ? WLabel(l10n.noteSheetNone, tone: WLabelTone.muted)
          : ListView(
              children: [
                WLabel(l10n.noteName, role: WLabelRole.group),
                SizedBox(height: t.space.xs),
                WTextField(
                  label: l10n.noteName,
                  controller: _name,
                  focusNode: _nameFocus,
                  onSubmitted: (_) => _saveName(),
                ),
                SizedBox(height: t.space.md),
                WLabel(l10n.noteKind, role: WLabelRole.group),
                SizedBox(height: t.space.xs),
                WDropdown<NoteKind>(
                  label: l10n.noteKind,
                  text: noteKindLabel(l10n, note.kind),
                  width: 240,
                  items: [
                    for (final k in NoteKind.values)
                      WDropdownItem(k, noteKindLabel(l10n, k)),
                  ],
                  onSelected: (k) {
                    widget.books.setNoteKind(note.id, k);
                    _load();
                  },
                ),
                SizedBox(height: t.space.md),
                WLabel(l10n.noteAliases, role: WLabelRole.group),
                SizedBox(height: t.space.xs),
                WTextField(
                  label: l10n.noteAliases,
                  hint: l10n.noteAliasesHint,
                  controller: _aliases,
                  focusNode: _aliasesFocus,
                  onSubmitted: (_) => _saveAliases(),
                ),
                if (note.kind == NoteKind.timeline) ...[
                  SizedBox(height: t.space.md),
                  _Timeline(events: _events),
                ],
                NoteLinksSection(key: ValueKey(note.id), links: widget.links),
                if (widget.onDelete != null) ...[
                  SizedBox(height: t.space.lg),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: WTextButton(
                      label: l10n.noteDelete,
                      icon: Symbols.delete_outline_rounded,
                      onPressed: widget.onDelete,
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.events});

  final List<TimelineEvent>? events;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final list = events;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              noteKindIcon(NoteKind.timeline),
              size: 18,
              color: t.colors.onSurfaceVariant,
            ),
            SizedBox(width: t.space.sm),
            Semantics(
              header: true,
              child: WLabel(l10n.noteKindTimeline, role: WLabelRole.group),
            ),
          ],
        ),
        SizedBox(height: t.space.xs),
        if (list == null)
          WLabel(l10n.beatsInThisChapterWait, role: WLabelRole.meta)
        else if (list.isEmpty)
          WLabel(l10n.noteTimelineEmptyOdt, role: WLabelRole.meta, maxLines: 3)
        else
          for (final e in list)
            Padding(
              padding: EdgeInsets.only(bottom: t.space.xs),
              child: Semantics(
                label: '${e.when}: ${e.text}',
                child: ExcludeSemantics(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 96,
                        child: WLabel(e.when, role: WLabelRole.group),
                      ),
                      Expanded(child: WLabel(e.text, maxLines: 3)),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }
}
