// A tela Plugins, nas Preferências (D-122): instalar de uma pasta, ligar e
// desligar, as permissões, as últimas mensagens e remover.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../files/file_dialogs.dart';
import '../../plugins/plugin_manager.dart';
import '../../plugins/plugin_manifest.dart';
import '../../plugins/plugin_store.dart';
import '../atoms/w_button.dart';
import '../atoms/w_label.dart';
import '../atoms/w_switch.dart';
import '../plugin_labels.dart';
import '../tokens/tokens.dart';
import 'plugin_dialogs.dart';

class PluginsView extends StatefulWidget {
  const PluginsView({super.key, required this.plugins, required this.dialogs});

  final PluginManager plugins;
  final FileDialogs dialogs;

  @override
  State<PluginsView> createState() => _PluginsViewState();
}

class _PluginsViewState extends State<PluginsView> {
  /// O que aconteceu por último: instalado, ou por que não deu.
  String? _status;

  PluginManager get _plugins => widget.plugins;

  /// Faz [work] e, numa recusa, diz o motivo.
  Future<void> _try(Future<String?> Function() work) async {
    final l10n = AppLocalizations.of(context);
    String? status;
    try {
      status = await work();
    } on PluginRefused catch (e) {
      status = pluginProblemLabel(l10n, e.problem);
    }
    if (mounted) setState(() => _status = status);
  }

  Future<String?> _install() async {
    final l10n = AppLocalizations.of(context);
    final folder = await widget.dialogs.pickDirectory(
      label: l10n.pluginsPickFolder,
    );
    if (folder == null || !mounted) return null;
    final files = _plugins.inspect(folder);
    if (!await showPluginConsent(context, files.manifest)) return null;
    _plugins.install(files);
    return l10n.pluginInstalledOff(files.manifest.name);
  }

  Future<String?> _toggle(InstalledPlugin p, bool on) async {
    if (!on) {
      _plugins.disable(p.id);
      return null;
    }
    final files = _plugins.current(p.id);
    // A lista mostrou as permissões; se não são mais aquelas, pergunta.
    final same =
        p.state != PluginState.changed &&
        files.manifest.permissions.length == p.manifest!.permissions.length &&
        files.manifest.permissions.containsAll(p.manifest!.permissions);
    if (!same &&
        !await showPluginConsent(context, files.manifest, changed: true)) {
      return null;
    }
    _plugins.enable(files);
    return null;
  }

  Future<String?> _remove(InstalledPlugin p) async {
    if (await confirmRemovePlugin(context, p.manifest?.name ?? p.id)) {
      _plugins.remove(p.id);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([_plugins, _plugins.messagesChanged]),
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WLabel(l10n.pluginsNote, role: WLabelRole.meta, maxLines: 4),
          SizedBox(height: t.space.md),
          WTextButton(
            label: l10n.pluginsInstall,
            onPressed: () => unawaited(_try(_install)),
          ),
          SizedBox(height: t.space.md),
          if (_status case final s?) ...[
            Semantics(liveRegion: true, child: WLabel(s, maxLines: 4)),
            SizedBox(height: t.space.md),
          ],
          if (_plugins.plugins.isEmpty)
            WLabel(l10n.pluginsEmpty, tone: WLabelTone.muted)
          else
            for (final p in _plugins.plugins) _plugin(t, l10n, p),
        ],
      ),
    );
  }

  Widget _plugin(QuillTokens t, AppLocalizations l10n, InstalledPlugin p) {
    final m = p.manifest;
    final name = m?.name ?? p.id;
    final messages = _plugins.messagesOf(p.id).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: t.space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              WSwitch(
                value: p.on,
                label: name,
                onChanged: p.state == PluginState.broken
                    ? null
                    : (on) => unawaited(_try(() => _toggle(p, on))),
              ),
              SizedBox(width: t.space.md),
              Expanded(
                child: ExcludeSemantics(child: WLabel(name, maxLines: 2)),
              ),
              WButton(
                icon: Symbols.delete_rounded,
                label: l10n.pluginRemoveNamed(name),
                onPressed: () => unawaited(_try(() => _remove(p))),
              ),
            ],
          ),
          if (p.state case PluginState.changed || PluginState.broken)
            WLabel(
              p.state == PluginState.changed
                  ? l10n.pluginStateChanged
                  : l10n.pluginStateBroken,
              maxLines: 3,
            ),
          if (m != null) ...[
            WLabel(
              l10n.pluginBy(m.version, m.author),
              role: WLabelRole.meta,
              maxLines: 2,
            ),
            SizedBox(height: t.space.xs),
            PluginPermissions(m),
          ],
          if (messages.isNotEmpty) ...[
            SizedBox(height: t.space.sm),
            WLabel(l10n.pluginMessages, role: WLabelRole.group),
            for (final text in messages.skip(
              messages.length > 10 ? messages.length - 10 : 0,
            ))
              WLabel(text, role: WLabelRole.meta, maxLines: 4),
          ],
        ],
      ),
    );
  }
}
