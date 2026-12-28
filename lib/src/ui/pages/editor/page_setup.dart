import 'package:flutter/widgets.dart';

import '../../../../l10n/gen/app_localizations.dart';
import '../../../commands/command_registry.dart';
import '../../../commands/commands_book.dart';
import '../../../commands/commands_document.dart';
import '../../../commands/commands_layout.dart';
import '../../../commands/commands_page.dart';
import '../../../commands/commands_plan.dart';
import '../../../commands/commands_references.dart';
import '../../../commands/commands_view.dart';
import '../../../document/workspace.dart';
import '../../../files/file_dialogs.dart';
import '../../../files/save_target.dart';
import '../../../settings/settings.dart';
import '../../organisms/unsaved_dialog.dart';
import 'slots_env.dart';
import 'theme_commands.dart';

/// Os atalhos escolhidos nas preferências (D-093).
Map<String, SingleActivator?> customShortcutsOf(Settings settings) => {
  for (final MapEntry(:key, :value) in settings.customShortcuts.entries)
    key: decodeActivator(value),
};

/// O registro com todos os comandos. Os rótulos vêm da l10n, que só existe
/// com o contexto, por isso a página o monta no primeiro
/// `didChangeDependencies`.
CommandRegistry buildCommandRegistry({
  required Workspace workspace,
  required Settings settings,
  required PageActions view,
  required PlanViewActions plan,
  required AppLocalizations l10n,
}) {
  final doc = workspace.doc;
  final registry = CommandRegistry(scheme: settings.shortcuts)
    ..overrides = customShortcutsOf(settings);
  registerEditorCommands(registry, doc: doc, workspace: workspace, l10n: l10n);
  registerViewCommands(
    registry,
    doc: doc,
    view: view,
    l10n: l10n,
    settings: settings,
  );
  registerBookCommands(
    registry,
    doc: doc,
    workspace: workspace,
    view: view,
    l10n: l10n,
  );
  registerPlanCommands(
    registry,
    doc: doc,
    workspace: workspace,
    view: plan,
    l10n: l10n,
  );
  registerPageCommands(registry, doc: doc, view: view, l10n: l10n);
  registerReferenceCommands(registry, doc: doc, view: view, l10n: l10n);
  registerLayoutCommands(registry, doc: doc, view: view, l10n: l10n);
  registerThemeCommands(registry, l10n, settings);
  return registry;
}

/// Os textos e os diálogos que o Workspace usa nos fluxos de arquivo.
void applyWorkspaceLabels(
  Workspace workspace,
  AppLocalizations l10n, {
  required BuildContext Function() context,
  required String Function(AppLocalizations) documentName,
}) {
  workspace
    ..labels = FileDialogLabels(
      documents: l10n.fileTypeDocuments,
      untitled: l10n.untitled,
      formats: {DocFormat.odt: l10n.formatOdt, DocFormat.docx: l10n.formatDocx},
      save: SaveDialogText(
        title: l10n.saveDialogTitle,
        accept: l10n.saveDialogAccept,
        cancel: l10n.dialogCancel,
      ),
    )
    ..onUnsaved = (() => showUnsavedDialog(context(), documentName(l10n)))
    ..onRenameUnsaved = ((title) => showRenameUnsavedDialog(context(), title))
    ..onForeignFormat = (path) => showForeignFormatDialog(
      context(),
      name: documentName(l10n),
      format: formatNameOf(path),
    );
  workspace.outside
    ..names = (
      theirs: l10n.outsideTheirs,
      mine: l10n.outsideMine,
      reloaded: l10n.outsideReloaded,
      failed: l10n.outsideFailed,
    )
    ..ask = ({required inBook}) => showOutsideChangeDialog(
      context(),
      name: documentName(l10n),
      inBook: inBook,
    );
}
