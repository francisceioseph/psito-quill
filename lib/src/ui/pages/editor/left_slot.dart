import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../../l10n/gen/app_localizations.dart';
import '../../../document/comments.dart' show commentThreads;
import '../../../document/document_controller.dart';
import '../../../document/outline.dart';
import '../../organisms/binder_panel.dart';
import '../../organisms/binder_sections.dart';
import '../../organisms/changes_panel.dart';
import '../../organisms/comments_panel.dart';
import '../../organisms/find_panel.dart';
import '../../organisms/notes_panel.dart';
import '../../organisms/outline_panel.dart';
import '../../organisms/styles_panel.dart';
import 'panels_controller.dart';
import 'slots_env.dart';

/// O painel da esquerda: o Localizar por cima de tudo e, senão, o que
/// `PanelsController.left` mandar (o fichário, as notas, a estrutura, os
/// comentários, as alterações e os estilos).
class LeftSlot {
  LeftSlot(this.env);

  final SlotsEnv env;

  DocumentController get doc => env.doc;

  /// O painel, ou null se não há nada a mostrar. [statusKey] é a chave do
  /// memo que a página calculou (D-037).
  Widget? panel(AppLocalizations l10n, Object statusKey) {
    final panels = env.panels;
    final books = env.books;
    if (panels.fileOpen ||
        !(doc.isOpen ||
            (books.isOpen &&
                (panels.left == LeftPanel.binder ||
                    panels.left == LeftPanel.notes)))) {
      return null;
    }
    // Localizar e substituir (D-062): por cima do painel da esquerda que
    // estiver aberto, que volta ao fechar.
    if (panels.find != null && doc.isOpen) return _find(l10n);
    if (panels.left == null) return null;
    final left = panels.left!;
    return env.memoized(
      'left',
      // Os comentários mudam sem o estado do motor (D-088).
      (
        statusKey,
        left == LeftPanel.comments || left == LeftPanel.binder
            ? (doc.commentRevision, doc.canEdit)
            : null,
        left == LeftPanel.changes ? doc.changesRevision : null,
      ),
      () => switch (left) {
        LeftPanel.binder => _binder(l10n),
        LeftPanel.notes => _notes(l10n),
        LeftPanel.outline => _outline(),
        LeftPanel.comments => CommentsPanel(
          key: env.commentsKey,
          doc: doc,
          onClose: env.actions.toggleComments,
          closeLabel: l10n.commentsClose,
          onRan: env.afterCommand,
        ),
        LeftPanel.changes => ChangesPanel(
          doc: doc,
          onClose: env.actions.toggleChanges,
          closeLabel: l10n.changesClose,
          onRan: env.afterCommand,
        ),
        LeftPanel.styles || LeftPanel.find => StylesPanel(
          doc: doc,
          commands: env.commands(),
          onClose: env.actions.toggleStylesPanel,
          onRan: env.afterCommand,
        ),
      },
    );
  }

  Widget _find(AppLocalizations l10n) {
    final panels = env.panels;
    return FindPanel(
      key: env.findKey,
      doc: doc,
      closeLabel: l10n.findClose,
      initialText: panels.findSeed ?? doc.search.query?.text ?? '',
      initialInBook: panels.findSeedInBook ?? env.settings.findInBook,
      onInBookChanged: (v) => env.settings.findInBook = v,
      onClose: env.closeFind,
      searchBook: env.books.book != null
          ? (q, {extras = false}) =>
                env.workspace.searchBook(q, includeExtras: extras)
          : null,
      onOpenBookHit: env.workspace.openBookHit,
      onReplaceBook: env.books.isOpen ? env.bookFlows.replaceInBook : null,
    );
  }

  Widget _binder(AppLocalizations l10n) {
    final w = env.workspace;
    return BinderPanel(
      books: env.books,
      currentPath: doc.path,
      onOpen: (chapter) => env.panels.corkboard
          ? env.openFromCork(chapter)
          : w.openChapter(chapter),
      scenes: doc.snapshot.scenes,
      currentComments: commentThreads(doc.comments)
          .where((th) => !th.resolved)
          .length,
      onOpenScene: (chapter, scene) {
        w.openChapter(chapter, scene: scene);
        env.backToDocument();
      },
      onNewChapter: env.actions.newChapter,
      onNewPart: env.actions.newPart,
      onRename: (id, title) => unawaited(w.renameChapter(id, title)),
      onRemove: w.removeChapter,
      onSnapshots: (chapter) =>
          unawaited(env.bookFlows.showSnapshotsOf(chapter)),
      onCorkboard: env.actions.toggleCorkboard,
      onDemote: (chapter) => unawaited(env.plan.demote(chapter.id)),
      sections: BinderSections(
        books: env.books,
        currentPath: doc.path,
        onOpen: w.openBookDoc,
        onAction: env.plan.looseAction,
        onNewDraft: env.plan.newDraft,
        onNewReference: env.plan.newReference,
        onNotes: env.actions.toggleNotes,
        onOldVersions: () => env.plan.oldVersions(
          (node) => env.bookFlows.showSnapshotsOf(node, all: true),
        ),
      ).build(l10n),
      closed: () => env.settings.binderClosed,
      onClosedChanged: (closed) => env.settings.binderClosed = closed,
      onClose: env.actions.toggleBinder,
      closeLabel: l10n.binderClose,
    );
  }

  Widget _notes(AppLocalizations l10n) => NotesPanel(
    key: env.notesKey,
    books: env.books,
    search: env.workspace.searchNotes,
    onOpen: env.plan.openNote,
    onNew: env.plan.newNote,
    onClose: env.actions.toggleNotes,
    closeLabel: l10n.notesClose,
  );

  Widget _outline() => OutlinePanel(
    entries: doc.snapshot.outline,
    current: currentHeading(doc.snapshot.outline, doc.page?.$1),
    onJump: (i) {
      doc.goToHeading(doc.snapshot.outline[i]);
      env.backToDocument();
    },
    onStart: () {
      doc.goToStart();
      env.backToDocument();
    },
    onClose: env.actions.toggleOutline,
  );
}
