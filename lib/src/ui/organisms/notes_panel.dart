// O painel Notas (D-082, revisto pelo D-114): a lista das notas do livro,
// agrupada pelo tipo. Cada nota é um documento (um ODT em `notas/`): o
// clique a abre numa aba, e a Ficha (`note_sheet_panel.dart`) aparece ao
// lado. A ficha (o nome, o tipo e os apelidos) fica no `livro.json`.
//
// A busca é pelo nome e pelos apelidos na hora, e pelo texto dos ODT num
// isolate (`NoteSearchRunner`: uma busca de cada vez, e a última pergunta
// vale). Nada fica guardado com o painel fechado: o resultado da busca vive
// no estado do painel.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../book/book.dart';
import '../../book/book_controller.dart';
import '../../book/notes.dart';
import '../atoms/w_button.dart';
import '../atoms/w_chip.dart';
import '../atoms/w_label.dart';
import '../atoms/w_text_field.dart';
import '../molecules/side_panel.dart';
import '../molecules/w_list_row.dart';
import '../tokens/tokens.dart';

String noteKindLabel(AppLocalizations l10n, NoteKind k) => switch (k) {
  NoteKind.character => l10n.noteKindCharacter,
  NoteKind.place => l10n.noteKindPlace,
  NoteKind.faction => l10n.noteKindFaction,
  NoteKind.term => l10n.noteKindTerm,
  NoteKind.timeline => l10n.noteKindTimeline,
};

/// O plural, para os filtros e os grupos ("Personagens").
String noteKindPlural(AppLocalizations l10n, NoteKind k) => switch (k) {
  NoteKind.character => l10n.noteKindCharacters,
  NoteKind.place => l10n.noteKindPlaces,
  NoteKind.faction => l10n.noteKindFactions,
  NoteKind.term => l10n.noteKindTerms,
  NoteKind.timeline => l10n.noteKindTimeline,
};

IconData noteKindIcon(NoteKind k) => switch (k) {
  NoteKind.character => Symbols.person_rounded,
  NoteKind.place => Symbols.location_on_rounded,
  NoteKind.faction => Symbols.groups_rounded,
  NoteKind.term => Symbols.menu_book_rounded,
  NoteKind.timeline => Symbols.timeline_rounded,
};

class NotesPanel extends StatefulWidget {
  const NotesPanel({
    super.key,
    required this.books,
    required this.search,
    required this.onOpen,
    required this.onNew,
    required this.onClose,
    required this.closeLabel,
  });

  final BookController books;

  /// A busca pelo texto dos ODT (o `Workspace.searchNotes`).
  final Future<List<String>> Function(String query) search;
  final ValueChanged<BookNote> onOpen;

  /// Uma nota nova com o nome e o tipo.
  final void Function(String name, NoteKind kind) onNew;
  final VoidCallback onClose;
  final String closeLabel;

  @override
  State<NotesPanel> createState() => NotesPanelState();
}

class NotesPanelState extends State<NotesPanel> {
  final _query = TextEditingController();
  late final _runner = NoteSearchRunner(widget.search);
  NoteKind? _filter;

  /// Os ids que a busca pelo texto achou; null sem busca (ou esperando).
  Set<String>? _found;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _changed(String q) {
    _debounce?.cancel();
    if (q.trim().isEmpty) {
      setState(() => _found = null);
      return;
    }
    // Pelo nome e pelos apelidos já mostra; o texto vem depois da pausa.
    setState(() {});
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      final r = await _runner.run(q);
      if (!mounted || r == null || q != _query.text) return;
      setState(() => _found = r.toSet());
    });
  }

  /// Uma nota nova: com o nome da busca, ou "Nova nota", e o tipo do filtro.
  void newNote() {
    final l10n = AppLocalizations.of(context);
    final q = _query.text.trim();
    widget.onNew(
      q.isEmpty ? l10n.noteNewName : q,
      _filter ?? NoteKind.character,
    );
  }

  bool _matches(BookNote n) {
    if (_filter != null && n.kind != _filter) return false;
    final q = foldName(_query.text);
    if (q.isEmpty) return true;
    return n.names.any((x) => foldName(x).contains(q)) ||
        (_found?.contains(n.id) ?? false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final notes = [...?widget.books.book?.notes.where(_matches)]
      ..sort((a, b) => foldName(a.name).compareTo(foldName(b.name)));
    final rows = <Widget>[
      for (final kind in NoteKind.values)
        if (notes.any((n) => n.kind == kind)) ...[
          Padding(
            padding: EdgeInsets.only(top: t.space.sm, bottom: t.space.xs),
            child: Semantics(
              header: true,
              child: WLabel(noteKindPlural(l10n, kind), role: WLabelRole.group),
            ),
          ),
          for (final n in notes.where((n) => n.kind == kind))
            _NoteRow(note: n, onOpen: () => widget.onOpen(n)),
        ],
    ];
    return SidePanel(
      title: l10n.notesTitle,
      closeLabel: widget.closeLabel,
      onClose: widget.onClose,
      side: AxisDirection.left,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: WTextField(
                  label: l10n.notesSearch,
                  hint: l10n.notesSearch,
                  controller: _query,
                  onChanged: _changed,
                ),
              ),
              WButton(
                icon: Symbols.note_stack_add_rounded,
                label: l10n.commandNewNote,
                onPressed: newNote,
              ),
            ],
          ),
          SizedBox(height: t.space.sm),
          Wrap(
            spacing: t.space.xs,
            runSpacing: t.space.xs,
            children: [
              for (final k in NoteKind.values)
                WChip(
                  label: noteKindPlural(l10n, k),
                  icon: noteKindIcon(k),
                  selected: _filter == k,
                  onPressed: () =>
                      setState(() => _filter = _filter == k ? null : k),
                ),
            ],
          ),
          SizedBox(height: t.space.sm),
          Expanded(
            child: rows.isEmpty
                ? WLabel(
                    _query.text.trim().isEmpty && _filter == null
                        ? l10n.notesEmpty
                        : l10n.notesNoMatch,
                    tone: WLabelTone.muted,
                    maxLines: 3,
                  )
                : ListView(children: rows),
          ),
        ],
      ),
    );
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow({required this.note, required this.onOpen});

  final BookNote note;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final aliases = note.aliases.join(', ');
    return WListRow(
      semanticLabel:
          '${note.name}, ${noteKindLabel(l10n, note.kind)}'
          '${aliases.isEmpty ? '' : ', $aliases'}',
      onPressed: onOpen,
      padding: EdgeInsets.symmetric(
        horizontal: t.space.sm,
        vertical: t.space.xs,
      ),
      child: Row(
        children: [
          Icon(
            noteKindIcon(note.kind),
            size: 18,
            color: t.colors.onSurfaceVariant,
          ),
          SizedBox(width: t.space.sm),
          Expanded(child: WLabel(note.name, maxLines: 1)),
          if (aliases.isNotEmpty)
            Flexible(
              child: WLabel(aliases, role: WLabelRole.meta, maxLines: 1),
            ),
        ],
      ),
    );
  }
}
