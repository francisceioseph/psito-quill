// O que a tela diz de um plugin (D-122): as permissões, os motivos de uma
// recusa, os de uma falha e os ícones. O plugin não escreve nenhum destes.
import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/gen/app_localizations.dart';
import '../plugins/plugin_host.dart';
import '../plugins/plugin_manifest.dart';

String permissionLabel(AppLocalizations l10n, PluginPermission p) =>
    switch (p) {
      PluginPermission.readDocument => l10n.pluginCanReadDocument,
      PluginPermission.propose => l10n.pluginCanPropose,
      PluginPermission.readBook => l10n.pluginCanReadBook,
      PluginPermission.keep => l10n.pluginCanKeep,
      PluginPermission.export => l10n.pluginCanExport,
    };

String pluginProblemLabel(AppLocalizations l10n, PluginProblem p) =>
    switch (p) {
      PluginProblem.notAPlugin => l10n.pluginProblemNotAPlugin,
      PluginProblem.badManifest => l10n.pluginProblemManifest,
      PluginProblem.badId => l10n.pluginProblemId,
      PluginProblem.repeatedId => l10n.pluginProblemRepeated,
      PluginProblem.otherApi => l10n.pluginProblemApi,
      PluginProblem.unknownPermission => l10n.pluginProblemPermission,
      PluginProblem.specialFile => l10n.pluginProblemSpecial,
      PluginProblem.tooBig => l10n.pluginProblemBig,
      PluginProblem.disk => l10n.pluginProblemDisk,
    };

/// null: foi a pessoa que o parou, e ela já sabe.
String? pluginFailureLabel(
  AppLocalizations l10n,
  PluginFailure failure,
  String name,
) => switch (failure) {
  PluginFailure.stopped => null,
  PluginFailure.script => l10n.pluginFailedScript(name),
  PluginFailure.timedOut => l10n.pluginFailedTime(name),
  PluginFailure.badMessage || PluginFailure.died => l10n.pluginFailedDied(name),
  PluginFailure.notStarted => l10n.pluginFailedStart(name),
  PluginFailure.changed => l10n.pluginFailedChanged(name),
  PluginFailure.busy => l10n.pluginBusy(name),
};

/// Os nomes que um `icone` do plugin.json pode ter; outro é o padrão.
const pluginIcons = {
  'personagem': Symbols.person_search_rounded,
  'lista': Symbols.list_rounded,
  'numero': Symbols.tag_rounded,
  'dialogo': Symbols.forum_rounded,
  'livro': Symbols.menu_book_rounded,
  'texto': Symbols.notes_rounded,
  'exportar': Symbols.file_export_rounded,
  'conferir': Symbols.fact_check_rounded,
};

IconData pluginIcon(String name) =>
    pluginIcons[name] ?? Symbols.extension_rounded;
