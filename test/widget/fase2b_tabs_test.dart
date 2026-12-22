// A fileira das abas de documentos (D-054): aparece com duas, troca no
// clique e no Ctrl+Tab, fecha no X, no clique do meio e no Ctrl+W.
import 'package:flutter/gestures.dart' show kMiddleMouseButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/ui/organisms/doc_tabs.dart';

import '../support/harness.dart';

void main() {
  Harness? current;

  Future<Harness> pumpApp(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1920, 1080));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    final h = current = Harness();
    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
      ),
    );
    await tester.pump();
    return h;
  }

  tearDown(() {
    current?.dispose();
    current = null;
  });

  Future<void> pressCtrl(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    addTearDown(() => tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft));
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
  }

  group('Visibilidade e geometria da aba', () {
    testWidgets(
      'oculta fileira com uma aba e exibe nomes e ação de fechar com duas',
      (tester) async {
        final h = await pumpApp(tester);

        h.doc.open('/livro/cap1.odt');
        await tester.pump();
        expect(find.byType(DocTabStrip), findsNothing);

        h.doc.open('/livro/cap2.odt');
        await tester.pump();
        await tester.pump();

        expect(find.byType(DocTabStrip), findsOneWidget);
        expect(find.text('cap1.odt'), findsOneWidget);
        // Na aba e na barra de status.
        expect(find.text('cap2.odt'), findsNWidgets(2));
        expect(find.bySemanticsLabel('Fechar cap1.odt'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('botão fechar fica contido dentro do fundo da aba ativa', (
      tester,
    ) async {
      final h = await pumpApp(tester);
      h.doc.open('/livro/cap1.odt');
      h.doc.open('/livro/cap2.odt');
      await tester.pump();
      await tester.pump();

      final closeRect = tester.getRect(
        find.bySemanticsLabel('Fechar cap2.odt'),
      );
      final name = find.descendant(
        of: find.byType(DocTabStrip),
        matching: find.text('cap2.odt'),
      );
      final nameRect = tester.getRect(name);

      // O fundo da aba: o AnimatedContainer em volta do nome que tem também o X.
      final tabBackground = find
          .ancestor(of: name, matching: find.byType(AnimatedContainer))
          .evaluate()
          .firstWhere(
            (element) => (element.renderObject! as RenderBox).paintBounds
                .shift(
                  tester.getTopLeft(
                    find.byElementPredicate((x) => x == element),
                  ),
                )
                .contains(closeRect.center),
          );

      final tabRect = tester.getRect(
        find.byElementPredicate((x) => x == tabBackground),
      );
      final decoration =
          (tabBackground.widget as AnimatedContainer).decoration
              as BoxDecoration?;

      expect(decoration?.color, isNotNull, reason: 'a aba da tela tem fundo');
      expect(tabRect.contains(nameRect.center), isTrue);
      expect(tabRect.right, greaterThanOrEqualTo(closeRect.right));
      expect(tester.takeException(), isNull);
    });
  });

  group('Navegação e fechamento de abas', () {
    testWidgets(
      'clicar alterna aba ativa e mantém indicador de alterações não salvas',
      (tester) async {
        final h = await pumpApp(tester);
        h.doc.open('/livro/cap1.odt');
        h.doc.open('/livro/cap2.odt');
        h.kit.emitState('.uno:ModifiedStatus', 'true');
        await tester.pump();
        await tester.pump();

        expect(
          find.bySemanticsLabel('cap2.odt, com alterações não salvas'),
          findsOneWidget,
        );

        await tester.tap(find.text('cap1.odt'));
        await tester.pump();
        await tester.pump();

        expect(h.doc.path, '/livro/cap1.odt');
        expect(h.kit.activeId, h.doc.tabs.first.engineId);
        expect(
          find.bySemanticsLabel('cap2.odt, com alterações não salvas'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Ctrl+Tab cicla abas; Ctrl+W e clique do meio fecham até ocultar a fileira',
      (tester) async {
        final h = await pumpApp(tester);
        h.doc.open('/livro/cap1.odt');
        h.doc.open('/livro/cap2.odt');
        h.doc.open('/livro/cap3.odt');
        await tester.pump();
        await tester.pump();

        await pressCtrl(tester, LogicalKeyboardKey.tab);
        expect(
          h.doc.path,
          '/livro/cap1.odt',
          reason: 'depois da última, a primeira',
        );

        await pressCtrl(tester, LogicalKeyboardKey.keyW);
        await tester.pump();
        expect(h.doc.tabs.map(h.doc.tabPath), [
          '/livro/cap2.odt',
          '/livro/cap3.odt',
        ]);

        final middleClick = await tester.startGesture(
          tester.getCenter(find.text('cap3.odt')),
          buttons: kMiddleMouseButton,
        );
        await middleClick.up();
        await tester.pump();
        await tester.pump();

        expect(h.doc.tabs, hasLength(1));
        expect(find.byType(DocTabStrip), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
