import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../l10n/gen/app_localizations.dart';
import '../../../commands/commands_view.dart';
import '../../../document/document_controller.dart';
import '../../../book/book.dart';
import '../../../book/book_controller.dart';
import '../../organisms/doc_tabs.dart';
import '../../organisms/document_view.dart';
import '../../organisms/inspector.dart';
import '../../organisms/notice_layer.dart';
import '../../organisms/reading_view.dart';
import '../../organisms/ruler.dart';
import '../../organisms/zen_view.dart';
import '../../tokens/themes/families.dart';
import '../../book_doc_labels.dart';
import 'slots_env.dart';

/// As telas inteiras e os enfeites da página: as abas em cima da faixa, o
/// modo zen, a Leitura e as réguas em volta do documento.
class EditorScreens {
  EditorScreens(this.env);

  final SlotsEnv env;

  DocumentController get doc => env.doc;
  BookController get books => env.books;

  /// A fileira das abas em cima da faixa, só com duas abas ou mais (D-054).
  Widget withTabs(AppLocalizations l10n, Widget bars) {
    if (doc.tabs.length < 2) return bars;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DocTabStrip(
          doc: doc,
          onClose: (tab) => unawaited(env.workspace.closeTab(tab)),
          onMenu: env.tabMenu,
          canReopen: env.workspace.canReopenClosed,
          chapterTitle: (path) => bookDocTitle(l10n, books.docAt(path)),
          italic: (path) => books.docAt(path)?.kind == BookDocKind.draft,
          iconOf: (path) => bookDocIcon(books, books.docAt(path)),
        ),
        bars,
      ],
    );
  }

  /// O modo zen: só a página, com a máquina de escrever e o foco.
  Widget zenView(BuildContext context, AppLocalizations l10n) {
    final s = env.settings;
    final w = doc.wordCount;
    return NoticeLayer(
      center: env.notices,
      onlyProblems: true,
      child: ZenView(
        words: switch ([
          if (w != null) l10n.statusWords(w.words),
          if ((books.book?.goals.daily, env.bookFlows.writtenToday) case (
            final goal?,
            final today?,
          ))
            l10n.zenGoal(
              MaterialLocalizations.of(context).formatDecimal(today),
              MaterialLocalizations.of(context).formatDecimal(goal),
            ),
        ]) {
          [] => null,
          final parts => parts.join(' · '),
        },
        focus: s.zenFocus,
        typewriter: s.zenTypewriter,
        onFocus: () => s.zenFocus = !s.zenFocus,
        onTypewriter: () => s.zenTypewriter = !s.zenTypewriter,
        sound: s.typewriterSound,
        onSound: () => s.typewriterSound = !s.typewriterSound,
        onPaper: () => s.zenFamily = nextZenFamily(s.zenFamily),
        child: DocumentView(
          doc: doc,
          commands: env.commands(),
          focusNode: env.docFocus,
          semanticLabel: l10n.documentArea,
          scrollController: env.scrollController,
          viewport: env.viewport,
          typewriter: s.zenTypewriter,
          sounds: s.zenTypewriter && s.typewriterSound,
          focusLines: s.zenFocus ? 2 : 0,
          caretWidth: s.caretWidth.toDouble(),
          caretBlink: s.caretBlink,
        ),
      ),
    );
  }

  /// O modo Leitura (D-089): só a página, com uma barrinha em cima (o
  /// título, a página e o sair). Sem faixa, painéis, trilho nem réguas.
  Widget readingView(BuildContext context, AppLocalizations l10n) =>
      NoticeLayer(
        center: env.notices,
        child: ReadingView(
          title: env.windowTitle(l10n),
          page: switch (doc.page) {
            (final page, final pages) => l10n.statusPage(page, pages),
            null => null,
          },
          onExit: () => env.actions.setEditMode(
            doc.tracking ? EditMode.review : EditMode.editing,
          ),
          child: DocumentView(
            doc: doc,
            commands: env.commands(),
            focusNode: env.docFocus,
            semanticLabel: l10n.documentArea,
            scrollController: env.scrollController,
            viewport: env.viewport,
            caretWidth: env.settings.caretWidth.toDouble(),
            caretBlink: env.settings.caretBlink,
          ),
        ),
      );

  /// A página com as réguas, se estiverem ligadas (Exibir › Régua).
  Widget withRulers(Widget view) {
    if (!env.settings.ruler) return view;
    final r = doc.ruler;
    final indents = doc.paragraphIndents;
    final pages = doc.page?.$2;
    final size = doc.documentSize;
    final margins = doc.snapshot.pageMargins;
    return RulerFrame(
      viewport: env.viewport,
      unit:
          RulerUnit.values.asNameMap()[env.settings.rulerUnit] ?? RulerUnit.cm,
      data: r == null
          ? null
          : RulerData(
              info: r,
              leftCm: indents['left'] ?? r.indent / 1000,
              firstLineCm: indents['firstline'] ?? 0,
              rightCm: indents['right'] ?? 0,
            ),
      // A pilha do motor: (altura − espaço) / fileiras − espaço (D-036).
      // Com páginas lado a lado, a régua vertical mede uma fileira por vez.
      pages: switch (pages == null || size.isEmpty
          ? 0
          : pageRows(pages, columns: doc.viewColumns, book: doc.bookMode)) {
        <= 0 => null,
        final rows => (
          page: Size(
            size.width - 2 * pageGapTwips,
            (size.height - pageGapTwips) / rows - pageGapTwips,
          ),
          count: rows,
        ),
      },
      margins: margins == null
          ? null
          : (top: margins.top, bottom: margins.bottom),
      onIndents: doc.canEdit
          ? ({double? left, double? firstLine, double? right}) {
              doc.setIndents(left: left, firstLine: firstLine, right: right);
            }
          : null,
      // As tabulações, por diferença (D-102).
      onPutTab: doc.canEdit ? doc.putTabStop : null,
      onRemoveTab: doc.canEdit ? doc.removeTabStop : null,
      onMoveTab: doc.canEdit ? doc.moveTabStop : null,
      // Duplo clique: o painel Formatar, na seção Parágrafo.
      onDoubleTap: () {
        env.setPart(InspectorPart.paragraph);
        if (!env.settings.inspector) env.settings.inspector = true;
      },
      child: view,
    );
  }
}
