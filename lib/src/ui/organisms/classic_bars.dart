// O tema Clássico 97: a barra de menus completa e as barras de ferramentas
// Padrão e Formatação, no lugar da faixa. Os menus saem de `editorMenus`, e
// cada item é um comando do registro, com o atalho do jogo atual ao lado.
//
// Alt abre a barra de menus pelo teclado (o MenuBar do Flutter cuida das
// setas e do Esc).
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../commands/command_registry.dart';
import '../../commands/commands_document.dart';
import '../../commands/commands_view.dart';
import '../../commands/menus.dart';
import '../../document/document_controller.dart';
import '../atoms/w_separator.dart';
import '../molecules/color_buttons.dart';
import '../molecules/command_button.dart';
import '../molecules/font_fields.dart';
import '../molecules/paragraph_style_field.dart';
import '../tokens/tokens.dart';

class ClassicMenuBar extends StatelessWidget {
  const ClassicMenuBar({
    super.key,
    required this.commands,
    required this.onRan,
    this.extraMenus = const [],
    this.trailing,
  });

  final CommandRegistry commands;
  final VoidCallback onRan;

  /// Itens a mais no fim do menu Exibir (os temas, que dependem da página).
  final List<Widget> extraMenus;

  /// O que fica na ponta direita (o sino, D-168).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: commands,
      builder: (context, _) => Container(
        width: double.infinity,
        color: t.colors.surface,
        alignment: Alignment.centerLeft,
        // Numa janela estreita (ou com a interface grande) os menus não cabem:
        // rolam de lado, como as barras de ferramentas.
        child: Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: MenuBar(
                  children: [
                    for (final m in editorMenus(
                      l10n,
                      plugins: commands.pluginCommandIds,
                    ))
                      SubmenuButton(
                        menuChildren: [
                          ..._entries(context, m),
                          if (m.title == l10n.menuView) ...extraMenus,
                        ],
                        child: Text(m.title),
                      ),
                  ],
                ),
              ),
            ),
            if (trailing case final end?)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: t.space.sm),
                child: end,
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _entries(BuildContext context, MenuSpec menu) => [
    for (final item in menu.items)
      switch (item) {
        final String id => _item(context, id),
        final MenuSpec submenu => SubmenuButton(
          // O vão do ícone, para o nome alinhar com o dos outros itens.
          leadingIcon: const SizedBox(width: 16),
          menuChildren: _entries(context, submenu),
          child: Text(submenu.title),
        ),
        _ => const Divider(height: 8),
      },
  ];

  Widget _item(BuildContext context, String id) {
    final c = commands[id];
    if (c == null) return const SizedBox.shrink();
    // As cores vêm do tema do menu (o item sob o mouse, o desligado).
    return MenuItemButton(
      leadingIcon: c.isActive != null
          ? Icon(c.active ? Symbols.check_rounded : null, size: 16)
          : Icon(c.icon, size: 16),
      shortcut: commands.shortcutOf(id),
      onPressed: c.enabled
          ? () {
              commands.run(id);
              onRan();
            }
          : null,
      child: Text(c.label),
    );
  }
}

/// As barras Padrão e Formatação, uma embaixo da outra.
class ClassicToolbars extends StatelessWidget {
  const ClassicToolbars({
    super.key,
    required this.commands,
    required this.doc,
    required this.onRan,
    this.recentFonts = const [],
    this.onFontUsed,
  });

  final CommandRegistry commands;
  final DocumentController doc;
  final VoidCallback onRan;
  final List<String> recentFonts;
  final ValueChanged<String>? onFontUsed;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final l10n = AppLocalizations.of(context);
    Widget cmd(String id) =>
        CommandButton(commands: commands, id: id, onRan: onRan);
    Widget bar(String name, List<Widget> children) => Semantics(
      container: true,
      label: name,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          horizontal: t.space.md,
          vertical: t.space.sm,
        ),
        decoration: BoxDecoration(
          color: t.colors.surface,
          border: Border(
            top: BorderSide(color: t.colors.bevelLight),
            bottom: BorderSide(color: t.colors.bevelDark),
          ),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          // O respiro entre os botões (D-110): sem ele, eles se encostam.
          child: Row(spacing: t.space.xs, children: children),
        ),
      ),
    );
    return ListenableBuilder(
      listenable: commands,
      builder: (context, _) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          bar(l10n.toolbarStandard, [
            cmd(CommandIds.newDocument),
            cmd(CommandIds.open),
            cmd(CommandIds.save),
            const WSeparator(),
            cmd(CommandIds.cut),
            cmd(CommandIds.copy),
            cmd(CommandIds.paste),
            const WSeparator(),
            cmd(CommandIds.undo),
            cmd(CommandIds.redo),
            const WSeparator(),
            cmd(ViewCommandIds.find),
            cmd(ViewCommandIds.insertTable),
            cmd(ViewCommandIds.insertImage),
            const WSeparator(),
            cmd(CommandIds.spellOnline),
            cmd(CommandIds.formattingMarks),
            cmd(ViewCommandIds.inspector),
            const WSeparator(),
            cmd(CommandIds.zoomOut),
            cmd(CommandIds.zoomIn),
          ]),
          bar(l10n.toolbarFormatting, [
            ParagraphStyleField(doc: doc, onRan: onRan, width: 150),
            SizedBox(width: t.space.xs),
            FontNameField(
              doc: doc,
              onRan: onRan,
              width: 150,
              recent: recentFonts,
              onFontUsed: onFontUsed,
            ),
            SizedBox(width: t.space.xs),
            FontSizeField(doc: doc, onRan: onRan, width: 60),
            const WSeparator(),
            cmd(CommandIds.bold),
            cmd(CommandIds.italic),
            cmd(CommandIds.underline),
            const WSeparator(),
            cmd(CommandIds.alignLeft),
            cmd(CommandIds.alignCenter),
            cmd(CommandIds.alignRight),
            cmd(CommandIds.justify),
            const WSeparator(),
            cmd(CommandIds.numbering),
            cmd(CommandIds.bullets),
            cmd(CommandIds.indentLess),
            cmd(CommandIds.indentMore),
            const WSeparator(),
            HighlightButton(doc: doc, onRan: onRan),
            FontColorButton(doc: doc, onRan: onRan),
            ParagraphBackgroundButton(doc: doc, onRan: onRan),
          ]),
        ],
      ),
    );
  }
}
