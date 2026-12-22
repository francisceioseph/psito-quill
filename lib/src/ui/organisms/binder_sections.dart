// As seções do fichário fora do manuscrito (Etapa 13, D-113): os
// rascunhos, a referência, as notas e as versões antigas, embaixo da árvore
// dos capítulos, como seções da sanfona (D-116, `binder_section.dart`).
//
// "Versões antigas" não é lista nova: abre os instantâneos (D-081). As notas
// mostram a conta e abrem o painel Notas.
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
import 'binder_section.dart';

/// O que se pode pedir a um rascunho ou a uma referência pelo menu.
enum LooseAction { open, promote, pin, unpin, rename, delete }

/// As seções de baixo do fichário. Não é widget: dá as [BinderSection] que o
/// `BinderPanel` põe na sanfona.
class BinderSections {
  const BinderSections({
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

  List<BinderSection> build(AppLocalizations l10n) {
    final book = books.book;
    if (book == null) return const [];
    final notes = book.notes;
    return [
      BinderSection(
        id: BinderSectionIds.drafts,
        title: l10n.binderDrafts,
        hint: l10n.binderDraftsHint,
        actions: [
          WButton(
            icon: Symbols.add_rounded,
            label: l10n.commandNewDraft,
            onPressed: onNewDraft,
          ),
        ],
        count: book.drafts.length,
        rows: book.drafts.length,
        body: _list([for (final d in book.drafts) _LooseRow(this, d, true)]),
      ),
      BinderSection(
        id: BinderSectionIds.reference,
        title: l10n.binderReference,
        actions: [
          WButton(
            icon: Symbols.add_rounded,
            label: l10n.commandNewReference,
            onPressed: onNewReference,
          ),
        ],
        count: book.references.length,
        rows: book.references.length,
        body: _list([
          for (final r in book.references) _LooseRow(this, r, false),
        ]),
      ),
      BinderSection(
        id: BinderSectionIds.notes,
        title: l10n.binderNotes,
        count: notes.length,
        rows: 1,
        body: _SectionLink(
          icon: Symbols.person_rounded,
          text: notes.isEmpty
              ? l10n.binderNotesNone
              : l10n.binderNotesCount(notes.length),
          onPressed: onNotes,
        ),
      ),
      BinderSection(
        id: BinderSectionIds.oldVersions,
        title: l10n.binderOldVersions,
        rows: 1,
        body: _SectionLink(
          icon: Symbols.history_rounded,
          text: l10n.binderOldVersionsOpen,
          onPressed: onOldVersions,
        ),
      ),
    ];
  }

  static Widget _list(List<Widget> rows) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: rows,
  );
}

/// Um rascunho ou uma referência.
class _LooseRow extends StatelessWidget {
  const _LooseRow(this.sections, this.n, this.draft);

  final BinderSections sections;
  final BookNode n;
  final bool draft;

  @override
  Widget build(BuildContext context) => _row(context, n, draft: draft);

  Widget _row(BuildContext context, BookNode n, {required bool draft}) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final c = t.colors;
    final open = sections.books.pathOf(n) == sections.currentPath;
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
      if (choice != null) sections.onAction(n, choice);
    }

    final kind = draft ? l10n.binderDraftKind : l10n.binderReferenceKind;
    final trailing = draft
        ? l10n.binderWords(n.words)
        : (n.pinned ? l10n.binderPinned : '');
    return _fixed(
      t,
      WListRow(
        semanticLabel:
            '${n.title}, $kind${trailing.isEmpty ? '' : ', $trailing'}',
        selected: open,
        onPressed: () => sections.onOpen(n),
        onSecondary: () => unawaited(menu()),
        padding: _itemPadding(t),
        child: _line(
          t,
          Row(
            children: [
              Icon(
                draft
                    ? Symbols.edit_note_rounded
                    : Symbols.auto_stories_rounded,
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
                WLabel(
                  draft
                      ? MaterialLocalizations.of(context).formatDecimal(n.words)
                      : trailing,
                  role: WLabelRole.meta,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A margem de um item: a grade da sanfona (a coluna da seta vazia).
EdgeInsets _itemPadding(QuillTokens t) =>
    EdgeInsets.only(left: binderItemInset(t) + binderGutter, right: t.space.sm);

/// A linha na altura fixa da sanfona ([binderRowExtent]).
Widget _fixed(QuillTokens t, Widget row) => Padding(
  padding: EdgeInsets.only(bottom: t.space.xs),
  child: row,
);

/// O conteúdo da linha na altura do controle.
Widget _line(QuillTokens t, Widget row) =>
    SizedBox(height: t.density.control, child: row);

/// Uma linha que abre outra coisa (o painel Notas, os instantâneos).
class _SectionLink extends StatelessWidget {
  const _SectionLink({required this.icon, required this.text, this.onPressed});

  final IconData icon;
  final String text;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    return _fixed(
      t,
      WListRow(
        semanticLabel: text,
        onPressed: onPressed,
        padding: _itemPadding(t),
        child: _line(
          t,
          Row(
            children: [
              Icon(icon, size: 18, color: t.colors.primary),
              SizedBox(width: t.space.sm),
              Expanded(child: WLabel(text, maxLines: 1)),
            ],
          ),
        ),
      ),
    );
  }
}
