// A tela nos recursos da Fase 2, com o kit falso: localizar e substituir,
// a paleta, o painel Formatar e "Revelar formatação", o clique direito com
// a ortografia, tabela e imagem, os estilos e o tema Clássico 97.
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:psito_quill/l10n/gen/app_localizations_pt.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/commands/command_registry.dart';
import 'package:psito_quill/src/commands/commands_book.dart';
import 'package:psito_quill/src/commands/commands_document.dart';
import 'package:psito_quill/src/commands/commands_layout.dart';
import 'package:psito_quill/src/commands/commands_page.dart';
import 'package:psito_quill/src/commands/commands_plan.dart';
import 'package:psito_quill/src/commands/commands_references.dart';
import 'package:psito_quill/src/commands/commands_view.dart';
import 'package:psito_quill/src/commands/menus.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill/src/ui/atoms/w_button.dart';
import 'package:psito_quill/src/ui/atoms/w_color_swatch.dart';
import 'package:psito_quill/src/ui/molecules/style_card.dart';
import 'package:psito_quill/src/ui/organisms/classic_bars.dart';
import 'package:psito_quill/src/ui/organisms/document_view.dart';
import 'package:psito_quill/src/ui/organisms/find_panel.dart';
import 'package:psito_quill/src/ui/organisms/inspector.dart';
import 'package:psito_quill/src/ui/organisms/nav_rail.dart';
import 'package:psito_quill/src/ui/organisms/ribbon.dart';

import 'package:psito_quill/src/settings/settings.dart';

import '../support/harness.dart';

void main() {
  Harness? current;

  Future<Harness> pumpApp(
    WidgetTester tester, {
    bool inspector = false,
    String theme = 'claro',
  }) async {
    await tester.binding.setSurfaceSize(const Size(1500, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    final h = current = Harness();
    h.settings
      ..inspector = inspector
      ..useTheme(theme);

    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
      ),
    );
    h.doc.open('/livro/cap.odt');
    await tester.pump();
    return h;
  }

  tearDown(() {
    current?.dispose();
    current = null;
  });

  Future<void> pressShortcut(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    bool ctrl = true,
    bool shift = false,
  }) async {
    if (ctrl) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      addTearDown(() => tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft));
    }
    if (shift) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      addTearDown(() => tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft));
    }

    await tester.sendKeyEvent(key);

    if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    if (ctrl) await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  Future<void> openContextMenu(WidgetTester tester) async {
    await tester.tapAt(
      tester.getCenter(find.byType(DocumentView)),
      buttons: kSecondaryButton,
    );
    await tester.pumpAndSettle();
  }

  test('todo item dos menus corresponde a um comando registrado', () {
    final harness = Harness();
    addTearDown(harness.dispose);
    final l10n = AppLocalizationsPt();
    final registry = CommandRegistry();

    registerEditorCommands(
      registry,
      doc: harness.doc,
      workspace: harness.workspace,
      l10n: l10n,
    );
    registerViewCommands(
      registry,
      doc: harness.doc,
      view: _NoView(),
      l10n: l10n,
      settings: Settings(null),
    );
    registerBookCommands(
      registry,
      doc: harness.doc,
      workspace: harness.workspace,
      view: _NoBookView(),
      l10n: l10n,
    );
    registerPlanCommands(
      registry,
      doc: harness.doc,
      workspace: harness.workspace,
      view: _NoPlanView(),
      l10n: l10n,
    );
    registerPageCommands(
      registry,
      doc: harness.doc,
      view: _NoPageView(),
      l10n: l10n,
    );
    registerReferenceCommands(
      registry,
      doc: harness.doc,
      view: _NoReferenceView(),
      l10n: l10n,
    );
    registerLayoutCommands(
      registry,
      doc: harness.doc,
      view: _NoLayoutView(),
      l10n: l10n,
    );

    for (final menu in editorMenus(l10n)) {
      for (final id in menu.ids) {
        expect(registry[id], isNotNull, reason: '${menu.title}: $id');
      }
    }
  });

  group('Localizar, substituir e paleta', () {
    testWidgets('Ctrl+U busca, conta ocorrências com "Todas" e fecha com Esc', (
      tester,
    ) async {
      final h = await pumpApp(tester);
      h.doc.insertText('Um texto e outro texto.');

      // Ctrl+L abre busca simples (D-050); Ctrl+U abre o painel com opções.
      await pressShortcut(tester, LogicalKeyboardKey.keyU);
      expect(find.byType(FindPanel), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'texto');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(h.kit.unoCommands.last, '.uno:ExecuteSearch');

      await tester.tap(find.widgetWithText(WButton, 'Todas'));
      await tester.pump();
      expect(find.text('2 ocorrências'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'nada');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(find.text('Nada encontrado'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(FindPanel), findsNothing);
    });

    testWidgets('Ctrl+U substitui ocorrências e informa quantidade trocada', (
      tester,
    ) async {
      final h = await pumpApp(tester);
      h.doc.insertText('gato e gato');

      await pressShortcut(tester, LogicalKeyboardKey.keyU);
      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(2));

      await tester.enterText(fields.at(0), 'gato');
      await tester.enterText(fields.at(1), 'cão');
      await tester.tap(find.widgetWithText(WTextButton, 'Substituir todas'));
      await tester.pump();

      expect(h.kit.text, 'cão e cão');
      expect(find.text('2 trocadas'), findsOneWidget);
    });

    testWidgets('Ctrl+K encontra comando sem acento e executa ao confirmar', (
      tester,
    ) async {
      final h = await pumpApp(tester);
      await pressShortcut(tester, LogicalKeyboardKey.keyK);

      await tester.enterText(find.byType(TextField), 'italico');
      await tester.pump();
      expect(find.text('Itálico'), findsWidgets);

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(h.kit.unoCommands.last, '.uno:Italic');
    });
  });

  group('Inspetor, formatação e revelar formatação', () {
    testWidgets(
      'aplica cor, recuo de parágrafo, exibe formatação ativa e alterna inspetor',
      (tester) async {
        final h = await pumpApp(tester, inspector: true);
        expect(find.byType(Inspector), findsOneWidget);

        await tester.tap(
          find.byWidgetPredicate(
            (w) => w is WColorSwatch && w.label == 'Vermelho',
          ),
        );
        await tester.pump();
        expect(h.kit.unoCommands.last, '.uno:Color');
        expect(h.kit.unoArgs.last, contains('${0xC9211E}'));

        await tester.tap(
          find.descendant(
            of: find.byType(NavRail<InspectorPart>),
            matching: find.text('Parágrafo'),
          ),
        );
        await tester.pump();

        final indentField = find.descendant(
          of: find
              .ancestor(
                of: find.text('Esquerda'),
                matching: find.byType(Column),
              )
              .first,
          matching: find.byType(TextField),
        );
        await tester.enterText(indentField, '1,5');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
        expect(h.kit.unoCommands.last, '.uno:LeftRightParaMargin');
        expect(h.kit.unoArgs.last, contains('1500'));

        h.kit
          ..emitState('.uno:Bold', 'true')
          ..emitState('.uno:CharFontName', 'Liberation Serif');
        await pressShortcut(
          tester,
          LogicalKeyboardKey.f1,
          ctrl: false,
          shift: true,
        );

        expect(find.text('Revelar formatação'), findsWidgets);
        expect(find.text('Negrito'), findsWidgets);
        expect(find.textContaining('Liberation Serif'), findsWidgets);

        await pressShortcut(tester, LogicalKeyboardKey.f10, ctrl: false);
        expect(find.byType(Inspector), findsNothing);
        expect(h.settings.inspector, isFalse);
      },
    );
  });

  group('Menu de contexto e inserção', () {
    testWidgets(
      'clique direito em palavra errada oferece sugestão e corrige texto',
      (tester) async {
        final h = await pumpApp(tester);
        h.kit.misspelled = {
          'erru': ['erro'],
        };
        h.doc.insertText('um erru');
        await tester.pump();

        await openContextMenu(tester);
        expect(
          h.kit.mice.where((m) => m.$1 == MouseEventType.down),
          hasLength(1),
          reason: 'apenas o clique secundário deve ser enviado ao motor',
        );
        expect(find.text('erro'), findsOneWidget);
        expect(find.text('Ignorar'), findsOneWidget);
        expect(find.text('Copiar'), findsOneWidget);

        await tester.tap(find.text('erro'));
        await tester.pumpAndSettle();
        expect(h.kit.text, 'um erro');
      },
    );

    testWidgets(
      'submenus de Parágrafo aplicam opções e Esc fecha sem vazar tecla',
      (tester) async {
        final h = await pumpApp(tester);
        h.doc.insertText('um parágrafo');
        await tester.pump();

        await openContextMenu(tester);
        expect(find.widgetWithText(SubmenuButton, 'Estilo'), findsOneWidget);
        expect(find.text('Selecionar tudo'), findsOneWidget);

        await tester.tap(find.widgetWithText(SubmenuButton, 'Parágrafo'));
        await tester.pumpAndSettle();
        expect(find.text('Permitir separar do próximo'), findsOneWidget);
        expect(find.text('Permitir dividir as linhas'), findsOneWidget);

        await tester.tap(find.text('Manter com o próximo'));
        await tester.pumpAndSettle();
        expect(h.kit.unoCommands.last, '.uno:ParaKeepTogether');
        expect(h.kit.unoArgs.last, contains('"value":true'));
        expect(find.widgetWithText(SubmenuButton, 'Estilo'), findsNothing);

        await openContextMenu(tester);
        await tester.tap(find.widgetWithText(SubmenuButton, 'Parágrafo'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Manter as linhas juntas'));
        await tester.pumpAndSettle();
        expect(h.kit.unoCommands.last, '.uno:ParaSplit');
        expect(h.kit.unoArgs.last, contains('"value":false'));

        await openContextMenu(tester);
        expect(find.text('Selecionar tudo'), findsOneWidget);
        final keyCountBeforeEsc = h.kit.keys.length;

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Selecionar tudo'), findsNothing);
        expect(h.kit.keys.length, keyCountBeforeEsc);
      },
    );

    testWidgets(
      'Inserir › Tabela cria grade, ativa aba contextual e mescla células',
      (tester) async {
        final h = await pumpApp(tester);

        await tester.tap(find.widgetWithText(WTextButton, 'Inserir'));
        await tester.pump();
        await tester.tap(find.widgetWithText(WBigButton, 'Tabela…'));
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();

        expect(h.kit.unoCommands, contains('.uno:InsertTable'));
        expect(
          h.kit.unoArgs.last,
          allOf(
            contains('"Rows":{"type":"long","value":2}'),
            contains('"value":4}'),
          ),
        );

        await tester.tap(find.widgetWithText(WTextButton, 'Tabela'));
        await tester.pump();
        await tester.tap(
          find.widgetWithIcon(WButton, Symbols.call_merge_rounded),
        );
        expect(h.kit.unoCommands.last, '.uno:MergeCells');
      },
    );

    testWidgets(
      'Inserir › Imagem abre arquivo, exibe aba contextual e redimensiona',
      (tester) async {
        final h = await pumpApp(tester);
        h.dialogs.imageAnswer = '/fotos/capa.png';

        await tester.tap(find.widgetWithText(WTextButton, 'Inserir'));
        await tester.pump();
        await tester.tap(find.widgetWithText(WBigButton, 'Imagem…'));
        await tester.pumpAndSettle();

        expect(h.dialogs.images, ['Imagens']);
        expect(h.doc.graphic, isNotNull);
        expect(find.widgetWithText(WTextButton, 'Imagem'), findsOneWidget);

        final viewBox = tester.renderObject<RenderBox>(
          find.byType(DocumentView),
        );
        final geometry = PageGeometry(
          zoom: h.doc.zoom,
          viewSize: viewBox.size,
          documentTwips: h.doc.documentSize,
        );
        final handle = viewBox.localToGlobal(
          geometry.toLocal(h.doc.graphic!).bottomRight,
        );

        await tester.dragFrom(handle, const Offset(40, 40));
        await tester.pumpAndSettle();

        expect(h.kit.graphicDrags.map((d) => d.$1), [
          GraphicDrag.start,
          GraphicDrag.end,
        ]);
        expect(
          h.kit.graphicDrags.last.$2,
          greaterThan(h.kit.graphicDrags.first.$2),
        );
      },
    );
  });

  group('Estilos e tema Clássico 97', () {
    testWidgets(
      'valida nome duplicado ao criar estilo e seleciona estilo criado',
      (tester) async {
        final h = await pumpApp(tester);

        await tester.tap(find.widgetWithText(WTextButton, 'Estilos'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(WButton, 'Novo estilo a partir da seleção…'),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'Heading 1');
        await tester.pump();
        expect(find.text('Já existe um estilo com esse nome'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'Cena');
        await tester.pump();
        await tester.tap(find.widgetWithText(WTextButton, 'Criar'));
        await tester.pumpAndSettle();

        expect(h.kit.unoCommands, contains('.uno:StyleNewByExample'));
        final card = find.descendant(
          of: find.byType(Ribbon),
          matching: find.ancestor(
            of: find.text('Cena'),
            matching: find.byType(StyleCard),
          ),
        );
        expect(card, findsOneWidget);
        expect(tester.widget<StyleCard>(card).selected, isTrue);
      },
    );

    testWidgets('o menu Editar tem o Colar sem formatação, com o atalho e '
        'o nome para o leitor de tela', (tester) async {
      final h = await pumpApp(tester, theme: 'classico97');
      h.kit.setForeignClipboard(text: 'de fora', rich: '<p>x</p>');
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      final item = find.widgetWithText(MenuItemButton, 'Colar sem formatação');
      expect(item, findsOneWidget);
      final shortcut =
          tester.widget<MenuItemButton>(item).shortcut! as SingleActivator;
      expect(
        (shortcut.trigger, shortcut.control, shortcut.shift),
        (LogicalKeyboardKey.keyV, true, true),
      );
      expect(
        find.bySemanticsLabel(RegExp('Colar sem formatação')),
        findsWidgets,
      );
      await tester.tap(item);
      await tester.pumpAndSettle();
      expect(h.kit.pasted, ['de fora']);
    });

    testWidgets(
      'Clássico 97 exibe menus e barras clássicas, executa comando e volta ao Claro',
      (tester) async {
        final h = await pumpApp(tester, theme: 'classico97');

        expect(find.byType(Ribbon), findsNothing);
        expect(find.byType(ClassicMenuBar), findsOneWidget);
        expect(find.byType(ClassicToolbars), findsOneWidget);

        for (final menu in const [
          'Arquivo',
          'Editar',
          'Exibir',
          'Inserir',
          'Formatar',
          'Estilos',
          'Ferramentas',
          'Tabela',
          'Ajuda',
        ]) {
          expect(find.text(menu), findsOneWidget, reason: menu);
        }

        await tester.tap(find.text('Formatar'));
        await tester.pumpAndSettle();

        final boldItem = find.widgetWithText(MenuItemButton, 'Negrito');
        expect(boldItem, findsOneWidget);
        final shortcut =
            tester.widget<MenuItemButton>(boldItem).shortcut!
                as SingleActivator;
        expect(
          (shortcut.trigger, shortcut.control),
          (LogicalKeyboardKey.keyN, true),
        );

        await tester.tap(boldItem);
        await tester.pumpAndSettle();
        expect(h.kit.unoCommands.last, '.uno:Bold');

        await tester.tap(find.text('Exibir'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tema'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Moderno'));
        await tester.pumpAndSettle();

        expect(h.settings.themeFamily, 'moderno');
        expect(find.byType(Ribbon), findsOneWidget);
      },
    );
  });
}

class _NoPlanView implements PlanViewActions {
  @override
  bool beatsOpen = false;
  @override
  bool roteiroOpen = false;
  @override
  void toggleBeats() {}
  @override
  void toggleRoteiro() {}
  @override
  void newDraft() {}
  @override
  void newReference() {}
  @override
  void promoteDraft() {}
  @override
  void demoteChapter() {}
  @override
  void insertNoteLink() {}
  @override
  void importProject() {}
}

class _NoBookView implements BookViewActions {
  @override
  bool binderOpen = false;
  @override
  void newBook() {}
  @override
  void openBook() {}
  @override
  void importManuscript() {}
  @override
  void toggleBinder() {}
  @override
  void newChapter() {}
  @override
  void newPart() {}
  @override
  void newScene() {}
  @override
  void splitChapter() {}
  @override
  void joinChapter() {}
  @override
  void convertScenes() {}
  @override
  void takeSnapshot() {}
  @override
  void showSnapshots() {}
  @override
  void toggleNotes() {}
  @override
  bool get notesOpen => false;
  @override
  void newNote() {}
  @override
  void showGoals() {}
  @override
  void toggleCorkboard() {}
  @override
  bool get corkboardOpen => false;
  @override
  void compileBook() {}
  @override
  void takeToPhone() {}
}

class _NoPageView implements PageViewActions {
  @override
  void exportPdf() {}
  @override
  void printDocument() {}
  @override
  void editLink() {}
  @override
  void openLink(DocLink link) {}
  @override
  void pickSymbol(bool emoji) {}
  @override
  void paragraphDialog() {}
}

class _NoView implements EditorViewActions {
  @override
  bool inspectorOpen = false,
      revealOpen = false,
      outlineOpen = false,
      stylesPanelOpen = false,
      ribbonCollapsed = false,
      rulerShown = true,
      zenOpen = false;
  @override
  void managePlugins() {}
  @override
  void manageAi() {}
  @override
  void showAiProposals() {}
  @override
  bool get hasAi => false;
  @override
  void toggleZen() {}
  @override
  void zoomToFit({required bool page}) {}
  @override
  void toggleStatusBar() {}
  @override
  void toggleNotices() {}
  @override
  bool noticesOpen = false;
  @override
  bool statusBarShown = true;
  @override
  String pageLayout = 'uma';
  @override
  void toggleRuler() {}
  @override
  void toggleOutline() {}
  @override
  void toggleStylesPanel() {}
  @override
  bool commentsOpen = false;
  @override
  void toggleComments() {}
  @override
  void newComment() {}
  @override
  EditMode editMode = EditMode.editing;
  @override
  void setEditMode(EditMode mode) {}
  @override
  bool changesOpen = false;
  @override
  void toggleChanges() {}
  @override
  void showInspectorPart(String part) {}
  @override
  String get inspectorPart => 'text';
  @override
  void toggleRibbon() {}
  @override
  void about() {}
  @override
  void insertImage() {}
  @override
  void insertTable() {}
  @override
  void manageStyles() {}
  @override
  void newStyle() {}
  @override
  void openFilePanel() {}
  @override
  void openFind({required bool replace}) {}
  @override
  void openThesaurus() {}
  @override
  void openPalette() {}
  @override
  void toggleInspector() {}
  @override
  void toggleReveal() {}
}

class _NoLayoutView implements LayoutViewActions {
  @override
  void watermark() {}
  @override
  void pageSize() {}
  @override
  void pageMargins() {}
  @override
  void pageColor() {}
  @override
  void imageSize() {}
  @override
  void newFromTemplate() {}
  @override
  void saveAsTemplate() {}
  @override
  void saveBookTemplate() {}
  @override
  bool get bookOpen => false;
}

class _NoReferenceView implements ReferenceViewActions {
  @override
  void bookmarks() {}
  @override
  void crossReference() {}
}
