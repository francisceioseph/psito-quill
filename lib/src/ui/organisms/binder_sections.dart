// As seções do fichário fora do manuscrito (Etapa 13, D-113): os
// rascunhos, a referência, as notas e as versões antigas, embaixo da árvore
// dos capítulos.
//
// No Moderno são cabeçalhos de grupo; no Clássico 97, nós da árvore (a
// pasta e o recuo). "Versões antigas" não é lista nova: abre os
// instantâneos (D-081). As notas mostram a conta e abrem o painel Notas.
//
// Os rascunhos e a referência são poucos: a lista monta todos (sem builder).
// O que se faz com cada um passa pelo Workspace (abrir, promover, apagar),
// nunca pelo BookController direto: o documento pode estar aberto numa aba.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../book/book.dart';
import '../../book/book_controller.dart';
import '../atoms/w_button.dart';
import '../atoms/w_label.dart';
import '../molecules/w_list_row.dart';
import '../tokens/tokens.dart';

/// O que se pode pedir a um rascunho ou a uma referência pelo menu.
enum LooseAction { open, promote, pin, unpin, rename, delete }

class BinderSections extends StatelessWidget {
  const BinderSections({
    super.key,
    required this.books,
    required this.currentPath,
    required this.onOpen,
    required this.onAction,
    required this.onNewDraft,
    required this.onNewReference,
    this.onNotes,
    this.onOldVersions,
  });

  final BookController books;
  final String? currentPath;
  final ValueChanged<BookNode> onOpen;
  final void Function(BookNode node, LooseAction action) onAction;
  final VoidCallback onNewDraft, onNewReference;

  /// Abre o painel Notas.
  final VoidCallback? onNotes;

  /// Abre os instantâneos (D-081).
  final VoidCallback? onOldVersions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final book = books.book;
    if (book == null) return const SizedBox.shrink();
    final notes = book.notes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _Header(
          title: l10n.binderDrafts,
          hint: l10n.binderDraftsHint,
          action: WButton(
            icon: Symbols.add_rounded,
            label: l10n.commandNewDraft,
            onPressed: onNewDraft,
          ),
        ),
        for (final d in book.drafts) _row(context, d, draft: true),
        _Header(
          title: l10n.binderReference,
          action: WButton(
            icon: Symbols.add_rounded,
            label: l10n.commandNewReference,
            onPressed: onNewReference,
          ),
        ),
        for (final r in book.references) _row(context, r, draft: false),
        _Header(title: l10n.binderNotes),
        _SectionLink(
          icon: Symbols.person_rounded,
          text: notes.isEmpty
              ? l10n.binderNotesNone
              : l10n.binderNotesCount(notes.length),
          onPressed: onNotes,
        ),
        _Header(title: l10n.binderOldVersions),
        _SectionLink(
          icon: Symbols.history_rounded,
          text: l10n.binderOldVersionsOpen,
          onPressed: onOldVersions,
        ),
      ],
    );
  }

  Widget _row(BuildContext context, BookNode n, {required bool draft}) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final c = t.colors;
    final open = books.pathOf(n) == currentPath;
    final bevel = t.component == ComponentStyle.bevel;
    Future<void> menu() async {
      final box = context.findRenderObject() as RenderBox?;
      final at = box == null
          ? Offset.zero
          : box.localToGlobal(box.size.bottomLeft(Offset.zero));
      final overlay =
          Overlay.of(context).context.findRenderObject() as RenderBox;
      final choice = await showMenu<LooseAction>(
        context: context,
        popUpAnimationStyle: t.popupAnimation,
        position: RelativeRect.fromRect(
          at & const Size(1, 1),
          Offset.zero & overlay.size,
        ),
        items: [
          PopupMenuItem(value: LooseAction.open, child: Text(l10n.binderOpen)),
          if (draft)
            PopupMenuItem(
              value: LooseAction.promote,
              child: Text(l10n.commandPromoteDraft),
            )
          else
            PopupMenuItem(
              value: n.pinned ? LooseAction.unpin : LooseAction.pin,
              child: Text(n.pinned ? l10n.binderUnpin : l10n.binderPin),
            ),
          PopupMenuItem(
            value: LooseAction.rename,
            child: Text(l10n.binderRename),
          ),
          PopupMenuItem(
            value: LooseAction.delete,
            child: Text(l10n.binderDelete),
          ),
        ],
      );
      if (choice != null) onAction(n, choice);
    }

    final kind = draft ? l10n.binderDraftKind : l10n.binderReferenceKind;
    final trailing = draft
        ? l10n.binderWords(n.words)
        : (n.pinned ? l10n.binderPinned : '');
    return WListRow(
      semanticLabel:
          '${n.title}, $kind${trailing.isEmpty ? '' : ', $trailing'}',
      selected: open,
      onPressed: () => onOpen(n),
      onSecondary: () => unawaited(menu()),
      padding: EdgeInsets.symmetric(
        horizontal: t.space.sm + (bevel ? 18 : 0),
        vertical: t.space.xs,
      ),
      child: Row(
        children: [
          Icon(
            draft ? Symbols.edit_note_rounded : Symbols.auto_stories_rounded,
            size: 18,
            color: draft ? c.onSurfaceVariant : c.tertiary,
          ),
          SizedBox(width: t.space.sm),
          Expanded(
            child: Text(
              n.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.font.body.copyWith(
                fontFamily: t.font.family,
                color: c.onSurface,
                fontStyle: draft ? FontStyle.italic : FontStyle.normal,
              ),
            ),
          ),
          if (trailing.isNotEmpty)
            WLabel(draft ? '${n.words}' : trailing, role: WLabelRole.meta),
        ],
      ),
    );
  }
}

/// O cabeçalho de uma seção: um grupo no Moderno, uma pasta no Clássico.
class _Header extends StatelessWidget {
  const _Header({required this.title, this.hint, this.action});

  final String title;
  final String? hint;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final bevel = t.component == ComponentStyle.bevel;
    return Padding(
      padding: EdgeInsets.only(top: t.space.md),
      child: Row(
        children: [
          if (bevel) ...[
            Icon(
              Symbols.folder_rounded,
              size: 18,
              color: t.colors.onSurfaceVariant,
            ),
            SizedBox(width: t.space.sm),
          ],
          Expanded(
            child: Semantics(
              header: true,
              child: WLabel(
                bevel ? title : title.toUpperCase(),
                role: WLabelRole.group,
              ),
            ),
          ),
          if (hint != null)
            Flexible(child: WLabel(hint!, role: WLabelRole.meta, maxLines: 1)),
          ?action,
        ],
      ),
    );
  }
}

/// Uma linha que abre outra coisa (o painel Notas, os instantâneos).
class _SectionLink extends StatelessWidget {
  const _SectionLink({required this.icon, required this.text, this.onPressed});

  final IconData icon;
  final String text;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    return WListRow(
      semanticLabel: text,
      onPressed: onPressed,
      padding: EdgeInsets.symmetric(
        horizontal: t.space.sm + (t.component == ComponentStyle.bevel ? 18 : 0),
        vertical: t.space.xs,
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: t.colors.primary),
          SizedBox(width: t.space.sm),
          Expanded(child: WLabel(text, maxLines: 1)),
        ],
      ),
    );
  }
}
