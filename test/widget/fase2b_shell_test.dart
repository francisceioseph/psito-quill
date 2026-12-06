// A casca do editor da Fase 2B (Etapa 2, D-043): a fileira de abas com a
// pesquisa e o Recolher, o trilho com os painéis da esquerda, o painel
// Formatar com uma seção de cada vez, e a barra de status com o zoom.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/kit/fake/fake_quill_kit.dart';
import 'package:psito_quill/src/ui/atoms/w_button.dart';
import 'package:psito_quill/src/ui/atoms/w_chip.dart';
import 'package:psito_quill/src/ui/molecules/style_card.dart';
import 'package:psito_quill/src/ui/organisms/command_palette.dart';
import 'package:psito_quill/src/ui/organisms/inspector.dart';
import 'package:psito_quill/src/ui/organisms/nav_rail.dart';
import 'package:psito_quill/src/ui/organisms/outline_panel.dart';
import 'package:psito_quill/src/ui/organisms/ribbon.dart';
import 'package:psito_quill/src/ui/organisms/status_bar.dart';
import 'package:psito_quill/src/ui/organisms/styles_panel.dart';

import '../support/harness.dart';

void main() {
  late Harness h;
  late FakeQuillKit kit;
  Harness? current;

  Future<void> pumpApp(
    WidgetTester tester, {
    bool inspector = false,
    String theme = 'claro',
    Size size = const Size(1920, 1080),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    h = current = Harness();
    kit = h.kit;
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
  }

  /// Um item do trilho pelo nome (o mesmo nome aparece na aba e no painel).
  Finder railItem(String label) => find
      .descendant(
        of: find.byWidgetPredicate((w) => w is NavRail),
        matching: find.bySemanticsLabel(label),
      )
      .first;

  Future<void> pressCtrlF1(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    addTearDown(() => tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft));
    await tester.sendKeyEvent(LogicalKeyboardKey.f1);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
  }

  tearDown(() {
    current?.dispose();
    current = null;
  });

  group('Faixa, estilos e barra de abas', () {
    testWidgets('aba Estilos exibe cartões e destaca o estilo aplicado', (
      tester,
    ) async {
      await pumpApp(tester);
      kit.emitState('.uno:StyleApply', 'Heading 1');
      await tester.pump();

      await tester.tap(find.widgetWithText(WTextButton, 'Estilos'));
      await tester.pump();

      final card = find
          .ancestor(of: find.text('Título 1'), matching: find.byType(StyleCard))
          .first;
      expect(tester.widget<StyleCard>(card).selected, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Ctrl+F1 recolhe a faixa e persiste; selecionar aba reabre', (
      tester,
    ) async {
      await pumpApp(tester);
      expect(find.text('Área de transferência'), findsOneWidget);

      await pressCtrlF1(tester);
      expect(find.text('Área de transferência'), findsNothing);
      expect(h.settings.ribbonCollapsed, isTrue);

      await tester.tap(find.widgetWithText(WTextButton, 'Início'));
      await tester.pump();
      expect(find.text('Área de transferência'), findsOneWidget);
      expect(h.settings.ribbonCollapsed, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('pesquisa na fileira de abas abre a paleta de comandos', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.tap(find.text('Pesquisar no texto e nos comandos'));
      await tester.pumpAndSettle();

      expect(find.byType(CommandPalette), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'em janela estreita, pesquisa vira botão com ícone sem estourar layout',
      (tester) async {
        await pumpApp(tester, size: const Size(900, 700));
        expect(find.text('Pesquisar no texto e nos comandos'), findsNothing);
        expect(find.byTooltip('Pesquisar (Ctrl+K)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Trilhos laterais e painel Formatar', () {
    testWidgets(
      'trilho esquerdo alterna Estrutura e Estilos e aplica estilo ao clicar',
      (tester) async {
        await pumpApp(tester);

        await tester.tap(railItem('Estrutura'));
        await tester.pump();
        expect(find.byType(OutlinePanel), findsOneWidget);
        expect(find.textContaining('Os títulos do documento'), findsOneWidget);

        await tester.tap(railItem('Estilos'));
        await tester.pump();
        expect(find.byType(StylesPanel), findsOneWidget);
        expect(find.byType(OutlinePanel), findsNothing);

        await tester.tap(
          find.descendant(
            of: find.byType(StylesPanel),
            matching: find.text('Título 2'),
          ),
        );
        await tester.pump();
        expect(kit.unoCommands.last, '.uno:StyleApply');
        expect(kit.unoArgs.last, contains('"Heading 2"'));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'item ativo no trilho tem bloco realçado e rótulos não são truncados',
      (tester) async {
        await pumpApp(tester);

        await tester.tap(railItem('Estrutura'));
        await tester.pump();

        final leftRail = find.byWidgetPredicate(
          (w) => w is NavRail && w is! NavRail<InspectorPart>,
        );
        final nameFinder = find.descendant(
          of: leftRail,
          matching: find.text('Estrutura'),
        );
        final blockFinder = find
            .ancestor(of: nameFinder, matching: find.byType(AnimatedContainer))
            .first;

        final decoration =
            tester.widget<AnimatedContainer>(blockFinder).decoration
                as BoxDecoration?;
        expect(decoration?.color, isNotNull, reason: 'o aberto tem fundo');

        final blockRect = tester.getRect(blockFinder);
        expect(
          blockRect.contains(
            tester.getRect(nameFinder).bottomCenter - const Offset(0, 1),
          ),
          isTrue,
          reason: 'o fundo cobre o nome',
        );
        expect(
          blockRect.contains(
            tester.getCenter(
              find.descendant(of: blockFinder, matching: find.byType(Icon)),
            ),
          ),
          isTrue,
        );

        // A fonte dos testes desenha cada letra como um quadrado, então o corte
        // não se confere aqui: confere-se a largura que o nome tem. "Comentários"
        // mede uns 68 px na Noto Sans de 11 px.
        for (final element
            in find
                .descendant(
                  of: find.byWidgetPredicate((w) => w is NavRail),
                  matching: find.byType(Text),
                )
                .evaluate()) {
          final paragraph = element.renderObject! as RenderParagraph;
          expect(
            paragraph.constraints.maxWidth,
            greaterThanOrEqualTo(72),
            reason: (element.widget as Text).data,
          );
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('trilho esquerdo abre painel Localizar e substituir', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.tap(railItem('Localizar'));
      await tester.pumpAndSettle();

      expect(find.text('Localizar'), findsWidgets);
      expect(
        find.byType(TextField),
        findsNWidgets(2),
        reason: 'localizar e substituir',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('painel Formatar constrói apenas a seção ativa', (
      tester,
    ) async {
      await pumpApp(tester, inspector: true);
      final panel = find.byType(Inspector);

      expect(
        find.descendant(of: panel, matching: find.text('Recuo à esquerda')),
        findsNothing,
      );
      expect(
        find.descendant(of: panel, matching: find.text('Cor da fonte')),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(
          of: find.byType(NavRail<InspectorPart>),
          matching: find.text('Página'),
        ),
      );
      await tester.pump();

      expect(
        find.descendant(of: panel, matching: find.text('Cor da fonte')),
        findsNothing,
      );
      expect(
        find.descendant(of: panel, matching: find.widgetWithText(WChip, 'A5')),
        findsWidgets,
      );

      await tester.tap(find.byTooltip('Fechar o painel Formatar (F10)'));
      await tester.pump();
      expect(find.byType(Inspector), findsNothing);
      expect(h.settings.inspector, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'trilho direito abre seção no Formatar e fecha ao tocar na mesma seção (D-062)',
      (tester) async {
        await pumpApp(tester);
        final inspectorRail = find.byType(NavRail<InspectorPart>);

        expect(inspectorRail, findsOneWidget);
        expect(find.byType(Inspector), findsNothing);

        await tester.tap(
          find.descendant(of: inspectorRail, matching: find.text('Parágrafo')),
        );
        await tester.pump();

        expect(h.settings.inspector, isTrue);
        expect(
          find.descendant(
            of: find.byType(Inspector),
            matching: find.text('Recuos'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(Inspector),
            matching: find.text('Esquerda'),
          ),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel(RegExp('Recuo à esquerda')), findsWidgets);

        await tester.tap(
          find.descendant(of: inspectorRail, matching: find.text('Parágrafo')),
        );
        await tester.pump();
        expect(find.byType(Inspector), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('seção Tabela surge ao inserir tabela', (tester) async {
      await pumpApp(tester, inspector: true);
      final inspectorRail = find.byType(NavRail<InspectorPart>);

      expect(
        find.descendant(of: inspectorRail, matching: find.text('Tabela')),
        findsNothing,
      );

      h.doc.insertTable(2, 2);
      await tester.pump();

      expect(
        find.descendant(of: inspectorRail, matching: find.text('Tabela')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('Formatação, zoom e estabilidade entre temas', () {
    testWidgets(
      'Aumentar e Diminuir a fonte avançam e recuam na escala de tamanhos',
      (tester) async {
        await pumpApp(tester);

        kit.emitState('.uno:FontHeight', '12');
        await tester.pump();
        await tester.tap(find.byTooltip('Aumentar a fonte'));
        await tester.pump();
        expect(kit.unoArgs.last, contains('"value":14'));

        kit.emitState('.uno:FontHeight', '10.5');
        await tester.pump();
        await tester.tap(find.byTooltip('Diminuir a fonte'));
        await tester.pump();
        expect(kit.unoArgs.last, contains('"value":10'));

        expect(nextFontSize(72, up: true), 72);
        expect(nextFontSize(8, up: false), 8);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('cor da fonte na faixa abre amostras e aplica seleção', (
      tester,
    ) async {
      await pumpApp(tester);

      await tester.tap(find.byTooltip('Cor da fonte'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Vermelho'));
      await tester.pumpAndSettle();

      expect(kit.unoCommands.last, '.uno:Color');
      expect(kit.unoArgs.last, contains('${0xC9211E}'));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'controles de zoom na barra de status alteram zoom em passos de 10 %',
      (tester) async {
        await pumpApp(tester);
        final statusBar = find.byType(StatusBar);
        final initialZoom = h.doc.zoom;

        await tester.tap(
          find.descendant(
            of: statusBar,
            matching: find.bySemanticsLabel('Aumentar o zoom'),
          ),
        );
        await tester.pump();

        expect(h.doc.zoom, closeTo(initialZoom + 0.1, 0.001));
        expect(
          find.descendant(
            of: statusBar,
            matching: find.text('${((initialZoom + 0.1) * 100).round()} %'),
          ),
          findsOneWidget,
        );

        await tester.tap(
          find.descendant(
            of: statusBar,
            matching: find.bySemanticsLabel('Diminuir o zoom'),
          ),
        );
        await tester.tap(
          find.descendant(
            of: statusBar,
            matching: find.bySemanticsLabel('Diminuir o zoom'),
          ),
        );
        await tester.pump();

        expect(h.doc.zoom, closeTo(initialZoom - 0.1, 0.001));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('casca não estoura em nenhum tema com painéis abertos', (
      tester,
    ) async {
      for (final theme in ['claro', 'escuro', 'classico97']) {
        await pumpApp(tester, inspector: true, theme: theme);
        if (theme != 'classico97') {
          await tester.tap(railItem('Estrutura'));
        }
        await tester.pump();

        expect(tester.takeException(), isNull, reason: theme);
        current?.dispose();
        current = null;
      }
    });
  });
}
