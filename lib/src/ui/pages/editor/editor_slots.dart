import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../l10n/gen/app_localizations.dart';
import '../../../book/book.dart';
import '../../../book/book_controller.dart';
import '../../../commands/commands_plan.dart';
import '../../../commands/commands_view.dart';
import '../../../document/document_controller.dart';
import '../../atoms/w_label.dart';
import '../../atoms/w_button.dart';
import '../../molecules/info_banner.dart';
import '../../molecules/notice_bell.dart';
import '../../organisms/beats_panel.dart';
import '../../organisms/classic_bars.dart';
import '../../organisms/corkboard.dart';
import '../../organisms/document_view.dart';
import '../../organisms/file_panel.dart';
import '../../organisms/inspector.dart';
import '../../organisms/nav_rail.dart';
import '../../organisms/note_sheet_panel.dart';
import '../../organisms/notice_layer.dart';
import '../../organisms/ribbon.dart';
import '../../organisms/roteiro_view.dart';
import '../../organisms/start_screen.dart';
import '../../panel_widths.dart';
import '../../tokens/themes/families.dart';
import '../../tokens/tokens.dart';
import 'editor_screens.dart';
import 'left_slot.dart';
import 'panel_frame.dart';
import 'panels_controller.dart';
import 'slots_env.dart';
import 'status_slot.dart';
import 'theme_commands.dart';

/// As vagas do `EditorTemplate`, uma função cada (o topo, os trilhos, a
/// lateral direita, o aviso, o corpo). A página só decide a chave do memo
/// (D-037) e junta o resultado.
class EditorSlots {
  EditorSlots(this.env)
    : screens = EditorScreens(env),
      status = StatusSlot(env),
      left = LeftSlot(env);

  final SlotsEnv env;
  final EditorScreens screens;
  final StatusSlot status;
  final LeftSlot left;

  DocumentController get doc => env.doc;
  BookController get books => env.books;

  /// O topo: a faixa (ou os menus do Clássico), com as abas em cima.
  Widget top(
    BuildContext context,
    AppLocalizations l10n,
    PanelFrame frame,
    Object key,
  ) => env.memoized(
    'top',
    key,
    () => screens.withTabs(
      l10n,
      frame.classic ? _classicBars(l10n) : _ribbon(context, l10n),
    ),
  );

  Widget _bell() =>
      NoticeBell(center: env.notices, onPressed: env.actions.toggleNotices);

  /// Os avisos por cima do meio da página (D-168).
  Widget overlay(Widget middle) => NoticeLayer(
    center: env.notices,
    onClosePanel: env.actions.toggleNotices,
    child: middle,
  );

  Widget _classicBars(AppLocalizations l10n) {
    final commands = env.commands();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClassicMenuBar(
          commands: commands,
          onRan: env.afterCommand,
          extraMenus: [themeMenu(commands, l10n)],
          trailing: _bell(),
        ),
        ClassicToolbars(
          commands: commands,
          doc: doc,
          onRan: env.afterCommand,
          recentFonts: env.settings.recentFonts,
          onFontUsed: env.settings.useFont,
        ),
      ],
    );
  }

  Widget _ribbon(BuildContext context, AppLocalizations l10n) {
    final t = QuillTokens.of(context);
    final s = env.settings;
    return Ribbon(
      commands: env.commands(),
      quickAccess: s.quickAccess,
      doc: doc,
      fileOpen: env.panels.fileOpen,
      tab: env.tab(),
      onFile: env.panels.toggleFile,
      onTab: (tab) {
        env.panels.closeFile();
        env.setTab(tab);
        // Com a faixa recolhida, a aba a mostra de novo.
        if (s.ribbonCollapsed) s.ribbonCollapsed = false;
        env.backToDocument();
      },
      onRan: env.afterCommand,
      collapsed: s.ribbonCollapsed,
      onToggleCollapsed: env.actions.toggleRibbon,
      onSearch: env.actions.openPalette,
      onStylesPanel: env.actions.toggleStylesPanel,
      recentFonts: s.recentFonts,
      onFontUsed: s.useFont,
      trailing: [
        _bell(),
        WToggle(
          icon: Symbols.dark_mode_rounded,
          label: l10n.commandDarkMode,
          value: t.brightness == Brightness.dark,
          // Sai do "sistema": quem aperta, escolhe.
          onPressed: () => s.themeMode = t.brightness == Brightness.dark
              ? QuillThemeMode.claro
              : QuillThemeMode.escuro,
        ),
      ],
    );
  }

  /// O trilho da esquerda: o fichário, as notas e os painéis do documento.
  Widget? rail(AppLocalizations l10n, PanelFrame frame, Object key) {
    if (!frame.hasRail) return null;
    final commands = env.commands();
    final panels = env.panels;
    return env.memoized(
      'rail',
      key,
      () => NavRail<LeftPanel?>(
        label: l10n.railLabel,
        items: [
          if (books.isOpen) ...[
            NavRailItem(
              LeftPanel.binder,
              Symbols.account_tree_rounded,
              l10n.railBinder,
            ),
            NavRailItem(
              LeftPanel.notes,
              Symbols.sticky_note_2_rounded,
              l10n.railNotes,
            ),
          ],
          if (doc.isOpen) ...[
            NavRailItem(
              LeftPanel.outline,
              Symbols.toc_rounded,
              l10n.outlineTitle,
              startsGroup: true,
            ),
            NavRailItem(
              LeftPanel.find,
              Symbols.find_replace_rounded,
              l10n.railFind,
              tooltip: commands.tooltipOf(ViewCommandIds.replace),
            ),
            NavRailItem(
              LeftPanel.styles,
              Symbols.style_rounded,
              l10n.ribbonStyles,
            ),
            NavRailItem(
              LeftPanel.comments,
              Symbols.comment_rounded,
              l10n.railComments,
              tooltip: commands.tooltipOf(ViewCommandIds.comments),
              startsGroup: true,
            ),
            NavRailItem(
              LeftPanel.changes,
              Symbols.difference_rounded,
              l10n.railChanges,
              tooltip: commands.tooltipOf(ViewCommandIds.changes),
            ),
          ],
        ],
        selected: panels.find != null ? LeftPanel.find : panels.left,
        onSelected: (p) {
          if (p == LeftPanel.find || (p == null && panels.find != null)) {
            panels.find == null
                ? env.actions.openFind(replace: true)
                : env.closeFind();
            return;
          }
          env.setLeft(p);
        },
      ),
    );
  }

  /// O Formatar à direita, ou as Batidas (D-112) no lugar dele.
  Widget? side(AppLocalizations l10n, PanelFrame frame, Object key) {
    if (frame.rightId == PanelId.batidas) return _beats(l10n, key);
    if (frame.rightId == PanelId.ficha) return _sheet(l10n, key);
    if (frame.rightId != PanelId.formatar) return null;
    return env.memoized(
      'inspector',
      key,
      () => Inspector(
        doc: doc,
        commands: env.commands(),
        reveal: env.panels.reveal,
        part: env.part(),
        onClose: env.actions.toggleInspector,
        onRan: env.afterCommand,
      ),
    );
  }

  /// O painel Batidas do capítulo da tela. A chave do memo já tem a
  /// `revision` do livro (cada batida que muda) e o `stateRevision` (a aba
  /// que muda); o capítulo vai junto, para o "Neste capítulo" refazer.
  Widget _beats(AppLocalizations l10n, Object key) {
    final plan = env.plan;
    final chapter = plan.currentPlanNode;
    return env.memoized(
      'beats',
      (key, chapter?.id),
      () => BeatsPanel(
        books: books,
        chapterId: chapter?.id,
        closeLabel: l10n.beatsClose,
        onClose: plan.toggleBeats,
        mentions: plan.notesInChapter,
        onOpenNote: plan.openNote,
        onRemoved: plan.beatRemoved,
      ),
    );
  }

  /// A Ficha da nota da tela (D-114).
  Widget _sheet(AppLocalizations l10n, Object key) {
    final plan = env.plan;
    final id = books.docAt(doc.path)!.id;
    return env.memoized(
      'sheet',
      (key, id),
      () => NoteSheetPanel(
        books: books,
        noteId: id,
        closeLabel: l10n.noteSheetClose,
        onClose: env.panels.toggleSheet,
        links: plan.linksOf(id),
        timeline: plan.timelineOfScreen,
        onDelete: () => plan.deleteNote(id),
      ),
    );
  }

  /// As seções do Formatar num trilho, como as do OnlyOffice (D-062):
  /// escolher abre o painel nela; a aberta fecha. A doca do Clássico leva
  /// também as Batidas ou a Ficha (D-160).
  Widget? rightRail(AppLocalizations l10n, PanelFrame frame, Object key) {
    if (!frame.hasRightRail) return null;
    final commands = env.commands();
    final open = frame.rightId;
    List<NavRailItem<InspectorPart>> parts() => [
      for (final p in InspectorPart.values)
        if ((p != InspectorPart.image || doc.graphic != null) &&
            (p != InspectorPart.table || doc.inTable))
          NavRailItem(
            p,
            inspectorPartIcon(p),
            inspectorPartLabel(l10n, p),
            tooltip: p == InspectorPart.text
                ? commands.tooltipOf(ViewCommandIds.inspector)
                : null,
          ),
    ];
    // Com as Batidas ou a Ficha no lugar dele, nenhuma seção está aberta.
    final part = open == PanelId.formatar
        ? shownInspectorPart(env.part(), doc)
        : null;
    if (!frame.classic) {
      return env.memoized(
        'rightRail',
        (key, open),
        () => NavRail<InspectorPart>(
          label: l10n.inspectorSections,
          items: parts(),
          selected: part,
          onSelected: (p) => _pickRight(open, p),
        ),
      );
    }
    final chapter = env.plan.currentPlanNode?.id;
    final note = books.docAt(doc.path)?.kind == BookDocKind.note;
    return env.memoized(
      'rightRail',
      (key, open, chapter, note),
      () => NavRail<Object>(
        label: l10n.dockRight,
        onRight: true,
        items: [
          ...parts(),
          if (chapter != null || open == PanelId.batidas)
            NavRailItem(
              PanelId.batidas,
              Symbols.checklist_rounded,
              l10n.beatsTitle,
              tooltip: commands.tooltipOf(PlanCommandIds.beats),
              startsGroup: true,
            ),
          if (note)
            NavRailItem(
              PanelId.ficha,
              Symbols.badge_rounded,
              l10n.noteSheetTitle,
              startsGroup: true,
            ),
        ],
        selected: part ?? open,
        onSelected: (p) => _pickRight(open, p),
      ),
    );
  }

  /// Um item do trilho da direita: uma seção do Formatar, as Batidas ou a
  /// Ficha; null fecha o [open]. As Batidas e a Ficha dão o lugar ao Formatar.
  void _pickRight(PanelId? open, Object? picked) {
    if (picked == null && open == PanelId.formatar) {
      env.actions.toggleInspector();
      return;
    }
    if (open == PanelId.batidas || picked == PanelId.batidas) {
      env.plan.toggleBeats();
    }
    if (open == PanelId.ficha || picked == PanelId.ficha) {
      env.panels.toggleSheet();
    }
    if (picked is InspectorPart) {
      env.setPart(picked);
      if (!env.settings.inspector) env.settings.inspector = true;
    }
  }

  /// O aviso de só leitura ou de instantâneo, em cima do corpo.
  Widget? banner(AppLocalizations l10n) {
    if (env.panels.fileOpen) return null;
    if (doc.readOnly && doc.viewing == null) {
      return InfoBanner(
        icon: Symbols.lock_outline_rounded,
        text: l10n.readOnlyBanner(doc.lockOwner ?? ''),
        actionLabel: l10n.readOnlySaveCopy,
        onAction: () => unawaited(env.workspace.saveAs()),
      );
    }
    // O rascunho fica fora do manuscrito (D-113): a faixa diz, e promove.
    if (books.docAt(doc.path)?.kind == BookDocKind.draft) {
      return InfoBanner(
        icon: Symbols.edit_note_rounded,
        text: l10n.draftBanner,
        actionLabel: l10n.commandPromoteDraft,
        onAction: env.plan.promoteDraft,
      );
    }
    if (doc.viewing != null) {
      return InfoBanner(
        icon: Symbols.history_rounded,
        text: l10n.snapshotViewingBanner(doc.viewing!),
        actionLabel: l10n.snapshotCloseView,
        onAction: () => unawaited(env.workspace.closeTab()),
      );
    }
    return null;
  }

  /// O corpo: o painel Arquivo, a cortiça, a tela inicial, a espera ou a
  /// página com as réguas.
  Widget body(BuildContext context, AppLocalizations l10n) {
    final w = env.workspace;
    if (env.panels.fileOpen) {
      return FilePanel(
        commands: env.commands(),
        workspace: w,
        recents: w.recents,
        settings: env.settings,
        onClose: env.backToDocument,
        section: env.panels.fileSection,
        preferences: env.panels.preferences,
      );
    }
    if (env.plan.roteiroOpen) {
      return RoteiroView(
        books: books,
        onClose: env.plan.toggleRoteiro,
        onOpenChapter: env.plan.openFromRoteiro,
        currentId: env.bookFlows.currentChapter?.id,
      );
    }
    if (env.actions.corkboardOpen) {
      return Corkboard(
        books: books,
        currentId: env.bookFlows.currentChapter?.id,
        onOpen: env.openFromCork,
        onClose: env.actions.toggleCorkboard,
      );
    }
    if (doc.tabs.isEmpty && doc.docStatus != DocStatus.opening) {
      return StartScreen(
        workspace: w,
        onNewBook: env.actions.newBook,
        onImport: env.actions.importManuscript,
      );
    }
    // O progresso fica no rodapé (D-066).
    if (doc.busy == BusyKind.opening) return const SizedBox.expand();
    if (!doc.isOpen || doc.documentSize.isEmpty) {
      return Center(
        child: WLabel(status.statusText(l10n), tone: WLabelTone.muted),
      );
    }
    return screens.withRulers(
      DocumentView(
        doc: doc,
        commands: env.commands(),
        focusNode: env.docFocus,
        semanticLabel: l10n.documentArea,
        scrollController: env.scrollController,
        viewport: env.viewport,
        caretWidth: env.settings.caretWidth.toDouble(),
        caretBlink: env.settings.caretBlink,
      ),
    );
  }
}
