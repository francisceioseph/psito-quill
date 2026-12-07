import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../l10n/gen/app_localizations.dart';
import '../../../commands/command_registry.dart';
import '../../../document/document_controller.dart';
import '../../../document/search.dart' show findSeedFrom;
import '../../../document/workspace.dart';
import '../../../settings/settings.dart';
import '../../atoms/w_button.dart';
import '../../atoms/w_label.dart';
import '../../organisms/command_palette.dart';
import '../../organisms/doc_tabs.dart';
import '../../organisms/find_panel.dart';
import '../../organisms/styles_dialog.dart';
import '../../organisms/table_size_dialog.dart';
import 'flow_scope.dart';
import '../../../book/book_docs.dart';
import 'panels_controller.dart';

/// O que a pessoa abre ou escolhe na tela do editor e que precisa de
/// diálogo ou do painel Localizar: a busca única, o Localizar, o menu da
/// aba, a imagem, a tabela, os estilos e o Sobre.
///
/// Extract Class (Etapa 10): sem o `State`, só o que a página lhe dá.
class ViewFlows {
  ViewFlows({
    required this.workspace,
    required this.settings,
    required this.scope,
    required this.panels,
    required this.findKey,
    required this.commands,
    required this.backToDocument,
  });

  final Workspace workspace;
  final Settings settings;
  final FlowScope scope;
  final PanelsController panels;
  final GlobalKey<FindPanelState> findKey;
  final CommandRegistry Function() commands;
  final VoidCallback backToDocument;

  DocumentController get doc => workspace.doc;

  /// Abre o painel Localizar (ou lhe devolve o foco). [text] é o que a busca
  /// única manda ("Com opções", com o escopo [inBook]); sem ele, a seleção
  /// do documento semeia o campo quando chegar (M4).
  void openFind({required bool replace, String? text, bool? inBook}) {
    final panel = findKey.currentState;
    if (panels.find != null && panel != null) {
      // Já aberto: o texto da busca única troca o campo; a seleção, quando
      // chegar.
      if (panels.find != replace) panels.setReplace(replace);
      if (text != null) {
        panel.seed(text, inBook: inBook);
      } else {
        panel.focusField();
      }
    } else {
      panels.openFind(replace: replace, text: text, inBook: inBook);
    }
    if (text == null) _seedFromSelection();
  }

  /// A seleção do documento vai ao campo do painel, se é uma linha curta e
  /// se a pessoa não digitou nada enquanto o motor respondia.
  void _seedFromSelection() {
    if (!doc.hasSelection) return;
    Future<void> ask() async {
      final before = findKey.currentState?.text;
      if (before == null) return;
      final seed = findSeedFrom(await doc.selectedText());
      if (seed != null) findKey.currentState?.seed(seed, ifStill: before);
    }

    // O painel que acabou de abrir existe depois do quadro (o setState já
    // pediu um); o que já estava aberto, agora.
    if (findKey.currentState != null) {
      unawaited(ask());
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(ask()));
    }
  }

  void closeFind() {
    panels.closeFind();
    backToDocument();
  }

  /// A busca única (D-050): o texto e os comandos. "Com opções" abre o
  /// painel Localizar e substituir com o que foi digitado.
  ///
  /// Com um livro aberto, ela procura também nos outros capítulos (A4); a
  /// seleção do documento semeia o campo (M4).
  void openPalette() {
    final w = workspace;
    final seed = doc.hasSelection
        ? doc.selectedText().then(findSeedFrom)
        : null;
    unawaited(
      showCommandPalette(
        scope.context(),
        commands(),
        doc: doc,
        searchBook: w.book.isOpen
            ? (q) => w.searchBook(q, skipCurrent: true)
            : null,
        seed: seed,
        recentSearches: settings.recentSearches,
        recentCommands: settings.recentCommands,
        onRecent: _rememberChoice,
        onClearRecents: settings.clearPaletteRecents,
        bookDocs: switch ((w.book.book, w.book.dir)) {
          (final b?, final dir?) => bookDocs(b, dir),
          _ => const [],
        },
      ).then((choice) {
        switch (choice) {
          case null:
            backToDocument();
          case OpenFindOptions(:final query, :final inBook):
            openFind(replace: true, text: query, inBook: inBook);
          case GoToHit():
            backToDocument();
          case GoToBookHit(:final chapterId, :final hit):
            w.openBookHit(chapterId, hit);
            backToDocument();
          case OpenBookDoc(:final doc):
            unawaited(w.openPath(doc.path));
            backToDocument();
          case RunCommand() || UseSearch() || ClearRecents():
            break;
        }
      }),
    );
  }

  /// O que a busca única guarda como recente (B6): a ocorrência, o "Com
  /// opções" e o comando; nunca cada tecla.
  void _rememberChoice(SearchChoice choice, String query) {
    switch (choice) {
      case RunCommand(:final id):
        settings.addRecentCommand(id);
      case GoToHit() || GoToBookHit() || OpenFindOptions():
        settings.addRecentSearch(query);
      case UseSearch() || ClearRecents() || OpenBookDoc():
        break;
    }
  }

  /// O que o menu da aba escolheu (B4): tudo vai ao Workspace.
  void tabMenu(DocTab tab, TabMenuChoice choice) {
    final w = workspace;
    unawaited(switch (choice) {
      TabMenuChoice.close => w.closeTab(tab),
      TabMenuChoice.closeOthers => w.closeOthers(tab),
      TabMenuChoice.closeToTheRight => w.closeToTheRight(tab),
      TabMenuChoice.closeAll => w.closeAll(),
      TabMenuChoice.reopen => w.reopenClosed(),
      TabMenuChoice.copyPath => w.copyTabPath(tab),
      TabMenuChoice.showInFolder => w.showTabInFolder(tab),
    });
  }

  Future<void> insertImage() async {
    final path = await workspace.dialogs.pickImage(
      label: AppLocalizations.of(scope.context()).fileTypeImages,
    );
    if (path != null) doc.insertImage(path);
    backToDocument();
  }

  Future<void> insertTable() async {
    final size = await showTableSizeDialog(scope.context());
    if (size != null) doc.insertTable(size.$1, size.$2);
    backToDocument();
  }

  Future<void> newStyle() async {
    final name = await showNewStyleDialog(scope.context(), doc);
    if (name != null) doc.newStyleFromSelection(name);
    backToDocument();
  }

  Future<void> manageStyles() async {
    await showStylesDialog(scope.context(), doc, commands: commands());
    backToDocument();
  }

  void about() {
    final context = scope.context();
    final l10n = AppLocalizations.of(context);
    final version =
        RegExp(r'"ProductVersion":\s*"([^"]*)"')
            .firstMatch(doc.engineVersion)
            ?.group(1) ??
        '';
    unawaited(
      showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WLabel(l10n.appTitle, heading: true),
                const SizedBox(height: 12),
                WLabel(l10n.aboutText(version), maxLines: 3),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: WTextButton(
                    label: l10n.dialogClose,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ).then((_) => backToDocument()),
    );
  }
}
