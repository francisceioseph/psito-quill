import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../l10n/gen/app_localizations.dart';
import '../../../book/book.dart';
import '../../../book/book_controller.dart';
import '../../../book/notes.dart';
import '../../../book/project_import.dart';
import '../../../commands/commands_plan.dart';
import '../../../document/document_controller.dart';
import '../../../document/workspace.dart';
import '../../atoms/w_label.dart';
import '../../molecules/w_dialog.dart';
import '../../organisms/binder_sections.dart';
import '../../organisms/note_link_dialog.dart';
import '../../organisms/note_links_section.dart';
import '../../organisms/project_import_dialog.dart';
import '../../organisms/promote_dialog.dart';
import 'flow_scope.dart';
import 'panels_controller.dart';

/// Os fluxos do livro planejado (Etapa 13): as batidas e o Roteiro (D-112).
/// É o receptor dos comandos de [PlanViewActions] (Extract Class: a página
/// já tem 700 linhas, e o que é do livro planejado mora aqui).
class PlanFlows implements PlanViewActions {
  PlanFlows({
    required this.workspace,
    required this.scope,
    required this.panels,
    required this.backToDocument,
  }) {
    // As notas que ficaram em Markdown na migração (D-114): o aviso diz quais.
    workspace.onNotesMigrated = (names) {
      if (!scope.mounted()) return;
      _notice(
        AppLocalizations.of(scope.context())
            .notesMigrationFailed(names.join(', ')),
        failed: true,
      );
    };
  }

  final Workspace workspace;
  final FlowScope scope;
  final PanelsController panels;

  /// Devolve a tela à página, com o foco no texto.
  final VoidCallback backToDocument;

  DocumentController get _doc => workspace.doc;
  BookController get _books => workspace.book;

  /// O capítulo (ou rascunho) da tela, se é do livro: o das batidas.
  BookNode? get currentPlanNode {
    final path = _doc.path, dir = _books.dir, book = _books.book;
    if (path == null || dir == null || book == null) return null;
    for (final n in [...book.chapters, ...book.drafts]) {
      if (_books.pathOf(n) == path) return n;
    }
    return null;
  }

  @override
  void toggleBeats() => panels.toggleBeats();

  @override
  bool get beatsOpen => panels.beats;

  @override
  void toggleRoteiro() {
    panels.toggleRoteiro(bookOpen: _books.isOpen);
    if (!panels.roteiro) backToDocument();
  }

  @override
  bool get roteiroOpen => panels.roteiro && _books.isOpen;

  /// Abre o capítulo e volta do Roteiro para a página.
  void openFromRoteiro(BookNode chapter) {
    workspace.openChapter(chapter);
    panels.closeRoteiro();
    WidgetsBinding.instance.addPostFrameCallback((_) => backToDocument());
  }

  // ------------------------------- os rascunhos e a referência (D-113) --

  @override
  void newDraft() => unawaited(_newLoose(draft: true));

  @override
  void newReference() => unawaited(_newLoose(draft: false));

  /// Um rascunho ou uma referência com o título padrão, que a pessoa
  /// renomeia no fichário (como o capítulo novo).
  Future<void> _newLoose({required bool draft}) async {
    final l10n = AppLocalizations.of(scope.context());
    final node = draft
        ? await workspace.newDraft(l10n.newDraftTitle)
        : await workspace.newReference(l10n.newReferenceTitle);
    if (node == null && scope.mounted()) {
      _notice(l10n.bookErrorWrite, failed: true);
    }
  }

  /// O rascunho da tela vira capítulo, pela janela "Promover a capítulo".
  @override
  void promoteDraft() {
    final d = _books.docAt(_doc.path);
    if (d?.kind == BookDocKind.draft) unawaited(promote(d!.id));
  }

  Future<void> promote(String draftId) async {
    final book = _books.book;
    final draft = book?.findAny(draftId);
    if (book == null || draft == null) return;
    final choice = await showPromoteDialog(
      scope.context(),
      book: book,
      draft: draft,
    );
    if (choice == null || !scope.mounted()) return;
    final ok = await workspace.promoteDraft(
      draftId,
      afterId: choice.afterId,
      replaceId: choice.replaceId,
    );
    if (!ok && scope.mounted()) {
      _notice(AppLocalizations.of(scope.context()).promoteFailed, failed: true);
    }
  }

  /// O capítulo da tela vai para os rascunhos.
  @override
  void demoteChapter() {
    final d = _books.docAt(_doc.path);
    if (d?.kind == BookDocKind.chapter) unawaited(demote(d!.id));
  }

  Future<void> demote(String id) async {
    final ok = await workspace.demoteChapter(id);
    if (!ok && scope.mounted()) {
      _notice(AppLocalizations.of(scope.context()).demoteFailed, failed: true);
    }
  }

  void _notice(String text, {bool failed = false}) =>
      _doc.notice(text, failed: failed);

  /// O menu de um rascunho ou de uma referência no fichário.
  void looseAction(BookNode node, LooseAction action) {
    switch (action) {
      case LooseAction.open:
        workspace.openBookDoc(node);
      case LooseAction.promote:
        unawaited(promote(node.id));
      case LooseAction.pin || LooseAction.unpin:
        _books.setPinned(node.id, action == LooseAction.pin);
      case LooseAction.rename:
        unawaited(_rename(node));
      case LooseAction.delete:
        unawaited(workspace.removeChapter(node.id));
    }
  }

  Future<void> _rename(BookNode node) async {
    final title = await showRenameLooseDialog(scope.context(), node.title);
    if (title == null || title.isEmpty || !scope.mounted()) return;
    await workspace.renameChapter(node.id, title);
  }

  /// "Versões antigas" no fichário: os instantâneos do documento da tela, ou
  /// do primeiro capítulo.
  void oldVersions(Future<void> Function(BookNode) show) {
    final node =
        _books.snapshotNodeAt(_doc.path) ?? _books.book?.chapters.firstOrNull;
    if (node != null) unawaited(show(node));
  }

  // ------------------------------- o importador de projetos (D-115) --

  /// "Livro › Importar um projeto…": a pasta, a janela dos três passos, e a
  /// importação (a Unidade de Trabalho do Workspace).
  @override
  void importProject() => unawaited(() async {
    final book = _books.book;
    if (book == null) return;
    final l10n = AppLocalizations.of(scope.context());
    final folder = await workspace.dialogs.pickDirectory(
      label: l10n.commandImportProject,
    );
    if (folder == null || !scope.mounted()) return;
    final plan = projectPlanOf(folder, book);
    if (plan.items.isEmpty) {
      _notice(l10n.importProjectEmpty);
      return;
    }
    final items = await showProjectImportDialog(
      scope.context(),
      book: book,
      items: plan.items,
      titles: plan.titles,
    );
    if (items == null || !scope.mounted()) return;
    final r = await workspace.importProject(items);
    if (!scope.mounted()) return;
    _notice(
      !r.ok
          ? l10n.importProjectFailed
          : r.newChapters.isEmpty
          ? l10n.importProjectDone
          : l10n.importProjectNewChapters(r.newChapters.join(', ')),
      failed: !r.ok,
    );
  }());

  /// "Neste capítulo" (D-112): as notas citadas no texto do capítulo da
  /// tela, pela cópia da busca (a mesma do Localizar), num isolate. Pedido
  /// quando o painel abre; nada fica guardado.
  Future<List<BookNote>> notesInChapter() async {
    final notes = _books.book?.notes ?? const <BookNote>[];
    if (notes.isEmpty || !_doc.isOpen) return const [];
    final copy = await _doc.searchCopy();
    if (copy == null) return const [];
    final ids = await notesMentionedInFile(copy, flat: true, notes: notes);
    return [
      for (final n in notes)
        if (ids.contains(n.id)) n,
    ];
  }

  // --------------------------------- as notas como documentos (D-114) --

  /// Abre a nota [note] numa aba (o corpo dela é um ODT), com a Ficha.
  void openNote(BookNote note) {
    if (panels.sheetHidden) panels.toggleSheet();
    workspace.openNote(note);
  }

  /// Uma nota nova, aberta numa aba.
  void newNote(String name, NoteKind kind) => unawaited(() async {
    final note = await workspace.newNote(name, kind);
    if (note == null && scope.mounted()) {
      _notice(
        AppLocalizations.of(scope.context()).bookErrorWrite,
        failed: true,
      );
    } else if (panels.sheetHidden) {
      panels.toggleSheet();
    }
  }());

  /// O que a Ficha da nota [id] pede: "Aparece em" e "Citada por".
  NoteLinks linksOf(String id) => NoteLinks(
    appearances: () => workspace.appearancesOf(id),
    citations: () async {
      final ids = await workspace.citationsOf(id);
      final b = _books.book;
      if (b == null) return const [];
      return [
        for (final i in ids)
          if (_books.noteById(i) case final n?)
            (id: i, title: n.name)
          else if (b.findAny(i) case final r?)
            (id: i, title: r.title),
      ];
    },
    onOpenChapter: workspace.openChapter,
    onOpenCitation: (id) {
      final note = _books.noteById(id);
      if (note != null) {
        openNote(note);
      } else if (_books.book?.findAny(id) case final node?) {
        workspace.openBookDoc(node);
      }
    },
  );

  /// Os eventos da linha do tempo da nota da tela, pelo texto dela (a cópia
  /// da busca, com o que ainda não foi salvo).
  Future<List<TimelineEvent>> timelineOfScreen() async {
    final copy = await _doc.searchCopy();
    if (copy == null) return const [];
    try {
      return timelineEventsInOdt(await File(copy).readAsString());
    } on FileSystemException {
      return const [];
    }
  }

  /// "Mandar a nota para a lixeira", com a pergunta.
  void deleteNote(String id) => unawaited(() async {
    final note = _books.noteById(id);
    if (note == null) return;
    final context = scope.context();
    final l10n = AppLocalizations.of(context);
    final ok = await showWDialog<bool>(
      context,
      builder: (context) => WDialog(
        title: l10n.noteDeleteTitle,
        width: 420,
        content: WLabel(l10n.noteDeleteBody(note.name), maxLines: 4),
        actions: [
          WDialogAction(l10n.dialogCancel, () => Navigator.pop(context, false)),
          WDialogAction(
            l10n.noteDelete,
            () => Navigator.pop(context, true),
            kind: WDialogActionKind.danger,
          ),
        ],
      ),
    );
    if (ok == true && scope.mounted()) await workspace.removeNote(id);
  }());

  /// "Inserir › Ligação a uma nota…" (D-114): a seleção (ou o nome) vira um
  /// link `quill:` para a nota ou o capítulo escolhido.
  @override
  void insertNoteLink() => unawaited(() async {
    final book = _books.book;
    if (book == null) return;
    final target = await showNoteLinkDialog(scope.context(), book: book);
    if (target == null || !scope.mounted()) return;
    final selected = await _doc.selectedText();
    if (!scope.mounted()) return;
    _doc.insertLink(
      selected == null || selected.trim().isEmpty ? target.title : selected,
      target.url,
    );
    scope.focusDocument();
  }());

  /// Uma batida saiu: o aviso com "Desfazer" (o Ctrl+Z é do motor).
  void beatRemoved(VoidCallback undo) {
    if (!scope.mounted()) return;
    final context = scope.context();
    final l10n = AppLocalizations.of(context);
    // Desfazer só vale na hora: no painel, a batida já pode ter outro lugar.
    scope.notices.post(
      l10n.beatsRemoved,
      actionLabel: l10n.commandUndo,
      action: undo,
      keepsAction: false,
    );
  }
}
