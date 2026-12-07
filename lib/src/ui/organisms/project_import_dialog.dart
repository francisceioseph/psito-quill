// "Livro › Importar um projeto…" (Etapa 13, D-115): a janela que diz o que
// cada arquivo da pasta vira, em três passos:
//   1. o que é cada arquivo (a sugestão, que quem importa troca; a versão
//      antiga pede o capítulo);
//   2. os personagens: o tipo de cada título, nos arquivos que viram notas;
//   3. conferir: a lista do que vai acontecer.
// Ela só monta o plano; quem importa é o Workspace (`importProject`).
import 'package:flutter/material.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../book/book.dart';
import '../../book/project_import.dart';
import '../atoms/w_dropdown.dart';
import '../atoms/w_label.dart';
import '../molecules/w_dialog.dart';
import '../tokens/tokens.dart';
import 'notes_panel.dart' show noteKindLabel;

String importKindLabel(AppLocalizations l10n, ImportKind k) => switch (k) {
  ImportKind.reference => l10n.importKindReference,
  ImportKind.notes => l10n.importKindNotes,
  ImportKind.beats => l10n.importKindBeats,
  ImportKind.chapters => l10n.importKindChapters,
  ImportKind.draft => l10n.importKindDraft,
  ImportKind.oldVersion => l10n.importKindOldVersion,
  ImportKind.skip => l10n.importKindSkip,
};

/// Abre a janela com os [items] (já com as sugestões) e os títulos de cada
/// arquivo de notas ([titles], pelo caminho). Devolve o plano, ou null.
Future<List<ImportItem>?> showProjectImportDialog(
  BuildContext context, {
  required Book book,
  required List<ImportItem> items,
  required Map<String, List<String>> titles,
}) => showWDialog<List<ImportItem>>(
  context,
  barrierDismissible: false,
  builder: (_) =>
      _ProjectImportDialog(book: book, items: items, titles: titles),
);

class _ProjectImportDialog extends StatefulWidget {
  const _ProjectImportDialog({
    required this.book,
    required this.items,
    required this.titles,
  });

  final Book book;
  final List<ImportItem> items;
  final Map<String, List<String>> titles;

  @override
  State<_ProjectImportDialog> createState() => _ProjectImportDialogState();
}

class _ProjectImportDialogState extends State<_ProjectImportDialog> {
  int _step = 1;

  Iterable<ImportItem> get _notes =>
      widget.items.where((i) => i.kind == ImportKind.notes);

  bool get _ready => widget.items.every(
    (i) => i.kind != ImportKind.oldVersion || i.chapterId != null,
  );

  void _next() => setState(() {
    _step = _step == 1 && _notes.isEmpty ? 3 : _step + 1;
  });

  void _back() => setState(() {
    _step = _step == 3 && _notes.isEmpty ? 1 : _step - 1;
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return WDialog(
      title: l10n.importProjectTitle(_step),
      width: 620,
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 440),
        child: switch (_step) {
          1 => _files(context),
          2 => _kinds(context),
          _ => _review(context),
        },
      ),
      actions: [
        WDialogAction(l10n.dialogCancel, () => Navigator.of(context).pop()),
        if (_step > 1) WDialogAction(l10n.importProjectBack, _back),
        if (_step < 3)
          WDialogAction(
            l10n.importProjectNext,
            _ready ? _next : null,
            kind: WDialogActionKind.primary,
          )
        else
          WDialogAction(
            l10n.importProjectRun,
            () => Navigator.of(context).pop(widget.items),
            kind: WDialogActionKind.primary,
          ),
      ],
    );
  }

  Widget _files(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final chapters = widget.book.chapters.toList();
    return ListView(
      shrinkWrap: true,
      children: [
        WLabel(l10n.importProjectStep1, role: WLabelRole.meta, maxLines: 3),
        SizedBox(height: t.space.sm),
        for (final item in widget.items)
          Padding(
            padding: EdgeInsets.only(bottom: t.space.sm),
            child: Row(
              children: [
                Expanded(child: WLabel(item.name, maxLines: 1)),
                SizedBox(width: t.space.sm),
                WDropdown<ImportKind>(
                  label: l10n.importProjectWhatOf(item.name),
                  text: importKindLabel(l10n, item.kind),
                  width: 180,
                  items: [
                    for (final k in ImportKind.values)
                      WDropdownItem(k, importKindLabel(l10n, k)),
                  ],
                  onSelected: (k) => setState(() => item.kind = k),
                ),
                if (item.kind == ImportKind.oldVersion) ...[
                  SizedBox(width: t.space.sm),
                  WDropdown<String>(
                    label: l10n.importProjectChapterOf(item.name),
                    text:
                        chapters
                            .where((c) => c.id == item.chapterId)
                            .firstOrNull
                            ?.title ??
                        l10n.importProjectPickChapter,
                    width: 180,
                    items: [
                      for (final c in chapters) WDropdownItem(c.id, c.title),
                    ],
                    onSelected: (id) => setState(() => item.chapterId = id),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _kinds(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    return ListView(
      shrinkWrap: true,
      children: [
        WLabel(l10n.importProjectStep2, role: WLabelRole.meta, maxLines: 3),
        for (final item in _notes) ...[
          Padding(
            padding: EdgeInsets.only(top: t.space.md, bottom: t.space.xs),
            child: Semantics(
              header: true,
              child: WLabel(item.name, role: WLabelRole.group),
            ),
          ),
          for (final title in widget.titles[item.path] ?? const <String>[])
            Padding(
              padding: EdgeInsets.only(bottom: t.space.xs),
              child: Row(
                children: [
                  Expanded(child: WLabel(title, maxLines: 1)),
                  WDropdown<NoteKind>(
                    label: l10n.importProjectKindOf(title),
                    text: noteKindLabel(
                      l10n,
                      item.titleKinds[title] ?? NoteKind.character,
                    ),
                    width: 180,
                    items: [
                      for (final k in NoteKind.values)
                        WDropdownItem(k, noteKindLabel(l10n, k)),
                    ],
                    onSelected: (k) =>
                        setState(() => item.titleKinds[title] = k),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _review(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final used = widget.items.where((i) => i.kind != ImportKind.skip);
    return ListView(
      shrinkWrap: true,
      children: [
        WLabel(l10n.importProjectStep3, role: WLabelRole.meta, maxLines: 4),
        SizedBox(height: t.space.sm),
        if (used.isEmpty)
          WLabel(l10n.importProjectNothing, tone: WLabelTone.muted)
        else
          for (final item in used)
            Padding(
              padding: EdgeInsets.only(bottom: t.space.xs),
              child: WLabel(
                l10n.importProjectBecomes(
                  item.name,
                  importKindLabel(l10n, item.kind),
                ),
                maxLines: 2,
              ),
            ),
      ],
    );
  }
}
