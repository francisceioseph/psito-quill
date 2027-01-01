import 'package:flutter/widgets.dart';

import '../../../../l10n/gen/app_localizations.dart';
import '../../../book/book.dart';
import '../../organisms/doc_tabs.dart';
import '../../organisms/inspector.dart';

import '../../../commands/command_registry.dart';
import '../../../commands/commands_book.dart';
import '../../../commands/commands_layout.dart';
import '../../../commands/commands_page.dart';
import '../../../commands/commands_references.dart';
import '../../../commands/commands_view.dart';
import '../../../document/document_controller.dart';
import '../../../document/workspace.dart';
import '../../../files/app_window.dart';
import '../../../notices/notice_center.dart';
import '../../../settings/settings.dart';
import '../../../book/book_controller.dart';
import '../../organisms/comments_panel.dart';
import '../../organisms/document_view.dart';
import '../../organisms/find_panel.dart';
import '../../organisms/notes_panel.dart';
import '../../organisms/ribbon.dart';
import '../../organisms/file_panel.dart';
import 'book_flows.dart';
import 'panels_controller.dart';
import 'plan_flows.dart';

/// Tudo o que a página oferece às suas telas e vagas (o topo, o trilho, a
/// esquerda, a direita, o rodapé, o zen, a Leitura).
///
/// É um pacote de leituras e de funções, montado uma vez pela página: as
/// telas não guardam o `State` (D-107), e o que muda a cada quadro (o tema,
/// a l10n) elas pedem ao `BuildContext` que recebem.
class SlotsEnv {
  SlotsEnv({
    required this.workspace,
    required this.settings,
    required this.window,
    required this.scrollController,
    required this.showMemory,
    required this.panels,
    required this.notices,
    required this.commands,
    required this.actions,
    required this.bookFlows,
    required this.plan,
    required this.docFocus,
    required this.viewport,
    required this.findKey,
    required this.notesKey,
    required this.commentsKey,
    required this.memoized,
    required this.afterCommand,
    required this.backToDocument,
    required this.closeFind,
    required this.setLeft,
    required this.openFromCork,
    required this.openFile,
    required this.tab,
    required this.setTab,
    required this.part,
    required this.setPart,
    required this.tabMenu,
    required this.windowTitle,
  });

  final Workspace workspace;
  final Settings settings;
  final AppWindow? window;
  final ScrollController? scrollController;
  final bool showMemory;
  final PanelsController panels;

  /// Os avisos da sessão (D-168).
  final NoticeCenter notices;

  /// O registro de comandos (só existe depois do primeiro `didChangeDependencies`).
  final CommandRegistry Function() commands;

  /// A página, vista pelas interfaces que os comandos já usam.
  final PageActions actions;
  final BookFlows bookFlows;

  /// O livro planejado (Etapa 13): as batidas e o Roteiro.
  final PlanFlows plan;
  final FocusNode docFocus;
  final ValueNotifier<DocViewport?> viewport;
  final GlobalKey<FindPanelState> findKey;
  final GlobalKey<NotesPanelState> notesKey;
  final GlobalKey<CommentsPanelState> commentsKey;

  /// A memoização da página (D-037).
  final Widget Function(String slot, Object key, Widget Function() build)
  memoized;

  final VoidCallback afterCommand;
  final VoidCallback backToDocument;
  final VoidCallback closeFind;
  final void Function(LeftPanel?) setLeft;
  final void Function(BookNode chapter) openFromCork;
  final void Function(FileSection?) openFile;
  final RibbonTab Function() tab;
  final void Function(RibbonTab) setTab;
  final InspectorPart Function() part;
  final void Function(InspectorPart) setPart;
  final void Function(DocTab tab, TabMenuChoice choice) tabMenu;
  final String Function(AppLocalizations l10n) windowTitle;

  DocumentController get doc => workspace.doc;
  BookController get books => workspace.book;
}

/// A página, por todas as interfaces de comando que ela implementa.
abstract interface class PageActions
    implements
        EditorViewActions,
        BookViewActions,
        PageViewActions,
        ReferenceViewActions,
        LayoutViewActions {}
