// Os comandos do livro planejado (Etapa 13, D-111 a D-115): as batidas e o
// Roteiro (D-112).
//
// Command com receptor, como os do livro: o que pede uma tela ou uma janela é
// do [PlanViewActions], que a página dá pelo `PlanFlows` (fora do estado da
// página, que não passa de 700 linhas).
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/gen/app_localizations.dart';
import '../document/document_controller.dart';
import '../document/workspace.dart';
import 'command_registry.dart';

abstract final class PlanCommandIds {
  // As batidas e o Roteiro (D-112).
  static const beats = 'livro.batidas';
  static const roteiro = 'livro.roteiro';
}

/// O que a página sabe abrir para o livro planejado.
abstract interface class PlanViewActions {
  void toggleBeats();
  bool get beatsOpen;
  void toggleRoteiro();
  bool get roteiroOpen;
}

void registerPlanCommands(
  CommandRegistry registry, {
  required DocumentController doc,
  required Workspace workspace,
  required PlanViewActions view,
  required AppLocalizations l10n,
}) {
  bool inBook() => workspace.book.isOpen;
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
  ]) {
    registry.register(c);
  }
}
