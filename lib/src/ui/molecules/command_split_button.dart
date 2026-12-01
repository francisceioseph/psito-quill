// O botão dividido (M2 e M3, D-101): a parte grande roda o comando (o Colar,
// Ctrl+V), e a seta ao lado abre um menu de comandos (o "Colar" e o "Colar
// sem formatação"), como no Word. Lê só os tokens; a seta tem nome para o
// leitor de tela, e as duas partes são focáveis pelo teclado (são átomos).
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../commands/command_registry.dart';
import '../atoms/w_button.dart';
import '../tokens/tokens.dart';
import 'command_button.dart';
import 'command_menu.dart';

class CommandSplitButton extends StatelessWidget {
  const CommandSplitButton({
    super.key,
    required this.commands,
    required this.id,
    required this.menu,
    required this.menuLabel,
    this.big = false,
    this.width,
    this.onRan,
  });

  final CommandRegistry commands;

  /// O comando da parte grande.
  final String id;

  /// Os comandos do menu da seta.
  final List<String> menu;

  /// O nome da seta ("Mais formas de colar").
  final String menuLabel;

  /// O botão grande da faixa (o ícone em cima do nome), ou o pequeno.
  final bool big;

  /// A largura da parte grande, sem a seta.
  final double? width;
  final VoidCallback? onRan;

  /// A largura da seta, que a faixa soma à do botão.
  static double arrowWidthOf(QuillTokens t) => t.density.icon;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final c = commands[id];
    if (c == null) return const SizedBox.shrink();
    final main = big
        ? WBigButton(
            icon: c.icon,
            label: c.label,
            width: width,
            tooltip: commands.tooltipOf(id),
            onPressed: c.enabled
                ? () {
                    commands.run(id);
                    onRan?.call();
                  }
                : null,
          )
        : CommandButton(commands: commands, id: id, onRan: onRan);
    final enabled = menu.any((m) => commands[m]?.enabled ?? false);
    final arrow = MenuAnchor(
      onClose: onRan,
      menuChildren: commandMenuItems(context, commands, menu),
      builder: (context, controller, _) => WControlSurface(
        tooltip: menuLabel,
        selected: false,
        height: big ? t.density.control * 2 + t.space.sm : null,
        onPressed: enabled
            ? () => controller.isOpen ? controller.close() : controller.open()
            : null,
        semantics: (child) => Semantics(
          container: true,
          button: true,
          enabled: enabled,
          label: menuLabel,
          child: child,
        ),
        child: Icon(
          Symbols.expand_more_rounded,
          size: t.density.icon - 4,
          color: enabled
              ? t.colors.onSurfaceVariant
              : t.colors.onSurface.withValues(alpha: 0.38),
        ),
      ),
    );
    // A superfície tem a largura mínima da altura (um botão quadrado): a
    // seta é uma tira estreita, presa na largura que a faixa conta.
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        main,
        SizedBox(width: arrowWidthOf(t), child: arrow),
      ],
    );
  }
}
