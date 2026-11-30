// A régua na tela (Fase 2B, Etapa 4, D-046): aparece com o documento,
// arrastar e o teclado mudam os recuos, e Exibir › Régua esconde.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/kit/fake/fake_quill_kit.dart';
import 'package:psito_quill/src/ui/organisms/ruler.dart';

import '../support/harness.dart';

void main() {
  late Harness h;
  late FakeQuillKit kit;
  Harness? current;

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1500, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    h = current = Harness();
    kit = h.kit;
    h.settings.inspector = false;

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
  }

  tearDown(() {
    current?.dispose();
    current = null;
  });

  group('Visibilidade e alternância da régua', () {
    testWidgets(
      'exibe réguas horizontal e vertical com marcas semânticas ao abrir',
      (tester) async {
        await pumpApp(tester);

        expect(find.byType(HorizontalRuler), findsOneWidget);
        expect(find.byType(VerticalRuler), findsOneWidget);
        expect(find.bySemanticsLabel('Recuo esquerdo'), findsOneWidget);
        expect(
          find.bySemanticsLabel('Recuo da primeira linha'),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('Recuo direito'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Exibir › Régua oculta a régua e persiste preferência', (
      tester,
    ) async {
      await pumpApp(tester);

      await tester.tap(find.text('Exibir'));
      await tester.pump();
      await tester.tap(find.byTooltip('Régua'));
      await tester.pump();

      expect(find.byType(HorizontalRuler), findsNothing);
      expect(h.settings.ruler, isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  group('Manipulação dos recuos por arraste e teclado', () {
    testWidgets(
      'arrastar recuo esquerdo envia margens apenas ao soltar o ponteiro',
      (tester) async {
        await pumpApp(tester);

        final leftIndent = tester.getCenter(
          find.bySemanticsLabel('Recuo esquerdo'),
        );
        final commandsBefore = kit.unoCommands.length;

        final gesture = await tester.startGesture(leftIndent);
        await gesture.moveBy(const Offset(60, 0));
        await tester.pump();

        expect(
          kit.unoCommands.length,
          commandsBefore,
          reason: 'no meio do arrasto, nada vai ao motor',
        );

        await gesture.up();
        await tester.pump();

        expect(kit.unoCommands.last, '.uno:LeftRightParaMargin');
        expect(kit.unoArgs.last, contains('LRSpace.LeftMargin'));
        expect(kit.unoArgs.last, contains('LRSpace.FirstLineIndent'));

        // O duplo clique da régua espera o segundo toque.
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'seta para a esquerda na marca de recuo direito ajusta em 1 mm (100 twips)',
      (tester) async {
        await pumpApp(tester);

        final rightIndentBox = find
            .descendant(
              of: find.bySemanticsLabel('Recuo direito'),
              matching: find.byType(SizedBox),
            )
            .first;
        Focus.of(tester.element(rightIndentBox)).requestFocus();
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump();

        expect(kit.unoCommands.last, '.uno:LeftRightParaMargin');
        expect(
          kit.unoArgs.last,
          contains('"LRSpace.RightMargin":{"type":"long","value":100}'),
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
