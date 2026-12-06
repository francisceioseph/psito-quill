// Quais comandos a faixa monta e quais o Clássico 97 alcança (C9.1). Em vez de
// procurar tipos de widget, um registro que anota cada consulta: assim nenhum
// jeito novo de montar um botão escapa da conta.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/l10n/gen/app_localizations.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/commands/command_registry.dart';
import 'package:psito_quill/src/commands/menus.dart';
import 'package:psito_quill/src/ui/organisms/classic_bars.dart';
import 'package:psito_quill/src/ui/organisms/ribbon.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import '../widget/helpers.dart';
import 'harness.dart';

/// O registro que anota os ids que a tela pediu.
class RecordingRegistry extends CommandRegistry {
  RecordingRegistry(CommandRegistry base) {
    base.all.forEach(register);
  }

  final asked = <String>{};

  @override
  Command? operator [](String id) {
    asked.add(id);
    return super[id];
  }
}

class CommandUsage {
  CommandUsage(this.ribbon, this.classic, this._commands);

  /// Os ids que alguma aba da faixa monta.
  final Set<String> ribbon;

  /// Os ids dos menus e das barras do Clássico.
  final Set<String> classic;

  final CommandRegistry _commands;

  String labelOf(String id) => _commands[id]?.label ?? '(sem registro)';
}

/// Monta o editor, com uma tabela e uma imagem escolhidas (para as abas
/// contextuais), e depois a faixa aba por aba e as barras do Clássico.
Future<CommandUsage> readCommandUsage(WidgetTester tester, Harness h) async {
  // Larga o bastante para a faixa não recolher nenhum grupo.
  await tester.binding.setSurfaceSize(const Size(2600, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  h.settings.inspector = false;
  await tester.pumpWidget(
    QuillApp(
      workspace: h.workspace,
      settings: h.settings,
      window: h.window,
      showMemory: false,
    ),
  );
  h.doc.open('/livro/cap.odt');
  await tester.pumpAndSettle();
  h.kit
    ..uno('.uno:InsertTable')
    ..uno('.uno:InsertGraphic');
  await tester.pumpAndSettle();

  final live = tester.widget<Ribbon>(find.byType(Ribbon)).commands;

  final ribbon = RecordingRegistry(live);
  for (final tab in RibbonTab.values) {
    await tester.pumpWidget(
      themed(
        Align(
          alignment: Alignment.topLeft,
          child: Ribbon(
            commands: ribbon,
            doc: h.doc,
            fileOpen: false,
            tab: tab,
            onFile: () {},
            onTab: (_) {},
            onRan: () {},
            onSearch: () {},
            onStylesPanel: () {},
            onToggleCollapsed: () {},
          ),
        ),
        themeById('claro'),
        locale: const Locale('pt', 'BR'),
      ),
    );
    await tester.pumpAndSettle();
  }

  final bars = RecordingRegistry(live);
  await tester.pumpWidget(
    themed(
      ClassicToolbars(commands: bars, doc: h.doc, onRan: () {}),
      themeById('classico97'),
      locale: const Locale('pt', 'BR'),
    ),
  );
  await tester.pumpAndSettle();
  final l10n = await AppLocalizations.delegate.load(const Locale('pt'));

  return CommandUsage(
    {
      for (final id in ribbon.asked)
        if (ribbon.all.any((c) => c.id == id)) id,
    },
    {
      for (final menu in editorMenus(l10n)) ...menu.items.nonNulls,
      ...bars.asked,
    },
    live,
  );
}
