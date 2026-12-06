// Acessibilidade (Etapa 9, D-067): os temas de alto contraste, o texto da
// interface a 200 %, os botões maiores, o cursor, reduzir movimento, o zoom
// ao abrir e o documento para o leitor de tela.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill/src/ui/atoms/w_switch.dart';
import 'package:psito_quill/src/ui/organisms/document_view.dart';
import 'package:psito_quill/src/ui/organisms/inspector.dart';
import 'package:psito_quill/src/ui/organisms/ribbon.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';
import 'package:psito_quill/src/ui/tokens/tokens.dart';

import 'package:psito_quill/src/ui/atoms/w_dropdown.dart';

import '../support/harness.dart';

void main() {
  Harness? current;

  Future<Harness> pumpApp(
    WidgetTester tester, {
    Size size = const Size(1500, 900),
    void Function(Harness h)? before,
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    final h = current = Harness();
    before?.call(h);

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
    await tester.pump();
    return h;
  }

  tearDown(() {
    current?.dispose();
    current = null;
  });

  group('Temas de alto contraste', () {
    for (final id in ['altoContrasteEscuro', 'altoContrasteClaro']) {
      testWidgets('tema $id ajusta moldura e papel do motor', (tester) async {
        final h = await pumpApp(tester, before: (h) => h.settings.useTheme(id));
        final theme = themeById(id);

        final scaffoldColor = Theme.of(tester.element(find.byType(Scaffold)))
            .scaffoldBackgroundColor;
        expect(scaffoldColor, theme.colors.surface);

        // O escuro pede o papel claro irmão e inverte os ladrilhos (D-074).
        final paper = enginePaper(theme);
        expect(h.kit.unoArgs.any((arg) => arg.contains(paper.scheme)), isTrue);
        expect(h.kit.paperInverts.last, paper.invert);
        expect(paper.invert == null, theme.brightness == Brightness.light);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Escala da interface e densidade', () {
    for (final (size, scale) in const [
      (Size(1366, 768), 1.5),
      (Size(1920, 1080), 2.0),
      (Size(2560, 1440), 2.0),
    ]) {
      testWidgets(
        'escala ${(scale * 100).round()} % em ${size.width.toInt()} px sem vazamento em faixa ou inspetor',
        (tester) async {
          await pumpApp(
            tester,
            size: size,
            before: (h) {
              h.settings
                ..uiScale = scale
                ..inspector = true;
            },
          );
          await tester.pumpAndSettle();

          final ribbonContext = tester.element(find.byType(Ribbon));
          expect(
            MediaQuery.sizeOf(ribbonContext).width,
            size.width / scale,
            reason: 'a área lógica encolhe proporcionalmente à escala da UI',
          );
          expect(
            MediaQuery.devicePixelRatioOf(ribbonContext),
            closeTo(tester.view.devicePixelRatio * scale, 0.001),
          );
          expect(
            tester.getRect(find.byType(Ribbon)).width,
            closeTo(size.width, 1),
          );
          expect(find.byType(Inspector), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('escala a 200 % mantém o tamanho da página na tela (D-070)', (
      tester,
    ) async {
      Future<(int scaleMilli, double tileWidth)> measureAtScale(
        double scale,
      ) async {
        final h = await pumpApp(
          tester,
          before: (h) => h.settings.uiScale = scale,
        );
        await tester.pumpAndSettle();

        final scaleMilli = h.kit.viewports.last.$1;
        final paper = QuillTokens.of(tester.element(find.byType(DocumentView)))
            .colors
            .paper;
        final firstTile = find
            .descendant(
              of: find.byType(DocumentView),
              matching: find.byWidgetPredicate(
                (w) => w is ColoredBox && w.color == paper,
              ),
            )
            .first;
        final width = tester.getRect(firstTile).width;

        current?.dispose();
        current = null;
        await tester.pumpWidget(const SizedBox());
        return (scaleMilli, width);
      }

      final (normalScale, normalTileWidth) = await measureAtScale(1);
      final (scaled200, scaled200TileWidth) = await measureAtScale(2);

      expect(scaled200, normalScale);
      expect(scaled200TileWidth, closeTo(normalTileWidth, 0.5));
    });

    testWidgets('densidade confortável eleva altura de controle para 44 px', (
      tester,
    ) async {
      await pumpApp(tester, before: (h) => h.settings.comfortable = true);
      final controlHeight = QuillTokens.of(tester.element(find.byType(Ribbon)))
          .density
          .control;
      expect(controlHeight, 44);
      expect(tester.takeException(), isNull);
    });
  });

  group('Cursor, movimento e zoom inicial', () {
    testWidgets('espessura e piscar do cursor vêm das preferências', (
      tester,
    ) async {
      await pumpApp(
        tester,
        before: (h) {
          h.settings
            ..caretWidth = 3
            ..caretBlink = false;
        },
      );
      final view = tester.widget<DocumentView>(find.byType(DocumentView));
      expect(view.caretWidth, 3);
      expect(view.caretBlink, isFalse);
    });

    testWidgets('reduzir movimento desativa animações e zera durações', (
      tester,
    ) async {
      await pumpApp(tester, before: (h) => h.settings.reduceMotion = true);
      final ctx = tester.element(find.byType(Ribbon));
      expect(MediaQuery.disableAnimationsOf(ctx), isTrue);
      expect(QuillTokens.of(ctx).motion.fast, Duration.zero);
    });

    testWidgets('zoom ao abrir em largura altera o zoom inicial', (
      tester,
    ) async {
      final h = await pumpApp(
        tester,
        before: (h) => h.settings.zoomOnOpen = 'largura',
      );
      await tester.pumpAndSettle();
      expect(h.doc.zoom, isNot(1.0));
    });
  });

  group('Leitor de tela e preferências', () {
    testWidgets('expõe parágrafo, cursor e alterna estado no motor', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      var disposed = false;
      void disposeHandle() {
        if (!disposed) {
          disposed = true;
          handle.dispose();
        }
      }

      addTearDown(disposeHandle);

      final h = await pumpApp(tester);
      expect(h.kit.accessibility, isEmpty);

      h.settings.screenReaderDoc = true;
      await tester.pump();
      await tester.pump();
      expect(h.kit.accessibility, [true]);

      h.kit.emit(const A11yParagraph('Era uma vez um livro.', 7));
      await tester.pump();

      final docSemantics = find.byType(DocumentSemantics);
      final initialNode = tester.getSemantics(docSemantics);
      expect(initialNode.value, 'Era uma vez um livro.');
      expect(
        initialNode.textSelection,
        const TextSelection.collapsed(offset: 7),
      );
      expect(initialNode.flagsCollection.isTextField, isTrue);

      h.kit.emit(const A11yCaret(12));
      await tester.pump();
      expect(
        tester.getSemantics(docSemantics).textSelection,
        const TextSelection.collapsed(offset: 12),
      );

      h.settings.screenReaderDoc = false;
      await tester.pump();
      await tester.pump();
      expect(h.kit.accessibility, [true, false]);
      expect(tester.getSemantics(docSemantics).value, isEmpty);

      disposeHandle();
    });

    testWidgets(
      'Preferências › Acessibilidade altera botões maiores e escala 200 %',
      (tester) async {
        final h = await pumpApp(tester);

        await tester.tap(find.text('Arquivo'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Preferências'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Acessibilidade'));
        await tester.pumpAndSettle();

        expect(find.text('Tamanho da interface'), findsOneWidget);

        await tester.tap(
          find.byWidgetPredicate(
            (w) => w is WSwitch && w.label == 'Botões maiores',
          ),
        );
        await tester.pumpAndSettle();
        expect(h.settings.comfortable, isTrue);

        // O tamanho é um menu com os passos de 10 % (B3).
        await tester.tap(find.byType(WDropdown<double>));
        await tester.pumpAndSettle();
        final item = find.widgetWithText(MenuItemButton, '200 %');
        await tester.ensureVisible(item);
        await tester.pumpAndSettle();
        await tester.tap(item);
        await tester.pumpAndSettle();
        expect(h.settings.uiScale, 2);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
