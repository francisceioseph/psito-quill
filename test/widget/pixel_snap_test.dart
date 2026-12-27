// A letra do motor cai em pixels inteiros da tela (D-148): cada ladrilho tem
// 256 pixels de lado e começa num pixel, em qualquer rolagem, zoom, escala
// da tela e tamanho da interface.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/commands/command_registry.dart';
import 'package:psito_quill/src/ui/atoms/pixel_snap.dart';
import 'package:psito_quill/src/ui/organisms/document_view.dart';
import 'package:psito_quill/src/ui/templates/ui_zoom.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import '../support/harness.dart';
import 'helpers.dart';

void main() {
  for (final (ratio, ui) in [(1.0, 1.0), (1.25, 1.0), (1.0, 1.15)]) {
    testWidgets('tela $ratio, interface $ui', (tester) async {
      tester.view
        ..devicePixelRatio = ratio
        ..physicalSize = const Size(1501, 903);
      addTearDown(tester.view.reset);
      final h = Harness();
      addTearDown(h.dispose);
      h.doc.open('/livro/cap.docx');
      await tester.pumpWidget(
        themed(
          SizedBox.expand(
            child: UiZoom(
              zoom: ui,
              child: Padding(
                padding: const EdgeInsets.only(left: 10.3, top: 7.4),
                child: DocumentView(
                  doc: h.doc,
                  commands: CommandRegistry(),
                  semanticLabel: 'Documento',
                ),
              ),
            ),
          ),
          claro,
        ),
      );
      await tester.pump();

      final scroll = tester
          .state<ScrollableState>(
            find
                .byWidgetPredicate(
                  (w) =>
                      w is Scrollable && w.axisDirection == AxisDirection.down,
                )
                .first,
          )
          .position;

      for (final zoom in [1.0, 1.05, 1.35]) {
        h.doc.setZoom(zoom);
        await tester.pump();
        await tester.pump();
        for (final to in [0.0, 100.5, 333.27, scroll.maxScrollExtent - 0.4]) {
          scroll.jumpTo(to);
          await tester.pump();
          await tester.pump();
          final tiles = find.descendant(
            of: find.byType(PixelSnap),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is Texture ||
                  (w is ColoredBox && w.color == claro.colors.paper),
            ),
          );
          expect(h.doc.tiles, isNotEmpty);
          expect(tiles, findsAtLeastNWidgets(h.doc.tiles.length));
          var whole = 0;
          for (final e in tiles.evaluate()) {
            final box = e.renderObject! as RenderBox;
            final a = box.localToGlobal(Offset.zero) * ratio;
            final b =
                box.localToGlobal(box.size.bottomRight(Offset.zero)) * ratio;
            // Os da escala anterior ficam por baixo, esticados.
            if (((b - a).dx - 256).abs() > 1e-6) continue;
            whole++;
            for (final v in [a.dx, a.dy, b.dx, b.dy]) {
              expect(v, closeTo(v.roundToDouble(), 1e-6), reason: '$zoom $to');
            }
          }
          expect(whole, greaterThanOrEqualTo(h.doc.tiles.length));
        }
      }
    });
  }
}
