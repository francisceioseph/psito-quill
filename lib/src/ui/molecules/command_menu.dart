// Os menus de comandos (Fase 2B, Etapa 7, D-049): cada item com o ícone, o
// nome, o atalho à direita e a marca quando está ligado, como nos menus do
// Office. Servem à faixa (um grupo recolhido, o "mais" de um grupo) e ao
// menu de contexto. Os itens só existem enquanto o menu está aberto.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../commands/command_registry.dart';
import '../atoms/w_button.dart';
import '../tokens/tokens.dart';

/// Um separador entre os itens de um menu de comandos.
const commandMenuDivider = '-';

/// Os itens de menu para os comandos [ids] ([commandMenuDivider] separa).
List<Widget> commandMenuItems(
  BuildContext context,
  CommandRegistry commands,
  List<String> ids, {
  VoidCallback? onRan,
}) {
  final t = QuillTokens.of(context);
  final c = t.colors;
  final items = <Widget>[];
  for (final id in ids) {
    if (id == commandMenuDivider) {
      if (items.isNotEmpty && items.last is! Divider) {
        items.add(Divider(height: t.space.md, color: c.outlineVariant));
      }
      continue;
    }
    final cmd = commands[id];
    if (cmd == null) continue;
    final shortcut = commands.shortcutLabelOf(id);
    final on = cmd.active;
    // As cores vêm do tema do menu (o item sob o mouse, o desligado): uma
    // cor própria aqui deixaria o ícone escuro sobre o azul do 97.
    final bevel = t.component == ComponentStyle.bevel;
    items.add(
      MenuItemButton(
        leadingIcon: Icon(cmd.icon, size: t.density.icon - 2, fill: on ? 1 : 0),
        trailingIcon: on
            ? Icon(
                Symbols.check_rounded,
                size: t.density.icon - 4,
                color: bevel ? null : c.primary,
              )
            : shortcut == null
            ? null
            : Padding(
                padding: EdgeInsets.only(left: t.space.xl),
                child: Text(
                  shortcut,
                  style: t.font.body.copyWith(
                    color: cmd.enabled && !bevel ? c.onSurfaceVariant : null,
                    fontFamily: t.font.family,
                  ),
                ),
              ),
        onPressed: cmd.enabled
            ? () {
                commands.run(id);
                onRan?.call();
              }
            : null,
        child: Text(
          cmd.label,
          style: t.font.body.copyWith(fontFamily: t.font.family),
        ),
      ),
    );
  }
  if (items.isNotEmpty && items.last is Divider) items.removeLast();
  return items;
}

/// Um item de menu que não é um comando do registro (um idioma, um zoom),
/// com o mesmo desenho: o ícone, o texto e a marca de escolhido.
Widget plainMenuItem(
  BuildContext context,
  String label, {
  IconData? icon,
  bool checked = false,
  VoidCallback? onPressed,
}) {
  final t = QuillTokens.of(context);
  final c = t.colors;
  final bevel = t.component == ComponentStyle.bevel;
  return MenuItemButton(
    leadingIcon: icon == null
        ? SizedBox(width: t.density.icon - 2)
        : Icon(icon, size: t.density.icon - 2),
    trailingIcon: checked
        ? Icon(
            Symbols.check_rounded,
            size: t.density.icon - 4,
            color: bevel ? null : c.primary,
          )
        : null,
    onPressed: onPressed,
    child: Semantics(
      checked: checked ? true : null,
      child: Text(
        label,
        style: t.font.body.copyWith(fontFamily: t.font.family),
      ),
    ),
  );
}

/// Um botão que abre um menu de comandos: grande (um grupo recolhido da
/// faixa, com o nome do grupo) ou pequeno (o "mais" de um grupo).
class CommandMenuButton extends StatelessWidget {
  const CommandMenuButton({
    super.key,
    required this.commands,
    required this.ids,
    required this.icon,
    required this.label,
    this.big = false,
    this.showLabel = false,
    this.width,
    this.onRan,
  });

  final CommandRegistry commands;
  final List<String> ids;
  final IconData icon;
  final String label;
  final bool big;

  /// O ícone e o nome numa linha (o Compartilhar da fileira de abas).
  final bool showLabel;
  final double? width;
  final VoidCallback? onRan;

  @override
  Widget build(BuildContext context) {
    final enabled = ids.any((id) => commands[id]?.enabled ?? false);
    return MenuAnchor(
      onClose: onRan,
      menuChildren: commandMenuItems(context, commands, ids),
      builder: (context, controller, _) {
        void toggle() =>
            controller.isOpen ? controller.close() : controller.open();
        return big
            ? WBigButton(
                icon: icon,
                label: label,
                width: width,
                dropdown: true,
                onPressed: enabled ? toggle : null,
              )
            : showLabel
            ? WTextButton(
                icon: icon,
                label: label,
                tab: true,
                onPressed: enabled ? toggle : null,
              )
            : WButton(
                icon: icon,
                label: label,
                onPressed: enabled ? toggle : null,
              );
      },
    );
  }
}
