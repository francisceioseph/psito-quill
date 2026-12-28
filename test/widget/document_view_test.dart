import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/l10n/gen/app_localizations.dart';
import 'package:psito_quill/src/commands/command_registry.dart';
import 'package:psito_quill/src/commands/commands_document.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/kit/fake/fake_quill_kit.dart';
import 'package:psito_quill/src/kit/lok/vcl_keys.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill/src/ui/organisms/document_view.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';
import 'package:psito_quill/src/ui/tokens/tokens.dart';

import '../support/harness.dart';
import 'helpers.dart';

class _EditorSession {
  _EditorSession(this.harness)
    : kit = harness.kit,
      doc = harness.doc,
      commands = CommandRegistry();

  final Harness harness;
  final FakeQuillKit kit;
  final DocumentController doc;
  final CommandRegistry commands;

  void dispose() => harness.dispose();
}

ScrollPosition _scrollPosition(WidgetTester tester, AxisDirection direction) {
  final finder = find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == direction,
  );
  return tester.state<ScrollableState>(finder.first).position;
}

Future<void> _withControl(
  WidgetTester tester,
  Future<void> Function() action,
) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  addTearDown(() => tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft));
  await action();
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
}

void main() {
  _EditorSession? session;

  Future<_EditorSession> pumpEditor(
    WidgetTester tester, {
    String? lockOwner,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final s = session = _EditorSession(Harness());
    s.doc.open('/livro/cap.docx', lockOwner: lockOwner);

    await tester.pumpWidget(
      themed(
        Builder(
          builder: (context) {
            if (s.commands.all.isEmpty) {
              registerEditorCommands(
                s.commands,
                doc: s.doc,
                workspace: s.harness.workspace,
                l10n: AppLocalizations.of(context),
              );
            }
            return DocumentView(
              doc: s.doc,
              commands: s.commands,
              semanticLabel: 'Documento',
            );
          },
        ),
        claro,
      ),
    );
    await tester.pump();
    return s;
  }

  tearDown(() {
    session?.dispose();
    session = null;
  });

  group('PageGeometry e ladrilhos', () {
    test('twips ↔ pixels centralizados e recorte visível', () {
      const g = PageGeometry(
        zoom: 1,
        viewSize: Size(1200, 800),
        documentTwips: Size(12000, 30000),
      );
      expect(g.documentWidth, 800);
      expect(g.origin, const Offset(200, 24));
      expect(
        g.toTwips(const Offset(200 + 100, 24 + 10)),
        const Offset(1500, 150),
      );
      expect(g.visibleTwips(0, 24), const Rect.fromLTWH(0, 0, 12000, 12000));
      expect(g.visibleTwips(0, 24 + 25000 / 15).bottom, 30000);
    });

    test('zoom alto estoura a largura e permite rolagem lateral', () {
      const g = PageGeometry(
        zoom: 3,
        viewSize: Size(1200, 800),
        documentTwips: Size(12000, 30000),
      );
      expect(g.contentWidth, 2400 + 48);
      expect(g.origin.dx, 24);
      final visible = g.visibleTwips(624, 24);
      expect(visible.left, 3000);
      expect(visible.width, 6000);
    });

    test('zoom ancorado preserva o ponto sob a âncora', () {
      const before = PageGeometry(
        zoom: 1,
        viewSize: Size(1200, 800),
        documentTwips: Size(12000, 30000),
      );
      const after = PageGeometry(
        zoom: 2,
        viewSize: Size(1200, 800),
        documentTwips: Size(12000, 30000),
      );
      const anchor = Offset(600, 400);
      const scroll = Offset(0, 1000);
      final docPoint = before.toTwips(anchor + scroll);
      final adjustedScroll = after.scrollFor(docPoint, anchor);
      expect(after.toTwips(anchor + adjustedScroll), docPoint);
    });

    test('ladrilhos encostam sem fresta em escalas fracionárias', () {
      for (final scale in [1000, 1100, 1250, 1500]) {
        for (var col = 0; col < 10; col++) {
          final current = tileRectTwips(TileKey(col, 0, scale), 256);
          final next = tileRectTwips(TileKey(col + 1, 0, scale), 256);
          expect(
            current.right,
            next.left,
            reason: 'escala $scale, coluna $col',
          );
        }
      }
    });
  });

  group('Renderização, rolagem e zoom', () {
    testWidgets('abre o documento e pede ladrilhos iniciais', (tester) async {
      final s = await pumpEditor(tester);
      expect(s.kit.viewports, isNotEmpty);
      expect(s.doc.tiles, isNotEmpty);
      expect(find.byType(Texture), findsNothing);
    });

    testWidgets('rolar verticalmente solicita nova área ao motor', (
      tester,
    ) async {
      final s = await pumpEditor(tester);
      final beforeTop = s.kit.viewports.last.$2.top;
      await tester.drag(find.byType(DocumentView), const Offset(0, -400));
      await tester.pump();
      expect(s.kit.viewports.last.$2.top, greaterThan(beforeTop));
    });

    testWidgets('zoom mantém o ponto central da tela estável', (tester) async {
      final s = await pumpEditor(tester);
      final vertical = _scrollPosition(tester, AxisDirection.down);
      vertical.jumpTo(1500);
      await tester.pump();

      const viewSize = Size(1200, 800);
      final before = PageGeometry(
        zoom: 1,
        viewSize: viewSize,
        documentTwips: s.kit.documentSize,
      );
      final centerTwips = before.toTwips(Offset(600, 400 + vertical.pixels));

      s.doc.setZoom(2);
      await tester.pump();
      await tester.pump();

      final after = PageGeometry(
        zoom: 2,
        viewSize: viewSize,
        documentTwips: s.kit.documentSize,
      );
      final horizontal = _scrollPosition(tester, AxisDirection.right);
      final currentTwips = after.toTwips(
        Offset(600 + horizontal.pixels, 400 + vertical.pixels),
      );

      expect(
        (currentTwips - centerTwips).distance,
        lessThan(30),
        reason: 'margem máxima esperada na conversão twips/pixel',
      );
    });

    testWidgets('ladrilhos anteriores permanecem até os novos chegarem', (
      tester,
    ) async {
      final s = await pumpEditor(tester);
      final previousKeys = s.doc.tiles.map((t) => t.key).toSet();

      s.doc.setZoom(1.5);
      await tester.pump();
      await tester.pump();

      expect(s.doc.staleTiles.map((t) => t.key).toSet(), previousKeys);
      expect(
        s.doc.tiles.every(
          (t) => t.key.scaleMilli != previousKeys.first.scaleMilli,
        ),
        isTrue,
      );
    });

    testWidgets('Ctrl + roda do mouse ajusta zoom e pede nova resolução', (
      tester,
    ) async {
      final s = await pumpEditor(tester);
      final center = tester.getCenter(find.byType(DocumentView));

      await _withControl(tester, () async {
        await tester.sendEventToBinding(
          PointerScrollEvent(
            position: center,
            scrollDelta: const Offset(0, -50),
          ),
        );
      });
      await tester.pump();
      await tester.pump();

      expect(s.doc.zoom, closeTo(1.1, 1e-9));
      expect(
        s.kit.viewports.last.$1,
        (tester.view.devicePixelRatio * 1100).round(),
      );
    });
  });

  group('Teclado, IME e modo somente leitura', () {
    testWidgets('texto entra pelo IME; Enter e setas vão ao motor', (
      tester,
    ) async {
      final s = await pumpEditor(tester);
      expect(tester.testTextInput.hasAnyClients, isTrue);

      tester.testTextInput.updateEditingValue(
        const TextEditingValue(text: 'a'),
      );
      await tester.pump();
      expect(s.kit.text, 'a');
      expect(s.kit.keys.first, (KeyEventType.input, 0x61, 0));

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);

      final specialKeys = s.kit.keys
          .where((k) => k.$1 == KeyEventType.input && k.$3 != 0)
          .map((k) => k.$3);
      expect(specialKeys, [VclKey.enter, VclKey.left]);
    });

    testWidgets('o Insert sozinho não chega ao motor', (tester) async {
      final s = await pumpEditor(tester);
      s.kit.keys.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.insert);
      expect(s.kit.keys, isEmpty);
    });

    testWidgets('composição de acento (´ + e) atualiza pré-edição e confirma', (
      tester,
    ) async {
      final s = await pumpEditor(tester);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '´',
          composing: TextRange(start: 0, end: 1),
        ),
      );
      await tester.pump();
      expect(s.kit.preedit, '´');
      expect(s.kit.text, '');

      // Backspace durante pré-edição pertence ao IME, não ao documento.
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      expect(s.kit.keys, isEmpty);

      tester.testTextInput.updateEditingValue(
        const TextEditingValue(text: 'é'),
      );
      await tester.pump();
      expect(s.kit.preedit, '');
      expect(s.kit.text, 'é');
    });

    testWidgets('cancelar pré-edição limpa o texto pendente do motor', (
      tester,
    ) async {
      final s = await pumpEditor(tester);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '´',
          composing: TextRange(start: 0, end: 1),
        ),
      );
      await tester.pump();
      expect(s.kit.preedit, '´');

      tester.testTextInput.updateEditingValue(TextEditingValue.empty);
      await tester.pump();
      expect(s.kit.preedit, '');
      expect(s.kit.text, '');
    });

    testWidgets('Ctrl+letra sem atalho não dispara comando nem tecla', (
      tester,
    ) async {
      final s = await pumpEditor(tester);
      await _withControl(tester, () async {
        await tester.sendKeyEvent(LogicalKeyboardKey.keyL, character: 'l');
      });
      expect(s.kit.keys, isEmpty);
      expect(s.kit.unoCommands, isEmpty);
    });

    testWidgets('Ctrl+seta envia modificador Mod1 ao motor', (tester) async {
      final s = await pumpEditor(tester);
      await _withControl(tester, () async {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      });
      expect(s.kit.keys.first.$3, VclKey.right | VclKey.mod1);
    });

    testWidgets('Ctrl+N executa negrito sem inserir texto literal', (
      tester,
    ) async {
      final s = await pumpEditor(tester);
      await _withControl(tester, () async {
        await tester.sendKeyEvent(LogicalKeyboardKey.keyN, character: 'n');
      });
      expect(s.kit.unoCommands, ['.uno:Bold']);
      expect(s.kit.keys, isEmpty);
    });

    testWidgets('somente leitura permite navegar, mas não edita nem abre IME', (
      tester,
    ) async {
      final s = await pumpEditor(tester, lockOwner: 'Maria');
      expect(tester.testTextInput.hasAnyClients, isFalse);

      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);

      expect(s.kit.keys.map((k) => k.$3).toSet(), {VclKey.down});
      expect(s.kit.text, isEmpty);
    });
  });

  group('Mouse e cursor', () {
    testWidgets('clique triplo envia contagem de cliques 1, 2 e 4', (
      tester,
    ) async {
      final s = await pumpEditor(tester);
      final center = tester.getCenter(find.byType(DocumentView));

      for (var i = 0; i < 3; i++) {
        await tester.tapAt(center);
        await tester.pump(const Duration(milliseconds: 120));
      }

      final clickCounts = s.kit.mice
          .where((m) => m.$1 == MouseEventType.down)
          .map((m) => m.$4);
      expect(clickCounts, [1, 2, 4]);
    });

    testWidgets('clique converte coordenadas de tela para twips', (
      tester,
    ) async {
      final s = await pumpEditor(tester);
      const docWidthPx = 12474 / 15;
      // O documento começa num pixel inteiro da tela (D-148).
      final ratio = tester.view.devicePixelRatio;
      final left = ((1200 - docWidthPx) / 2 * ratio).floorToDouble() / ratio;
      final origin =
          tester.getTopLeft(find.byType(DocumentView)) + Offset(left, 24);

      await tester.tapAt(origin + const Offset(100, 50));

      expect(s.kit.mice.first.$1, MouseEventType.down);
      expect(s.kit.mice.first.$2, closeTo(1500, 1));
      expect(s.kit.mice.first.$3, closeTo(750, 1));
    });

    Future<void> comShift(
      WidgetTester tester,
      Future<void> Function() action,
    ) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      addTearDown(() => tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft));
      await action();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    }

    testWidgets(
      'Dado o Shift preso, quando a página é clicada, o down e o up vão com '
      '4096',
      (tester) async {
        final s = await pumpEditor(tester);
        final center = tester.getCenter(find.byType(DocumentView));
        await comShift(tester, () => tester.tapAt(center));
        expect(s.kit.mice.map((m) => m.$1), [
          MouseEventType.down,
          MouseEventType.up,
        ]);
        expect(s.kit.mouseModifiers, [VclKey.shift, VclKey.shift]);
      },
    );

    testWidgets('Sem modificador, os cliques vão com 0', (tester) async {
      final s = await pumpEditor(tester);
      await tester.tapAt(tester.getCenter(find.byType(DocumentView)));
      expect(s.kit.mouseModifiers, [0, 0]);
    });

    testWidgets('Dado o Shift preso, quando se arrasta, os move vão com 4096', (
      tester,
    ) async {
      final s = await pumpEditor(tester);
      final center = tester.getCenter(find.byType(DocumentView));
      await comShift(tester, () async {
        final g = await tester.startGesture(center);
        await g.moveBy(const Offset(40, 0));
        await g.moveBy(const Offset(40, 10));
        await g.up();
      });
      final moves = [
        for (var i = 0; i < s.kit.mice.length; i++)
          if (s.kit.mice[i].$1 == MouseEventType.move) s.kit.mouseModifiers[i],
      ];
      expect(moves, isNotEmpty);
      expect(moves.toSet(), {VclKey.shift});
      expect(s.kit.mouseModifiers.toSet(), {VclKey.shift});
    });

    testWidgets(
      'Dado o Ctrl preso, o clique vai com 0 e contagem 1, e o caminho do '
      'link continua',
      (tester) async {
        final s = await pumpEditor(tester);
        DocLink? aberto;
        s.doc.onLinkClicked = (l) => aberto = l;
        final center = tester.getCenter(find.byType(DocumentView));
        await _withControl(tester, () => tester.tapAt(center));
        expect(s.kit.mice.map((m) => m.$4), [1, 1]);
        expect(s.kit.mouseModifiers, [0, 0]);
        const link = DocLink('site', 'https://exemplo.org');
        s.kit.emit(
          const CursorMoved(Rect.fromLTWH(1440, 1440, 0, 276), link: link),
        );
        expect(aberto, link);

        // Fora de um link, seleciona a frase (o clique triplo do motor, 3).
        s.kit.mice.clear();
        s.kit.mouseModifiers.clear();
        s.kit.emit(const CursorMoved(Rect.fromLTWH(1440, 1440, 0, 276)));
        // Noutro lugar: o contador de cliques usa o relógio de verdade.
        await _withControl(
          tester,
          () => tester.tapAt(center + const Offset(120, 80)),
        );
        await tester.pump(const Duration(milliseconds: 400));
        expect(s.kit.mice.map((m) => m.$4), [1, 1, 3, 3]);
        expect(s.kit.mouseModifiers, [0, 0, 0, 0]);
      },
    );

    testWidgets(
      'cursor aparece ao abrir, pisca e respeita visibilidade do LOK',
      (tester) async {
        final s = await pumpEditor(tester);
        final blink = const QuillMotion().caretBlink;

        bool isCaretVisible() => tester
            .widgetList<ColoredBox>(find.byType(ColoredBox))
            .any((box) => box.color == claro.colors.cursor);

        expect(isCaretVisible(), isTrue);

        await tester.pump(blink);
        expect(isCaretVisible(), isFalse);

        await tester.pump(blink);
        expect(isCaretVisible(), isTrue);

        s.kit.emit(const CursorVisibility(false));
        await tester.pump();
        expect(isCaretVisible(), isFalse);
      },
    );

    testWidgets('cursor e seleção refletem cores do tema', (tester) async {
      await pumpEditor(tester);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(text: 'a'),
      );
      await tester.pump();

      final colors = tester
          .widgetList<ColoredBox>(find.byType(ColoredBox))
          .map((box) => box.color)
          .toSet();

      expect(colors, contains(claro.colors.cursor));
      expect(colors, contains(claro.colors.backdrop));
    });
  });
  group('o Tab e o Backspace no começo do parágrafo (M5, D-102)', () {
    String macro(String name, [String args = '']) =>
        'macro:///PsitoQuill.Referencias.$name($args)';

    /// O cursor a [mm100] da margem esquerda (o recuo e a primeira linha
    /// valem zero): o x da primeira linha é o 0.
    Future<_EditorSession> pumpAt(WidgetTester tester, double mm100) async {
      final s = await pumpEditor(tester);
      s.kit.emit(
        const RulerUpdated(
          RulerInfo(
            pageWidth: 21001,
            leftMargin: 2000,
            textWidth: 18000,
            pageOffset: 501,
          ),
        ),
      );
      s.kit.emit(
        CursorMoved(
          Rect.fromLTWH((501 + 2000 + mm100) * 1440 / 2540, 1000, 0, 276),
        ),
      );
      await tester.pump();
      return s;
    }

    testWidgets('Dado o cursor no x da primeira linha, quando aperto Tab, '
        'então o kit recebe a RecuoNoTab pelo userKit, e o cursor quieto '
        'desliga', (tester) async {
      final s = await pumpAt(tester, 0);
      s.doc.debugSetCursorQuiet(true);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(s.kit.unoCommands.last, macro('RecuoNoTab', '"0"'));
      expect(
        s.kit.keys.where((k) => k.$3 == VclKey.tab),
        isEmpty,
        reason: 'a tecla não vai também',
      );
      expect(s.doc.cursorQuiet, isFalse);
    });

    testWidgets('Dado o cursor no meio do texto, quando aperto Tab, então o '
        'kit recebe a tecla, e nenhuma macro', (tester) async {
      final s = await pumpAt(tester, 900);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(s.kit.keys.where((k) => k.$3 == VclKey.tab), isNotEmpty);
      expect(s.kit.unoCommands.where((c) => c.startsWith('macro:')), isEmpty);
    });

    testWidgets('Dado o cursor no meio do texto, quando aperto Backspace dez '
        'vezes, então o kit recebe a tecla, e nenhuma macro, nenhum uno', (
      tester,
    ) async {
      final s = await pumpAt(tester, 900);
      final before = s.kit.unoCommands.length;
      for (var i = 0; i < 10; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      }
      await tester.pump();
      expect(
        s.kit.keys.where((k) => k.$3 == VclKey.backspace || k.$2 == 8),
        isNotEmpty,
      );
      expect(s.kit.unoCommands.length, before);
    });

    testWidgets('Shift+Tab no x da primeira linha vai à macro com a volta', (
      tester,
    ) async {
      final s = await pumpAt(tester, 0);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(s.kit.unoCommands.last, macro('RecuoNoTab', '"1"'));
    });
  });
}
