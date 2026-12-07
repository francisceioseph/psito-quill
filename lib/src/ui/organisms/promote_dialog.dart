// "Promover a capítulo" (Etapa 13, D-113): onde o rascunho entra na árvore.
// Depois de um capítulo, no fim do livro, ou no lugar de um capítulo (a
// troca: o capítulo vira rascunho). Quem promove é o Workspace.
import 'package:flutter/material.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../book/book.dart';
import '../atoms/w_dropdown.dart';
import '../atoms/w_label.dart';
import '../atoms/w_segmented.dart';
import '../atoms/w_text_field.dart';
import '../molecules/w_dialog.dart';
import '../tokens/tokens.dart';

/// Onde o rascunho entra.
enum PromoteWhere { after, end, replace }

/// A escolha: depois de [afterId], no fim (os dois null), ou no lugar de
/// [replaceId].
typedef PromoteChoice = ({String? afterId, String? replaceId});

Future<PromoteChoice?> showPromoteDialog(
  BuildContext context, {
  required Book book,
  required BookNode draft,
  String? suggestedAfter,
}) => showWDialog<PromoteChoice>(
  context,
  builder: (_) =>
      _PromoteDialog(book: book, draft: draft, suggestedAfter: suggestedAfter),
);

class _PromoteDialog extends StatefulWidget {
  const _PromoteDialog({
    required this.book,
    required this.draft,
    this.suggestedAfter,
  });

  final Book book;
  final BookNode draft;
  final String? suggestedAfter;

  @override
  State<_PromoteDialog> createState() => _PromoteDialogState();
}

class _PromoteDialogState extends State<_PromoteDialog> {
  late var _where = widget.book.chapters.isEmpty
      ? PromoteWhere.end
      : PromoteWhere.after;
  late String? _chapter =
      widget.suggestedAfter ?? widget.book.chapters.lastOrNull?.id;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final chapters = widget.book.chapters.toList();
    final current = chapters.where((c) => c.id == _chapter).firstOrNull;
    return WDialog(
      title: l10n.promoteTitle,
      width: 440,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WLabel(widget.draft.title),
          SizedBox(height: t.space.md),
          WLabel(l10n.promoteWhere, role: WLabelRole.group),
          SizedBox(height: t.space.xs),
          WSegmented<PromoteWhere>(
            label: l10n.promoteWhere,
            expanded: true,
            byLabel: true,
            segments: [
              WSegment(PromoteWhere.after, l10n.promoteAfter),
              WSegment(PromoteWhere.end, l10n.promoteEnd),
              WSegment(PromoteWhere.replace, l10n.promoteReplaceShort),
            ],
            selected: _where,
            onChanged: (w) => setState(() => _where = w),
          ),
          if (_where == PromoteWhere.replace) ...[
            SizedBox(height: t.space.xs),
            WLabel(l10n.promoteReplace, role: WLabelRole.meta, maxLines: 2),
          ],
          if (_where != PromoteWhere.end && chapters.isNotEmpty) ...[
            SizedBox(height: t.space.md),
            WDropdown<String>(
              label: l10n.promoteChapter,
              text: current?.title ?? '',
              width: 400,
              items: [for (final c in chapters) WDropdownItem(c.id, c.title)],
              onSelected: (id) => setState(() => _chapter = id),
            ),
          ],
        ],
      ),
      actions: [
        WDialogAction(l10n.dialogCancel, () => Navigator.of(context).pop()),
        WDialogAction(
          l10n.promoteAccept,
          () => Navigator.of(context).pop<PromoteChoice>(switch (_where) {
            PromoteWhere.after => (afterId: _chapter, replaceId: null),
            PromoteWhere.end => (afterId: null, replaceId: null),
            PromoteWhere.replace => (afterId: null, replaceId: _chapter),
          }),
          kind: WDialogActionKind.primary,
        ),
      ],
    );
  }
}

/// Renomear um rascunho ou uma referência (o arquivo não muda: não tem
/// número, D-113). null: cancelou.
Future<String?> showRenameLooseDialog(BuildContext context, String current) {
  final text = TextEditingController(text: current);
  return showWDialog<String>(
    context,
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      void done() => Navigator.of(context).pop(text.text.trim());
      return WDialog(
        title: l10n.binderRename,
        width: 360,
        content: WTextField(
          label: l10n.binderRename,
          controller: text,
          autofocus: true,
          onSubmitted: (_) => done(),
        ),
        actions: [
          WDialogAction(l10n.dialogCancel, () => Navigator.of(context).pop()),
          WDialogAction(
            l10n.binderRename,
            done,
            kind: WDialogActionKind.primary,
          ),
        ],
      );
    },
  ).whenComplete(text.dispose);
}
