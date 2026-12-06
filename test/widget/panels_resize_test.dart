// A largura dos painéis arrasta (B1), o texto dos painéis tem papéis (B2) e
// os campos usam a largura do painel (Etapa 8 dos ajustes, D-104).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/notes.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/atoms/w_segmented.dart';
import 'package:psito_quill/src/ui/atoms/w_text_field.dart';
import 'package:psito_quill/src/ui/molecules/measure_field.dart';
import 'package:psito_quill/src/ui/organisms/binder_panel.dart';
import 'package:psito_quill/src/ui/organisms/document_view.dart';
import 'package:psito_quill/src/ui/organisms/file_panel.dart';
import 'package:psito_quill/src/ui/organisms/find_panel.dart';
import 'package:psito_quill/src/ui/organisms/inspector.dart';
import 'package:psito_quill/src/ui/organisms/notes_panel.dart';
import 'package:psito_quill/src/ui/panel_widths.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import '../support/harness.dart';
import '../support/real_fonts.dart';
import 'helpers.dart';

void main() {
  setUpAll(loadRealFonts);

  String makeBook(Harness h) {
    final dir = '${h.dir.path}/Teste.psitobook';
    createBookDir(dir);
    for (final base in ['001-abertura', '002-a-poeira']) {
      File('test/fixtures/capitulo-curto.odt')
          .copySync('$dir/capitulos/$base.odt');
    }
    writeBook(
      dir,
      Book(
        title: 'Livro de teste',
        nodes: [
          BookNode(
            id: 'a',
            kind: BookNodeKind.chapter,
            title: 'Abertura',
            file: 'capitulos/001-abertura.odt',
          ),
          BookNode(
            id: 'b',
            kind: BookNodeKind.chapter,
            title: 'A poeira',
            file: 'capitulos/002-a-poeira.odt',
            words: 2000,
            scenes: ['A estrada vazia', 'O vento parou'],
          ),
        ],
      ),
    );
    writeNote(
      dir,
      const Note(
        file: 'ana.md',
        name: 'Ana',
        kind: NoteKind.character,
        body: 'Mora longe.',
      ),
    );
    return dir;
  }

  Future<Harness> pumpApp(
    WidgetTester tester, {
    Size size = const Size(1366, 768),
    Settings? settings,
    void Function(Settings s)? configure,
    bool book = true,
    bool open = true,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    final h = Harness();
    addTearDown(h.dispose);
    final s = settings ?? h.settings;
    s.inspector = false;
    configure?.call(s);
    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: s,
        window: h.window,
        showMemory: false,
      ),
    );
    if (book) {
      final dir = makeBook(h);
      await tester.runAsync(() => h.workspace.openPath(dir));
    }
    if (open) h.doc.open('/livro/cap.odt');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    return h;
  }

  double widthOf(WidgetTester tester, Type panel) =>
      tester.getSize(find.byType(panel)).width;

  Finder handle(String panel) =>
      find.bySemanticsLabel('Largura do painel $panel');

  /// O foco entra no painel (o botão de fechar, o primeiro ícone dele) e
  /// anda até a alça: a ordem é a de leitura, então a de um painel da
  /// esquerda vem depois do conteúdo (Tab) e a do Formatar, na borda esquerda
  /// dele, antes (Shift+Tab). Do documento não se sai pelo Tab: ele é do
  /// texto, e isso vale para todos os controles dos painéis.
  Future<void> tabTo(WidgetTester tester, PanelId panel) async {
    final inside = switch (panel) {
      PanelId.formatar => Inspector,
      _ => BinderPanel,
    };
    Focus.of(
      tester.element(
        find
            .descendant(of: find.byType(inside), matching: find.byType(Icon))
            .first,
      ),
    ).requestFocus();
    await tester.pump();
    final back = panel == PanelId.formatar;
    if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    for (var i = 0; i < 80; i++) {
      if (FocusManager.instance.primaryFocus?.debugLabel ==
          'alça ${panel.name}') {
        if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        return;
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    fail('a alça de ${panel.name} não entrou na ordem do Tab');
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pump();
  }

  /// Depois de soltar a alça: o reconhecedor do duplo clique ainda espera um
  /// instante pelo segundo aperto.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  group('B1 · a moldura que arrasta', () {
    testWidgets('Dado o fichário aberto, quando arrasto a alça 80 px para a '
        'direita, então o painel tem 360 px, e a página encolhe 80', (
      tester,
    ) async {
      await pumpApp(tester);
      expect(widthOf(tester, BinderPanel), 280);
      final page = widthOf(tester, DocumentView);

      await tester.drag(handle('Fichário'), const Offset(80, 0));
      await settle(tester);

      expect(widthOf(tester, BinderPanel), 360);
      expect(widthOf(tester, DocumentView), page - 80);
    });

    testWidgets('Dado o arrastar em 20 passos, então o settings.json é gravado '
        'uma vez, no fim', (tester) async {
      final dir = Directory.systemTemp.createTempSync('quill-larg-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/preferencias.json');
      final settings = Settings(file);
      addTearDown(settings.dispose);
      await pumpApp(tester, settings: settings);
      var saves = 0;
      settings.addListener(() => saves++);
      final before = file.readAsStringSync();

      final gesture = await tester.startGesture(
        tester.getCenter(handle('Fichário')),
        kind: PointerDeviceKind.mouse,
      );
      for (var i = 0; i < 20; i++) {
        await gesture.moveBy(const Offset(4, 0));
        await tester.pump(const Duration(milliseconds: 16));
        expect(saves, 0, reason: 'passo $i');
        expect(file.readAsStringSync(), before, reason: 'passo $i');
      }
      expect(widthOf(tester, BinderPanel), 360);
      await gesture.up();
      await settle(tester);

      expect(saves, 1);
      expect(file.readAsStringSync(), contains('"fichario": 360'));
    });

    testWidgets('Dado o arrastar, então o BinderPanel memoizado é o mesmo '
        'widget (identical) antes e depois de cada passo', (tester) async {
      await pumpApp(tester);
      final panel = tester.widget(find.byType(BinderPanel));
      final gesture = await tester.startGesture(
        tester.getCenter(handle('Fichário')),
        kind: PointerDeviceKind.mouse,
      );
      for (var i = 0; i < 5; i++) {
        await gesture.moveBy(const Offset(8, 0));
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          identical(tester.widget(find.byType(BinderPanel)), panel),
          isTrue,
          reason: 'passo $i',
        );
      }
      await gesture.up();
      await settle(tester);
      expect(
        identical(tester.widget(find.byType(BinderPanel)), panel),
        isTrue,
        reason: 'depois de gravar',
      );
    });

    testWidgets('Dado o Formatar (à direita), quando aperto ← na alça, então '
        'ele alarga 16 px', (tester) async {
      await pumpApp(tester, configure: (s) => s.inspector = true);
      expect(widthOf(tester, Inspector), 300);
      await tabTo(tester, PanelId.formatar);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(widthOf(tester, Inspector), 316);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(widthOf(tester, Inspector), 300);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(widthOf(tester, Inspector), 364);
    });

    testWidgets('Dada a alça com o foco, quando aperto Home, End e Enter, '
        'então a largura vai a 240, a 480 e ao padrão', (tester) async {
      final h = await pumpApp(tester);
      await tabTo(tester, PanelId.fichario);
      await press(tester, LogicalKeyboardKey.home);
      expect(widthOf(tester, BinderPanel), 240);
      await press(tester, LogicalKeyboardKey.end);
      expect(widthOf(tester, BinderPanel), 480);
      await press(tester, LogicalKeyboardKey.enter);
      expect(widthOf(tester, BinderPanel), 280);
      expect(h.settings.panelWidth(PanelId.fichario), 280);
    });

    testWidgets('Dado um painel arrastado, quando dou um duplo clique na alça, '
        'então ele volta ao padrão', (tester) async {
      await pumpApp(
        tester,
        configure: (s) => s.setPanelWidth(PanelId.fichario, 420),
      );
      expect(widthOf(tester, BinderPanel), 420);
      await tester.tap(handle('Fichário'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(handle('Fichário'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(widthOf(tester, BinderPanel), 280);
    });

    testWidgets('Dada a alça, então o leitor de tela lê "Largura do painel '
        'Fichário" e o valor, e o aumentar e o diminuir funcionam', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpApp(tester);
      SemanticsNode node() => tester.getSemantics(handle('Fichário'));
      expect(node().value, '280 pixels');
      expect(node().getSemanticsData().flagsCollection.isSlider, isTrue);
      tester.semantics.performAction(
        find.semantics.byLabel('Largura do painel Fichário'),
        SemanticsAction.increase,
      );
      await tester.pump();
      expect(widthOf(tester, BinderPanel), 296);
      expect(node().value, '296 pixels');
      tester.semantics.performAction(
        find.semantics.byLabel('Largura do painel Fichário'),
        SemanticsAction.decrease,
      );
      await tester.pump();
      expect(widthOf(tester, BinderPanel), 280);
      semantics.dispose();
    });

    testWidgets('Dado o fichário em 360 e o Localizar em 400, quando abro o '
        'Localizar e o fecho, então cada um tem a sua', (tester) async {
      await pumpApp(
        tester,
        configure: (s) => s
          ..setPanelWidth(PanelId.fichario, 360)
          ..setPanelWidth(PanelId.localizar, 400),
      );
      expect(widthOf(tester, BinderPanel), 360);
      await tester.tap(find.text('Localizar').first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(widthOf(tester, FindPanel), 400);
      await tester.tap(find.text('Localizar').first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(FindPanel), findsNothing);
      expect(widthOf(tester, BinderPanel), 360);
    });

    testWidgets('Dado o fichário arrastado para 400, quando fecho e abro o '
        'painel (e o app, pelo Settings relido), então ele volta em 400', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('quill-larg-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/preferencias.json');
      final first = Settings(file);
      addTearDown(first.dispose);
      await pumpApp(tester, settings: first);
      await tester.drag(handle('Fichário'), const Offset(120, 0));
      await settle(tester);
      expect(widthOf(tester, BinderPanel), 400);

      // Pelo trilho: fecha e abre.
      await tester.tap(find.text('Fichário').first);
      await tester.pump();
      expect(find.byType(BinderPanel), findsNothing);
      await tester.tap(find.text('Fichário').first);
      await tester.pump();
      expect(widthOf(tester, BinderPanel), 400);

      await tester.pumpWidget(const SizedBox());
      final again = Settings(file);
      addTearDown(again.dispose);
      await pumpApp(tester, settings: again);
      expect(widthOf(tester, BinderPanel), 400);
    });

    testWidgets(
      'Dados os dois painéis em 480, em 800×600, então nada estoura',
      (tester) async {
        await pumpApp(
          tester,
          size: const Size(800, 600),
          configure: (s) => s
            ..inspector = true
            ..setPanelWidth(PanelId.fichario, 480)
            ..setPanelWidth(PanelId.formatar, 480),
        );
        expect(tester.takeException(), isNull);
        expect(widthOf(tester, BinderPanel), 240);
        expect(widthOf(tester, Inspector), 240);
      },
    );

    testWidgets('Dado o Clássico 97, então a alça existe e funciona pelo '
        'teclado', (tester) async {
      await pumpApp(tester, configure: (s) => s.useTheme('classico97'));
      expect(handle('Fichário'), findsOneWidget);
      await tabTo(tester, PanelId.fichario);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(widthOf(tester, BinderPanel), 296);
    });
  });

  // Achados da revisão cética (Fase 7).
  group('B1 · a alça não mexe no que não pode mudar', () {
    Future<Harness> narrow(WidgetTester tester) => pumpApp(
      tester,
      size: const Size(800, 600),
      configure: (s) => s
        ..inspector = true
        ..setPanelWidth(PanelId.fichario, 480),
    );

    testWidgets('Dada uma janela sem espaço, quando tento alargar pela tecla '
        'ou arrastando, então a largura guardada continua a mesma', (
      tester,
    ) async {
      final h = await narrow(tester);
      expect(widthOf(tester, BinderPanel), 240);
      await tabTo(tester, PanelId.fichario);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(h.settings.panelWidth(PanelId.fichario), 480, reason: 'a tecla');
      await tester.drag(handle('Fichário'), const Offset(100, 0));
      await settle(tester);
      expect(h.settings.panelWidth(PanelId.fichario), 480, reason: 'o arrasto');
    });

    testWidgets('Dada a alça com o foco, quando aperto Ctrl+Home, então a '
        'largura não muda: a tecla com Ctrl é dos atalhos', (tester) async {
      await pumpApp(tester);
      await tabTo(tester, PanelId.fichario);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await press(tester, LogicalKeyboardKey.home);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(widthOf(tester, BinderPanel), 280);
    });
  });

  group('As abas da nota na largura do painel (D-104)', () {
    Future<void> openTimeline(WidgetTester tester, {double? width}) async {
      final h = await pumpApp(
        tester,
        configure: (s) {
          if (width != null) s.setPanelWidth(PanelId.notas, width);
        },
      );
      writeNote(
        h.workspace.book.dir!,
        const Note(
          file: 'tempo.md',
          name: 'Cronologia',
          kind: NoteKind.timeline,
          body: '- Ano 1: o poço seca; ver [[Ana]]',
        ),
      );
      await tester.tap(find.text('Notas').first);
      await tester.pump(const Duration(milliseconds: 400));
      tester
          .state<NotesPanelState>(find.byType(NotesPanel))
          .openByName('Cronologia');
      await tester.pump();
    }

    final tabs = find.descendant(
      of: find.byType(NotesPanel),
      matching: find.byWidgetPredicate((w) => w is WSegmented),
    );

    void expectWhole(WidgetTester tester, String label) {
      final text = find.descendant(of: tabs, matching: find.text(label));
      expect(text, findsOneWidget, reason: label);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: text, matching: find.byType(RichText)),
      );
      expect(paragraph.didExceedMaxLines, isFalse, reason: '$label cortado');
    }

    for (final width in [null, 280.0]) {
      testWidgets('Dada uma linha do tempo no painel de ${width ?? 320}, então '
          'as três abas mostram o nome inteiro', (tester) async {
        await openTimeline(tester, width: width);
        for (final label in ['Texto', 'Ligações (1)', 'Linha do tempo']) {
          expectWhole(tester, label);
        }
      });
    }

    testWidgets(
      'Dada uma linha do tempo no painel de 240, então a aba Linha do '
      'tempo vira um ícone com o mesmo nome, e as outras ficam inteiras',
      (tester) async {
        await openTimeline(tester, width: 240);
        expectWhole(tester, 'Texto');
        expectWhole(tester, 'Ligações (1)');
        expect(
          find.descendant(of: tabs, matching: find.text('Linha do tempo')),
          findsNothing,
        );
        final icon = find.descendant(
          of: tabs,
          matching: find.bySemanticsLabel('Linha do tempo'),
        );
        expect(icon, findsOneWidget);
        await tester.tap(icon);
        await tester.pump();
        expect(find.text('Ano 1'), findsOneWidget);
      },
    );
  });

  group('B1 · os campos (as suspeitas)', () {
    testWidgets('Dada uma nota aberta num painel de 240, então o campo dos '
        'apelidos tem pelo menos 160 px (suspeita 1)', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.text('Notas').first);
      await tester.pump(const Duration(milliseconds: 400));
      tester.state<NotesPanelState>(find.byType(NotesPanel)).openByName('Ana');
      await tester.pump();
      // O painel sozinho, em 240.
      final panel = tester.widget(find.byType(NotesPanel));
      await tester.pumpWidget(
        themed(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: 240, child: panel),
          ),
          claro,
        ),
      );
      await tester.pump();
      tester.state<NotesPanelState>(find.byType(NotesPanel)).openByName('Ana');
      await tester.pump();
      final aliases = find.byWidgetPredicate(
        (w) => w is WTextField && w.label == 'Apelidos',
      );
      expect(tester.getSize(aliases).width, greaterThanOrEqualTo(160));
    });

    testWidgets('Dado o Formatar em 240, então cada recuo tem pelo menos 96 '
        'px, e "-1,25 cm" cabe sem cortar (suspeita 2)', (tester) async {
      await pumpApp(tester, configure: (s) => s.inspector = true);
      await tester.tap(find.bySemanticsLabel('Parágrafo').last);
      await tester.pump();
      final panel = tester.widget(find.byType(Inspector));
      await tester.pumpWidget(
        themed(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: 240, child: panel),
          ),
          claro,
        ),
      );
      await tester.pump();
      final fields = find.byType(MeasureField);
      expect(fields, findsNWidgets(3));
      for (final e in fields.evaluate()) {
        final field = find.byWidget(e.widget);
        expect(tester.getSize(field).width, greaterThanOrEqualTo(96));
        await tester.enterText(
          find.descendant(of: field, matching: find.byType(TextField)),
          '-1,25',
        );
        await tester.pump();
        final editable = tester.renderObject<RenderEditable>(
          find.descendant(
            of: field,
            matching: find.byElementPredicate(
              (el) =>
                  el.renderObject is RenderEditable &&
                  el.widget.runtimeType.toString() == '_Editable',
            ),
          ),
        );
        expect(
          editable.getMaxIntrinsicWidth(double.infinity),
          lessThanOrEqualTo(editable.size.width + 0.5),
          reason: '"-1,25" cortado em ${editable.size.width}',
        );
        expect(
          find.descendant(of: field, matching: find.text('cm')),
          findsOneWidget,
        );
      }
    });

    testWidgets('Dadas as Preferências com a interface em 200 %, em 1366×768, '
        'então nada estoura (suspeita 3)', (tester) async {
      // Sem documento: os bastidores entram nos Recentes, e não nas
      // Informações (que têm o seu cenário, abaixo).
      await pumpApp(
        tester,
        book: false,
        open: false,
        configure: (s) => s.uiScale = 2,
      );
      await _openBackstage(tester, 'Preferências');
      expect(tester.takeException(), isNull);
      for (final section in [
        'Geral',
        'Aparência',
        'Acessibilidade',
        'Privacidade',
        'Acesso rápido',
        'Atalhos de teclado',
      ]) {
        await tester.ensureVisible(find.text(section).last);
        await tester.pump();
        await tester.tap(find.text(section).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: section);
      }
    });

    testWidgets('Dadas as Informações dos bastidores com a interface em 200 %, '
        'em 1366×768, então nada estoura', (tester) async {
      await pumpApp(tester, book: false, configure: (s) => s.uiScale = 2);
      await _openBackstage(tester, null);
      expect(find.text('Informações'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Dados os dois painéis em 480, em 1366 com a interface em '
        '150 %, então a página tem pelo menos 360 px lógicos, ou um painel '
        'cede (suspeita 4)', (tester) async {
      await pumpApp(
        tester,
        configure: (s) => s
          ..uiScale = 1.5
          ..inspector = true
          ..setPanelWidth(PanelId.fichario, 480)
          ..setPanelWidth(PanelId.formatar, 480),
      );
      expect(tester.takeException(), isNull);
      // 910,7 lógicos, menos os trilhos (168), não dão 360 + 240 + 240: os
      // dois cedem até o mínimo, e a página fica com o resto.
      expect(widthOf(tester, BinderPanel), 240);
      expect(widthOf(tester, Inspector), 240);
      expect(widthOf(tester, DocumentView), greaterThan(200));
    });

    testWidgets('Dados os dois painéis em 480, em 1366 sem ampliar, então a '
        'página fica com 360 px, e o da direita cede', (tester) async {
      await pumpApp(
        tester,
        configure: (s) => s
          ..inspector = true
          ..setPanelWidth(PanelId.fichario, 480)
          ..setPanelWidth(PanelId.formatar, 480),
      );
      expect(widthOf(tester, BinderPanel), 480);
      expect(widthOf(tester, Inspector), 1366 - 168 - 480 - 360);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Dada a interface em 200 %, então um painel de 240 tem 480 '
        'pixels físicos (as larguras são lógicas)', (tester) async {
      await pumpApp(
        tester,
        configure: (s) => s
          ..uiScale = 2
          ..setPanelWidth(PanelId.fichario, 240),
      );
      expect(widthOf(tester, BinderPanel), 240);
      final box = tester.getRect(find.byType(BinderPanel));
      expect(box.width, 480, reason: 'na tela, o zoom dobra');
      expect(tester.takeException(), isNull);
    });
  });
}

Future<void> _openBackstage(WidgetTester tester, String? section) async {
  await tester.tap(find.text('Arquivo'));
  await tester.pumpAndSettle();
  if (section == null) return;
  await tester.scrollUntilVisible(
    find.text(section),
    60,
    scrollable: find
        .descendant(
          of: find.byType(FilePanel),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.ensureVisible(find.text(section).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(section).first);
  await tester.pumpAndSettle();
}
