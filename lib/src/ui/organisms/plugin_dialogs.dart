// As janelas dos plugins (D-122): aceitar as permissões, remover, e as que um
// plugin abre. Nestas, o título diz sempre de quem é a janela.
import 'package:flutter/material.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../plugins/plugin_manifest.dart';
import '../atoms/w_label.dart';
import '../molecules/w_dialog.dart';
import '../plugin_labels.dart';
import '../tokens/tokens.dart';

/// O que o plugin vai poder fazer, uma permissão por linha.
class PluginPermissions extends StatelessWidget {
  const PluginPermissions(this.manifest, {super.key});
  final PluginManifest manifest;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    if (manifest.permissions.isEmpty) {
      return WLabel(l10n.pluginAsksNothing, maxLines: 2);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        WLabel(l10n.pluginAsks),
        for (final p in PluginPermission.values)
          if (manifest.permissions.contains(p))
            Padding(
              padding: EdgeInsets.only(top: t.space.xs, left: t.space.sm),
              child: WLabel('• ${permissionLabel(l10n, p)}', maxLines: 3),
            ),
      ],
    );
  }
}

/// true: a pessoa aceitou as permissões. [changed]: já instalado, e os arquivos
/// não são mais os que ela aceitou.
Future<bool> showPluginConsent(
  BuildContext context,
  PluginManifest manifest, {
  bool changed = false,
}) async {
  final l10n = AppLocalizations.of(context);
  return await showWDialog<bool>(
        context,
        builder: (context) => WDialog(
          title: changed
              ? l10n.pluginChangedTitle(manifest.name)
              : l10n.pluginInstallTitle(manifest.name),
          width: 420,
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              WLabel(
                l10n.pluginBy(manifest.version, manifest.author),
                role: WLabelRole.meta,
                maxLines: 2,
              ),
              SizedBox(height: QuillTokens.of(context).space.md),
              if (changed) ...[
                WLabel(l10n.pluginChangedBody, maxLines: 4),
                SizedBox(height: QuillTokens.of(context).space.md),
              ],
              PluginPermissions(manifest),
            ],
          ),
          actions: [
            WDialogAction(l10n.dialogCancel, () => Navigator.pop(context)),
            WDialogAction(
              changed ? l10n.pluginTurnOn : l10n.pluginInstall,
              () => Navigator.pop(context, true),
              kind: WDialogActionKind.primary,
            ),
          ],
        ),
      ) ??
      false;
}

Future<bool> confirmRemovePlugin(BuildContext context, String name) async {
  final l10n = AppLocalizations.of(context);
  return await showWDialog<bool>(
        context,
        builder: (context) => WDialog(
          title: l10n.pluginRemoveTitle(name),
          width: 420,
          content: WLabel(l10n.pluginRemoveBody, maxLines: 4),
          actions: [
            WDialogAction(l10n.dialogCancel, () => Navigator.pop(context)),
            WDialogAction(
              l10n.pluginRemove,
              () => Navigator.pop(context, true),
              kind: WDialogActionKind.danger,
            ),
          ],
        ),
      ) ??
      false;
}

/// Uma janela que o plugin abriu: o texto dele, e o índice do botão. Sem
/// [buttons], só o Fechar. Nenhum é o principal: um Enter de quem estava
/// escrevendo não responde por ela.
Future<int?> showPluginWindow(
  BuildContext context, {
  required String plugin,
  required String text,
  List<String> buttons = const [],
}) {
  final l10n = AppLocalizations.of(context);
  return showWDialog<int>(
    context,
    builder: (context) => WDialog(
      title: l10n.pluginWindowTitle(plugin),
      width: 420,
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 320),
        child: SingleChildScrollView(child: WLabel(text, maxLines: 200)),
      ),
      actions: [
        if (buttons.isEmpty)
          WDialogAction(l10n.dialogClose, () => Navigator.pop(context)),
        for (final (i, b) in buttons.indexed)
          WDialogAction(b, () => Navigator.pop(context, i)),
      ],
    ),
  );
}
