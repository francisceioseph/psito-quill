import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart' show Localizations;

import '../../../../l10n/gen/app_localizations.dart';
import '../../../book/notes.dart' show parseQuillLink;
import '../../../document/document_controller.dart';
import '../../../document/search.dart' show findSeedFrom;
import '../../../document/templates.dart';
import '../../../document/thesaurus.dart';
import '../../../document/workspace.dart';
import '../../../settings/settings.dart';
import '../../organisms/emoji_dialog.dart';
import '../../organisms/page_dialogs.dart';
import '../../organisms/templates_dialog.dart';
import '../../organisms/thesaurus_dialog.dart';
import 'flow_scope.dart';

/// Os fluxos do documento que pedem uma janela: exportar, imprimir, links,
/// modelos e o caractere especial. Cada um pergunta, espera e só então mexe
/// no documento (Extract Class: saiu do estado da página).
class DocumentFlows {
  DocumentFlows({
    required this.workspace,
    required this.scope,
    required this.documentName,
    required this.settings,
  });
  final Settings settings;

  final Workspace workspace;
  final FlowScope scope;

  /// O nome mostrado do documento (o capítulo, a cópia recuperada…).
  final String Function(AppLocalizations l10n) documentName;

  DocumentController get _doc => workspace.doc;

  Future<void> exportPdf() async {
    final l10n = AppLocalizations.of(scope.context());
    final current = _doc.path;
    final name = current == null
        ? l10n.untitled
        : File(current).uri.pathSegments.last
              .replaceFirst(RegExp(r'\.[^.]*$'), '');
    final target = await workspace.dialogs.pickExportPdf(
      suggestedName: '$name.pdf',
      initialDirectory: current == null ? null : File(current).parent.path,
      label: l10n.exportPdfFilter,
    );
    if (target == null || !scope.mounted()) return;
    final ok = await _doc.exportPdf(target);
    if (!scope.mounted()) return;
    _doc.notice(
      ok ? l10n.noticeExported(target) : l10n.noticeExportFailed,
      failed: !ok,
    );
  }

  Future<void> printDocument() async {
    final l10n = AppLocalizations.of(scope.context());
    final result = await _doc.printDocument(documentName(l10n));
    if (!scope.mounted()) return;
    switch (result.outcome) {
      case PrintOutcome.sent:
        _doc.notice(l10n.noticePrinted);
      case PrintOutcome.cancelled:
        break;
      case PrintOutcome.failed:
        _doc.notice(
          result.error == 'sem-pdf'
              ? l10n.noticePrintNoPdf
              : l10n.noticePrintFailed(result.error),
          failed: true,
        );
    }
  }

  /// Os sinônimos (D-124) da seleção ou da palavra do cursor.
  Future<void> openThesaurus() async {
    if (!_doc.canEdit || _doc.busy != null) return;
    final selected = _doc.hasSelection;
    final language =
        _doc.language?.tag ??
        Localizations.localeOf(scope.context()).toLanguageTag();
    final text = await _doc.wordAtCursor();
    if (!scope.mounted()) return;
    // Só uma palavra ou uma expressão numa linha: o ponto que o motor
    // seleciona no fim da frase e um trecho de vários parágrafos, não.
    final original =
        text != null && hasLetter(text) && findSeedFrom(text) != null
        ? text
        : '';
    final synonym = await showThesaurusDialog(
      scope.context(),
      word: original.trim(),
      lookup: (word) => findSynonyms(word, language),
    );
    if (synonym != null) {
      _doc.replaceWord(fitSynonym(original, synonym));
    } else if (!selected) {
      // A palavra foi o Quill que selecionou: sem isto, a próxima letra a
      // apagaria.
      _doc.dropSelection();
    }
    if (scope.mounted()) scope.focusDocument();
  }

  Future<void> editLink() async {
    final current = _doc.link;
    final answer = await showLinkDialog(
      scope.context(),
      text: current?.text ?? '',
      url: current?.url ?? '',
    );
    if (answer == null || !scope.mounted()) return;
    _doc.insertLink(answer.$1, answer.$2);
    scope.focusDocument();
  }

  Future<void> openLink(DocLink link) async {
    // Uma ligação do livro (D-114, o caminho (a) da sonda e13-link): abre a
    // nota ou o capítulo numa aba, sem perguntar; só esse esquema interno.
    if (parseQuillLink(link.url) != null) {
      if (!workspace.openQuillLink(link.url)) {
        _doc.notice(AppLocalizations.of(scope.context()).noteLinkMissing);
      }
      return;
    }
    // Só a web e o e-mail: um `file:` levaria o xdg-open a rodar um script
    // ou um .desktop do disco.
    final scheme = Uri.tryParse(link.url.trim())?.scheme.toLowerCase();
    if (!const {'http', 'https', 'mailto'}.contains(scheme)) {
      _doc.notice(AppLocalizations.of(scope.context()).noticeLinkScheme);
      return;
    }
    if (!scope.mounted() || !await confirmOpenLink(scope.context(), link.url)) {
      return;
    }
    // O sistema abre (o navegador, o leitor de e-mail): só depois do "Abrir".
    try {
      await Process.start('xdg-open', [
        link.url,
      ], mode: ProcessStartMode.detached);
    } on ProcessException {
      // Sem o xdg-open: nada a fazer.
    }
  }

  Future<void> newFromTemplate() async {
    final l10n = AppLocalizations.of(scope.context());
    final path = await showNewFromTemplateDialog(
      scope.context(),
      templates: workspace.templates(),
      folder: templatesDir(),
    );
    if (path == null || !scope.mounted()) return;
    if (!await workspace.newFromTemplate(path)) {
      _doc.notice(l10n.templatesOpenFailed, failed: true);
    }
  }

  Future<void> saveAsTemplate() async {
    final l10n = AppLocalizations.of(scope.context());
    final folder = templatesDir();
    final file = await showSaveTemplateDialog(scope.context(), folder: folder);
    if (file == null || !scope.mounted()) return;
    final ok = await workspace.saveStylesAsTemplate('${folder.path}/$file');
    _doc.notice(
      ok
          ? l10n.templatesSaved(file.substring(0, file.length - 4))
          : l10n.templatesSaveFailed,
      failed: !ok,
    );
  }

  Future<void> saveBookTemplate() async {
    final l10n = AppLocalizations.of(scope.context());
    final ok = await workspace.saveBookTemplate();
    if (scope.mounted()) {
      _doc.notice(
        ok ? l10n.templatesBookSaved : l10n.templatesSaveFailed,
        failed: !ok,
      );
    }
  }

  Future<void> pickSymbol(bool emoji) async {
    final context = scope.context();
    final char = await (emoji
        ? showEmojiPicker(context, settings)
        : showSpecialCharacters(context));
    if (char == null || !scope.mounted()) return;
    _doc.insertText(char);
    scope.focusDocument();
  }
}
