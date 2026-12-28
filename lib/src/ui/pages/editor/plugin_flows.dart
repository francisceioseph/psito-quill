import 'dart:async';

import '../../../../l10n/gen/app_localizations.dart';
import '../../../commands/command_registry.dart';
import '../../../document/document_controller.dart';
import '../../../document/workspace.dart';
import '../../../plugins/plugin_broker.dart';
import '../../../plugins/plugin_manager.dart';
import '../../../plugins/plugin_manifest.dart';
import '../../organisms/plugin_dialogs.dart';
import '../../plugin_labels.dart';
import 'flow_scope.dart';

/// Os plugins na página (D-122): os comandos dos ligados entram e saem do
/// registro (Observer do PluginManager), e as janelas que eles abrem.
class PluginFlows implements PluginWindows {
  PluginFlows(this.workspace, this.scope);

  final Workspace workspace;
  final FlowScope scope;

  PluginManager? _plugins;
  CommandRegistry? _commands;

  void attach(CommandRegistry commands) {
    _commands = commands;
    _plugins = workspace.plugins
      ?..windows = this
      ..addListener(_sync);
    _sync();
  }

  void dispose() {
    final p = _plugins;
    if (p == null) return;
    p.removeListener(_sync);
    if (p.windows == this) p.windows = null;
  }

  void _sync() {
    final commands = _commands!;
    final on = <String, (PluginManifest, PluginCommand)>{
      for (final p in _plugins?.plugins ?? const [])
        if (p.on)
          for (final c in p.manifest!.commands)
            p.manifest!.commandId(c): (p.manifest!, c),
    };
    for (final id in commands.pluginCommandIds) {
      final now = on[id];
      final registered = commands[id]!;
      // O mesmo comando com outro nome ou ícone sai e entra de novo.
      if (now == null ||
          registered.label != now.$2.name ||
          registered.icon != pluginIcon(now.$2.icon)) {
        commands.unregister(id);
      }
    }
    for (final MapEntry(key: id, value: (manifest, c)) in on.entries) {
      if (commands[id] != null) continue;
      commands.register(
        Command(
          id: id,
          label: c.name,
          icon: pluginIcon(c.icon),
          run: () => unawaited(_run(manifest, c)),
        ),
      );
    }
  }

  Future<void> _run(PluginManifest manifest, PluginCommand command) async {
    final r = await _plugins!.run(manifest.id, command.id);
    final failure = r.failure;
    if (failure == null || !scope.mounted()) return;
    final l10n = AppLocalizations.of(scope.context());
    final text = pluginFailureLabel(l10n, failure, manifest.name);
    if (text != null) workspace.doc.notice(text);
  }

  // ------------------------------------------- as janelas de um plugin --

  @override
  Future<void> message(String plugin, String text) async {
    if (!scope.mounted()) return;
    await showPluginWindow(scope.context(), plugin: plugin, text: text);
  }

  @override
  Future<int?> question(
    String plugin,
    String text,
    List<String> buttons,
  ) async => scope.mounted()
      ? showPluginWindow(
          scope.context(),
          plugin: plugin,
          text: text,
          buttons: buttons,
        )
      : null;

  @override
  Future<String?> exportPath(String suggestedName, String extension) async {
    if (!scope.mounted()) return null;
    return workspace.dialogs.pickExport(
      suggestedName: suggestedName,
      label: AppLocalizations.of(scope.context()).pluginExportLabel,
      extension: extension,
      mime: 'text/plain',
    );
  }
}
