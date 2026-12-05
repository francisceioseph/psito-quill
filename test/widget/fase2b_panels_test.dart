// Os painéis na largura que têm (D-056): as cores numa linha só, e as ações
// (estilo, limpar formatação) na largura toda, sem cortar o nome.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/ui/atoms/w_color_swatch.dart';
import 'package:psito_quill/src/ui/atoms/w_dropdown.dart';
import 'package:psito_quill/src/ui/molecules/panel_action.dart';
import 'package:psito_quill/src/ui/organisms/outline_panel.dart';
import 'package:psito_quill/src/ui/organisms/status_bar.dart';
import 'package:psito_quill/src/ui/organisms/styles_panel.dart';

import '../support/harness.dart';

Future<Harness> _pumpQuillApp(
  WidgetTester tester, {
  required Size size,
  void Function(Harness h)? configure,
}) async {
  // A janela, e não só a superfície do teste: os painéis se ajustam à largura
  // dela (D-104).
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);

  final h = Harness();
  addTearDown(h.dispose);
  configure?.call(h);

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

void main() {
  group('Painel Formatar em diferentes resoluções', () {
    for (final size in const [Size(1366, 768), Size(1920, 1080)]) {
      testWidgets(
        'em ${size.width.toInt()} px: cada fileira de cores fica em uma linha e ações ocupam a largura total',
        (tester) async {
          await _pumpQuillApp(
            tester,
            size: size,
            configure: (h) => h.settings.inspector = true,
          );

          final swatchTopOffsets = {
            for (final element in find.byType(WColorSwatch).evaluate())
              tester.getTopLeft(find.byWidget(element.widget)).dy,
          };
          expect(
            swatchTopOffsets,
            hasLength(2),
            reason: 'a cor da fonte numa linha e o realce em outra',
          );

          final actions = find.byType(PanelAction);
          expect(actions, findsNWidgets(3));

          final actionWidths = {
            for (final element in actions.evaluate())
              tester.getSize(find.byWidget(element.widget)).width,
          };
          expect(
            actionWidths,
            hasLength(1),
            reason: 'todas as ações devem ter a mesma largura',
          );

          final dropdown = find.byType(WDropdown<String>);
          expect(dropdown, findsOneWidget);
          expect(
            tester.getSize(dropdown).width,
            actionWidths.first,
            reason: 'dropdown e ações com a mesma largura',
          );

          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('Largura dos painéis laterais', () {
    testWidgets(
      'Estrutura e Estilos abertos pela barra de status, de quem nunca '
      'arrastou, têm 280 px de largura',
      (tester) async {
        final h = await _pumpQuillApp(tester, size: const Size(1366, 768));

        h.kit
          ..emitState('.uno:StatePageNumber', '1/1')
          ..emitState('.uno:StyleApply', 'Standard');
        await tester.pump();
        await tester.pump();

        final statusPage = find.descendant(
          of: find.byType(StatusBar),
          matching: find.text('Página 1 de 1'),
        );
        await tester.tap(statusPage);
        await tester.pump();

        expect(find.byType(OutlinePanel), findsOneWidget);
        expect(tester.getSize(find.byType(OutlinePanel)).width, 280);

        await tester.tap(find.byTooltip('Fechar a estrutura'));
        await tester.pump();
        expect(find.byType(OutlinePanel), findsNothing);

        final statusStyle = find.descendant(
          of: find.byType(StatusBar),
          matching: find.text('Padrão'),
        );
        await tester.tap(statusStyle);
        await tester.pump();

        expect(find.byType(StylesPanel), findsOneWidget);
        expect(tester.getSize(find.byType(StylesPanel)).width, 280);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
