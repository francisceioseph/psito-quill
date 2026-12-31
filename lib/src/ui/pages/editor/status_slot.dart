import 'dart:io';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../l10n/gen/app_localizations.dart';
import '../../../commands/commands_document.dart';
import '../../../commands/commands_view.dart';
import '../../../document/document_controller.dart';
import '../../../book/beats.dart';
import '../../../book/book.dart';
import '../../../book/book_controller.dart';
import '../../atoms/w_label.dart';
import '../../atoms/w_segmented.dart';
import '../../molecules/command_button.dart';
import '../../molecules/command_menu.dart';
import '../../organisms/file_panel.dart';
import '../../organisms/status_bar.dart';
import '../../book_doc_labels.dart';
import '../../style_labels.dart';
import '../../tokens/tokens.dart';
import 'slots_env.dart';

/// A barra de status: os campos, o que fica à direita e os menus de cada
/// campo (as palavras, o idioma, o zoom). Lê o controlador; não guarda nada.
class StatusSlot {
  StatusSlot(this.env);

  final SlotsEnv env;

  DocumentController get doc => env.doc;
  BookController get books => env.books;

  /// A barra, memoizada pela chave que a página calculou (D-037).
  Widget? statusBar(BuildContext context, Object statusKey) {
    if (!env.settings.statusBar) return null;
    final l10n = AppLocalizations.of(context);
    return env.memoized(
      'status',
      statusKey,
      () => StatusBar(
        progress: progress(l10n),
        fields: _fields(context, l10n),
        trailing: _trailing(context, l10n),
      ),
    );
  }

  List<StatusField> _fields(BuildContext context, AppLocalizations l10n) {
    final commands = env.commands();
    return [
      StatusField(
        statusText(l10n),
        tone: statusTone(),
        flex: true,
        // O nome basta para ler; o caminho inteiro fica na dica (D-119).
        tooltip: doc.isOpen ? doc.path : null,
      ),
      // Enquanto uma IA estiver ligada, a barra diz (D-155).
      if (env.workspace.ai?.connected ?? false)
        StatusField(
          env.workspace.ai!.suggesting ? l10n.aiStatusSuggest : l10n.aiStatus,
          icon: Symbols.smart_toy_rounded,
          tooltip: l10n.aiStatusTip,
          tone: WLabelTone.normal,
          onTap: env.actions.manageAi,
        ),
      if (env.workspace.ai?.proposals.waiting case final n? when n > 0)
        StatusField(
          l10n.aiStatusProposals(n),
          icon: Symbols.account_tree_rounded,
          tooltip: l10n.aiStatusProposalsTip,
          tone: WLabelTone.normal,
          onTap: env.actions.showAiProposals,
        ),
      if (doc.isOpen) ...[
        if (doc.page case (final page, final pages))
          StatusField(
            l10n.statusPage(page, pages),
            tooltip: l10n.outlineTitle,
            onTap: env.actions.toggleOutline,
            priority: 1,
          ),
        if (doc.wordCount case final w?)
          StatusField(
            w.selection
                ? l10n.statusWordsSelected(w.words)
                : _ofKind(l10n, l10n.statusWords(w.words)),
            tooltip: l10n.statusWordsTip,
            menu: wordsMenu,
            priority: 1,
          ),
        // O livro inteiro (D-071): o que está no livro.json, com o
        // capítulo da tela pelo que o motor conta agora.
        if (books.isOpen && env.bookFlows.currentChapter != null)
          StatusField(
            l10n.statusBookWords(
              MaterialLocalizations.of(context)
                  .formatDecimal(env.bookFlows.bookWordsNow),
            ),
            tooltip: l10n.statusBookWordsTip,
            onTap: env.actions.toggleBinder,
            priority: 2,
          ),
        ...goalFields(context, l10n),
        // Um rascunho, uma referência ou uma nota não contam no livro nem
        // na meta (D-113, D-114, o defeito 4).
        if (_outsideManuscript)
          StatusField(
            l10n.statusOutsideGoal,
            tooltip: l10n.draftBanner,
            priority: 2,
          ),
        // As batidas do capítulo da tela (D-112); o clique abre o painel.
        if (beatCountLabel(env.plan.currentPlanNode) case final beats?)
          StatusField(
            l10n.statusBeats(beats),
            tooltip: l10n.statusBeatsTooltip,
            onTap: env.plan.toggleBeats,
            priority: 2,
          ),
        if (doc.language case final lang?)
          StatusField(
            lang.tag == '-' ? l10n.languageNone : lang.name,
            icon: Symbols.spellcheck_rounded,
            tooltip: l10n.statusLanguageTip,
            menu: doc.canEdit ? languageMenu : null,
            priority: 2,
          ),
        if (doc.readOnly)
          StatusField(
            l10n.statusReadOnly,
            tone: WLabelTone.normal,
            priority: 2,
          ),
        if (doc.modified)
          StatusField(
            l10n.statusModified,
            tooltip: commands.tooltipOf(CommandIds.save),
            onTap: () => commands.run(CommandIds.save),
            priority: 2,
          ),
        if (doc.paragraphStyleId case final s?)
          StatusField(
            styleLabel(l10n, s),
            tooltip: l10n.ribbonStyles,
            onTap: env.actions.toggleStylesPanel,
            priority: 3,
          ),
      ],
    ];
  }

  List<Widget> _trailing(BuildContext context, AppLocalizations l10n) {
    final commands = env.commands();
    final t = QuillTokens.of(context);
    return [
      if (env.showMemory) ...[
        MemoryLabel(format: l10n.statusMemory),
        SizedBox(width: t.space.md),
      ],
      if (doc.isOpen) ...[
        WSegmented<EditMode>(
          label: l10n.modeLabel,
          segments: [
            WSegment(
              EditMode.editing,
              l10n.modeEditing,
              icon: Symbols.edit_rounded,
              iconOnly: true,
            ),
            WSegment(
              EditMode.review,
              l10n.modeReview,
              icon: Symbols.rate_review_rounded,
              iconOnly: true,
            ),
            WSegment(
              EditMode.reading,
              l10n.modeReading,
              icon: Symbols.chrome_reader_mode_rounded,
              iconOnly: true,
            ),
          ],
          selected: env.actions.editMode,
          onChanged: env.actions.setEditMode,
          compact: true,
        ),
        SizedBox(width: t.space.md),
        WSegmented<String>(
          label: l10n.layoutLabel,
          segments: [
            WSegment(
              'uma',
              l10n.layoutSingle,
              icon: Symbols.description_rounded,
              iconOnly: true,
            ),
            WSegment(
              'varias',
              l10n.layoutMulti,
              icon: Symbols.view_module_rounded,
              iconOnly: true,
            ),
            WSegment(
              'livro',
              l10n.layoutBook,
              icon: Symbols.menu_book_rounded,
              iconOnly: true,
            ),
          ],
          selected: env.settings.pageLayout,
          onChanged: (v) => env.settings.pageLayout = v,
          compact: true,
        ),
        SizedBox(width: t.space.md),
      ],
      if (doc.isOpen)
        ZoomControl(
          zoom: doc.zoom,
          percentLabel: l10n.zoomPercent,
          zoomOut: CommandButton(commands: commands, id: CommandIds.zoomOut),
          zoomIn: CommandButton(commands: commands, id: CommandIds.zoomIn),
          menu: zoomMenu,
          menuTooltip: l10n.statusZoomTip,
        ),
    ];
  }

  /// O progresso do motor no rodapé (D-066): abrir (com os números que o
  /// motor manda), salvar (sem número) ou um trabalho de fundo.
  Widget? progress(AppLocalizations l10n) {
    final label = switch (doc.holdsInput ? null : doc.busy) {
      BusyKind.opening => l10n.busyOpening,
      BusyKind.saving => l10n.busySaving,
      BusyKind.working => l10n.busyWorkingChapters,
      // O nome que o motor dá ("Carregando: "), sem os dois-pontos.
      null => switch (doc.backgroundTask?.replaceAll(RegExp(r'[:\s]+$'), '')) {
        null => null,
        '' => l10n.busyWorking,
        final task => task,
      },
    };
    if (label == null) return null;
    return StatusProgress(
      label: label,
      percent: doc.progress,
      percentLabel: l10n.zoomPercent,
    );
  }

  /// O documento da tela é do livro, mas fora do manuscrito.
  bool get _outsideManuscript => switch (books.docAt(doc.path)?.kind) {
    BookDocKind.draft || BookDocKind.reference || BookDocKind.note => true,
    _ => false,
  };

  /// As palavras com o tipo do documento: "Nota · 214 palavras".
  String _ofKind(AppLocalizations l10n, String words) =>
      switch (books.docAt(doc.path)?.kind) {
        BookDocKind.draft => l10n.statusDraftWords(words),
        BookDocKind.reference => l10n.statusReferenceWords(words),
        BookDocKind.note => l10n.statusNoteWords(words),
        _ => words,
      };

  /// A meta do dia e a da sessão na barra de status (D-083); o clique abre
  /// as metas.
  List<StatusField> goalFields(BuildContext context, AppLocalizations l10n) {
    final book = books.book;
    if (book == null) return const [];
    final today = env.bookFlows.writtenToday;
    if (today == null) return const [];
    final m = MaterialLocalizations.of(context);
    final session = books.sessionGoal;
    return [
      if (book.goals.daily case final goal?)
        StatusField(
          l10n.statusGoalToday(m.formatDecimal(today), m.formatDecimal(goal)),
          tone: today >= goal ? WLabelTone.normal : WLabelTone.muted,
          tooltip: l10n.statusGoalTodayTip,
          onTap: env.bookFlows.showGoals,
          priority: 2,
        ),
      if (session != null)
        StatusField(
          l10n.statusGoalSession(
            m.formatDecimal(books.sessionWritten(today) ?? 0),
            m.formatDecimal(session),
          ),
          tooltip: l10n.goalsSession,
          onTap: env.bookFlows.showGoals,
          priority: 3,
        ),
    ];
  }

  // ------------------------------------- os menus da barra de status --

  /// As estatísticas: páginas, palavras, caracteres.
  List<Widget> wordsMenu(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final w = doc.wordCount;
    final m = MaterialLocalizations.of(context);
    return [
      if (doc.page case (_, final pages))
        StatusInfoRow(l10n.statusInfoPages, '$pages'),
      if (w != null) ...[
        StatusInfoRow(
          w.selection ? l10n.statusInfoSelected : l10n.statusInfoWords,
          m.formatDecimal(w.words),
        ),
        StatusInfoRow(l10n.statusInfoCharacters, m.formatDecimal(w.characters)),
      ],
      const Divider(),
      plainMenuItem(
        context,
        l10n.statusMoreInfo,
        icon: Symbols.info_rounded,
        onPressed: () => env.openFile(FileSection.info),
      ),
    ];
  }

  /// O idioma da seleção (ou do parágrafo): os que têm ortografia
  /// instalada, sem verificação, o do estilo, e a ortografia ao digitar.
  List<Widget> languageMenu(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final current = doc.language?.tag;
    return [
      StatusInfoRow(
        doc.hasSelection
            ? l10n.languageForSelection
            : l10n.languageForParagraph,
        '',
      ),
      for (final l in doc.languages)
        plainMenuItem(
          context,
          l.name,
          checked: l.tag == current,
          onPressed: () => doc.setLanguage(l.name),
        ),
      plainMenuItem(
        context,
        l10n.languageNone,
        icon: Symbols.block_rounded,
        checked: current == '-',
        onPressed: () => doc.setLanguage(null),
      ),
      plainMenuItem(
        context,
        l10n.languageReset,
        icon: Symbols.restart_alt_rounded,
        onPressed: () => doc.setLanguage(null, reset: true),
      ),
      const Divider(),
      ...commandMenuItems(context, env.commands(), [CommandIds.spellOnline]),
    ];
  }

  /// O zoom: as medidas comuns e os ajustes.
  List<Widget> zoomMenu(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = (doc.zoom * 100).round();
    return [
      for (final p in const [50, 75, 100, 125, 150, 200])
        plainMenuItem(
          context,
          l10n.zoomPercent(p),
          checked: p == now,
          onPressed: () => doc.setZoom(p / 100),
        ),
      const Divider(),
      ...commandMenuItems(context, env.commands(), [
        ViewCommandIds.fitWidth,
        ViewCommandIds.fitPage,
      ]),
    ];
  }

  WLabelTone statusTone() =>
      doc.message is ErrorMessage ||
          doc.message is OpenFailedMessage ||
          doc.kitStatus == KitStatus.failed
      ? WLabelTone.danger
      : WLabelTone.muted;

  /// "Livro — Capítulo", se [path] é um documento do livro aberto.
  String? _bookName(AppLocalizations l10n, String path) =>
      switch (bookDocTitle(l10n, books.docAt(path))) {
        null => null,
        final title => l10n.bookChapterName(books.book!.title, title),
      };

  String statusText(AppLocalizations l10n) {
    if (doc.kitStatus == KitStatus.starting) return l10n.statusStarting;
    if (doc.kitStatus == KitStatus.failed) {
      final m = doc.message;
      return l10n.statusEngineFailed(m is ErrorMessage ? m.detail : '');
    }
    return switch (doc.message) {
      SavedMessage(:final path) => l10n.statusSaved(
        _bookName(l10n, path) ?? path,
      ),
      ErrorMessage(:final detail) => l10n.statusError(detail),
      OpenFailedMessage(:final path, :final detail) => l10n.statusOpenFailed(
        path.isEmpty ? l10n.untitled : File(path).uri.pathSegments.last,
        detail,
      ),
      NoticeMessage(:final text) => text,
      null => switch (doc.docStatus) {
        DocStatus.opening => l10n.statusOpening,
        DocStatus.none || DocStatus.failed => l10n.statusNoDocument,
        DocStatus.open => switch (doc.path) {
          null => l10n.untitled,
          final p => _bookName(l10n, p) ?? File(p).uri.pathSegments.last,
        },
      },
    };
  }
}
