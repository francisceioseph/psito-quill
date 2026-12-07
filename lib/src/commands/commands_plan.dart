// Os comandos do livro planejado (Etapa 13, D-111 a D-115): as batidas e o
// Roteiro (D-112); os rascunhos e a referência (D-113).
//
// Command com receptor, como os do livro: o que pede uma tela ou uma janela é
// do [PlanViewActions], que a página dá pelo `PlanFlows` (fora do estado da
// página, que não passa de 700 linhas).
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/gen/app_localizations.dart';
import '../document/document_controller.dart';
import '../book/book.dart';
import '../document/workspace.dart';
import 'command_registry.dart';

abstract final class PlanCommandIds {
  // As batidas e o Roteiro (D-112).
  static const beats = 'livro.batidas';
  static const roteiro = 'livro.roteiro';
  // Os rascunhos e a referência (D-113).
  static const newDraft = 'livro.novoRascunho';
  static const newReference = 'livro.novaReferencia';
  static const promoteDraft = 'livro.promover';
  static const demoteChapter = 'livro.paraRascunhos';
  // As notas como documentos (D-114).
  static const insertNoteLink = 'inserir.ligacaoNota';
  // O importador de projetos (D-115).
  static const importProject = 'livro.importarProjeto';
}

/// O que a página sabe abrir para o livro planejado.
abstract interface class PlanViewActions {
  void toggleBeats();
  bool get beatsOpen;
  void toggleRoteiro();
  bool get roteiroOpen;
  void newDraft();
  void newReference();
  void promoteDraft();
  void demoteChapter();
  void insertNoteLink();
  void importProject();
}

void registerPlanCommands(
  CommandRegistry registry, {
  required DocumentController doc,
  required Workspace workspace,
  required PlanViewActions view,
  required AppLocalizations l10n,
}) {
  bool inBook() => workspace.book.isOpen;
  bool ready() =>
      doc.kitStatus == KitStatus.ready && doc.busy == null && inBook();
  BookDocKind? onScreen() => workspace.book.docAt(doc.path)?.kind;
  for (final c in [
    Command(
      id: PlanCommandIds.beats,
      label: l10n.commandBeats,
      icon: Symbols.checklist_rounded,
      run: view.toggleBeats,
      isActive: () => view.beatsOpen,
      canRun: () => inBook() && doc.isOpen,
    ),
    Command(
      id: PlanCommandIds.roteiro,
      label: l10n.commandRoteiro,
      icon: Symbols.view_kanban_rounded,
      run: view.toggleRoteiro,
      isActive: () => view.roteiroOpen,
      canRun: inBook,
    ),
    Command(
      id: PlanCommandIds.newDraft,
      label: l10n.commandNewDraft,
      icon: Symbols.edit_note_rounded,
      run: view.newDraft,
      canRun: ready,
    ),
    Command(
      id: PlanCommandIds.newReference,
      label: l10n.commandNewReference,
      icon: Symbols.auto_stories_rounded,
      run: view.newReference,
      canRun: ready,
    ),
    Command(
      id: PlanCommandIds.promoteDraft,
      label: l10n.commandPromoteDraft,
      icon: Symbols.upgrade_rounded,
      run: view.promoteDraft,
      canRun: () => ready() && onScreen() == BookDocKind.draft,
    ),
    Command(
      id: PlanCommandIds.demoteChapter,
      label: l10n.binderDemote,
      icon: Symbols.move_down_rounded,
      run: view.demoteChapter,
      canRun: () => ready() && onScreen() == BookDocKind.chapter,
    ),
    Command(
      id: PlanCommandIds.insertNoteLink,
      label: l10n.commandInsertNoteLink,
      icon: Symbols.link_rounded,
      run: view.insertNoteLink,
      canRun: () => ready() && doc.canEdit,
    ),
    Command(
      id: PlanCommandIds.importProject,
      label: l10n.commandImportProject,
      icon: Symbols.drive_folder_upload_rounded,
      run: view.importProject,
      canRun: ready,
    ),
  ]) {
    registry.register(c);
  }
}
