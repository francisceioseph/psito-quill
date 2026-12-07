// "Inserir › Ligação a uma nota…" (Etapa 13, D-114): a lista das notas e
// dos capítulos, com a busca; a escolha vira um link `quill:` no texto.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../book/book.dart';
import '../../book/notes.dart';
import '../atoms/w_label.dart';
import '../atoms/w_text_field.dart';
import '../molecules/w_dialog.dart';
import '../molecules/w_list_row.dart';
import '../tokens/tokens.dart';
import 'notes_panel.dart' show noteKindIcon;

/// O que a ligação aponta: o título (o texto, sem seleção) e o link.
typedef NoteLinkTarget = ({String title, String url});

Future<NoteLinkTarget?> showNoteLinkDialog(
  BuildContext context, {
  required Book book,
}) => showWDialog<NoteLinkTarget>(
  context,
  builder: (_) => _NoteLinkDialog(book: book),
);

class _NoteLinkDialog extends StatefulWidget {
  const _NoteLinkDialog({required this.book});

  final Book book;

  @override
  State<_NoteLinkDialog> createState() => _NoteLinkDialogState();
}

class _NoteLinkDialogState extends State<_NoteLinkDialog> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final q = foldName(_query.text);
    bool hit(Iterable<String> names) =>
        q.isEmpty || names.any((n) => foldName(n).contains(q));
    final targets = <({IconData icon, NoteLinkTarget target})>[
      for (final n in widget.book.notes)
        if (hit(n.names))
          (
            icon: noteKindIcon(n.kind),
            target: (title: n.name, url: quillNoteLink(n.id)),
          ),
      for (final c in widget.book.chapters)
        if (hit([c.title]))
          (
            icon: Symbols.description_rounded,
            target: (title: c.title, url: quillChapterLink(c.id)),
          ),
    ];
    return WDialog(
      title: l10n.insertNoteLinkTitle,
      width: 420,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WTextField(
            label: l10n.insertNoteLinkFilter,
            hint: l10n.insertNoteLinkFilter,
            controller: _query,
            autofocus: true,
            onChanged: (_) => setState(() {}),
          ),
          SizedBox(height: t.space.sm),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: targets.isEmpty
                ? WLabel(l10n.notesNoMatch, tone: WLabelTone.muted)
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final e in targets)
                        WListRow(
                          semanticLabel: e.target.title,
                          onPressed: () => Navigator.of(context).pop(e.target),
                          padding: EdgeInsets.all(t.space.sm),
                          child: Row(
                            children: [
                              Icon(
                                e.icon,
                                size: 18,
                                color: t.colors.onSurfaceVariant,
                              ),
                              SizedBox(width: t.space.sm),
                              Expanded(
                                child: WLabel(e.target.title, maxLines: 1),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
      actions: [
        WDialogAction(l10n.dialogCancel, () => Navigator.of(context).pop()),
      ],
    );
  }
}
