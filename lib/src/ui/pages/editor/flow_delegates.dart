import 'dart:async';

import '../../../document/document_controller.dart';
import 'ai_flows.dart';
import 'document_flows.dart';
import '../../organisms/file_panel.dart' show FileSection;
import '../../organisms/preferences_view.dart' show PreferencesSection;
import 'layout_flows.dart';
import 'panels_controller.dart';

/// Os comandos da página que só repassam a um fluxo de diálogo (o PDF, a
/// impressão, os links, os modelos, a página e o parágrafo). Saíram do
/// estado da página para ela caber nas 700 linhas (D-107): a página dá os
/// dois fluxos, e este mixin implementa o resto do `PageActions`.
mixin FlowDelegates {
  DocumentFlows get documentFlows;
  LayoutFlows get layoutFlows;
  PanelsController get panels;
  AiFlows get aiFlows;

  void openFilePanel() => panels.openFile(null);
  void managePlugins() =>
      panels.openFile(FileSection.preferences, PreferencesSection.plugins);
  void manageAi() =>
      panels.openFile(FileSection.preferences, PreferencesSection.ai);
  void showAiProposals() => unawaited(aiFlows.showProposals());
  bool get hasAi => aiFlows.available;

  void exportPdf() => unawaited(documentFlows.exportPdf());
  void printDocument() => unawaited(documentFlows.printDocument());
  void openThesaurus() => unawaited(documentFlows.openThesaurus());
  void editLink() => unawaited(documentFlows.editLink());
  void openLink(DocLink link) => unawaited(documentFlows.openLink(link));
  void newFromTemplate() => unawaited(documentFlows.newFromTemplate());
  void saveAsTemplate() => unawaited(documentFlows.saveAsTemplate());
  void saveBookTemplate() => unawaited(documentFlows.saveBookTemplate());
  void pickSymbol(bool emoji) => unawaited(documentFlows.pickSymbol(emoji));

  void watermark() => unawaited(layoutFlows.watermark());
  void pageSize() => unawaited(layoutFlows.pageSize());
  void pageMargins() => unawaited(layoutFlows.pageMargins());
  void pageColor() => unawaited(layoutFlows.pageColor());
  void imageSize() => unawaited(layoutFlows.imageSize());
  void paragraphDialog() => unawaited(layoutFlows.paragraphDialog());
  void bookmarks() => unawaited(layoutFlows.bookmarks());
  void crossReference() => unawaited(layoutFlows.crossReference());
}
