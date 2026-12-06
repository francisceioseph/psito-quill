import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../l10n/gen/app_localizations.dart';
import '../../../commands/command_registry.dart';
import '../../../settings/settings.dart';
import '../../theme_labels.dart';
import '../../tokens/themes/families.dart';

/// Os temas como comandos (a paleta e o menu Exibir do tema 97 os mostram).
const themeFamilyPrefix = 'tema.familia.';
const themeModePrefix = 'tema.modo.';

/// Os temas na paleta e nos atalhos: uma família ou um modo por comando
/// (D-105). Função de registro, como as outras `register*Commands`.
void registerThemeCommands(
  CommandRegistry registry,
  AppLocalizations l10n,
  Settings s,
) {
  void add(
    String id,
    String label, {
    required VoidCallback run,
    required bool Function() isActive,
  }) => registry.register(
    Command(
      id: id,
      label: label,
      icon: Symbols.palette_rounded,
      run: run,
      isActive: isActive,
    ),
  );
  for (final (id, label) in themeFamilyChoices(l10n)) {
    add(
      '$themeFamilyPrefix$id',
      label,
      run: () => s.themeFamily = id,
      isActive: () => s.themeFamily == id,
    );
  }
  for (final (mode, label) in [
    (QuillThemeMode.claro, l10n.commandLightMode),
    (QuillThemeMode.escuro, l10n.commandDarkMode),
    (QuillThemeMode.sistema, l10n.themeSystem),
  ]) {
    add(
      '$themeModePrefix${mode.name}',
      label,
      run: () => s.themeMode = mode,
      isActive: () => s.themeMode == mode,
    );
  }
}

/// O Exibir › Tema do Clássico: as famílias e, abaixo, os modos, com os
/// nomes curtos (o submenu já diz que são do tema).
Widget themeMenu(CommandRegistry commands, AppLocalizations l10n) {
  MenuItemButton item(String id, String label) {
    final c = commands.all.firstWhere((c) => c.id == id);
    return MenuItemButton(
      leadingIcon: Icon(c.active ? Symbols.check_rounded : null, size: 16),
      onPressed: c.run,
      child: Text(label),
    );
  }

  return SubmenuButton(
    menuChildren: [
      for (final (id, label) in themeFamilyChoices(l10n))
        item('$themeFamilyPrefix$id', label),
      const Divider(),
      for (final (mode, label) in themeModeChoices(l10n))
        item('$themeModePrefix${mode.name}', label),
    ],
    child: Text(l10n.menuTheme),
  );
}
