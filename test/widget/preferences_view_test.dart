// As Preferências da Etapa 7 (B3): o tamanho da interface em passos, com o
// valor de agora sempre marcado.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/ui/atoms/w_dropdown.dart';

import '../support/harness.dart';

void main() {
  Harness? current;
  tearDown(() {
    current?.dispose();
    current = null;
  });

  testWidgets('Dado o uiScale 1,1, então as Preferências mostram "110 %" '
      'marcado, e escolher outro passo grava (B3, defeito 2)', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1500, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final h = current = Harness();
    h.settings
      ..inspector = false
      ..uiScale = 1.1;
    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
      ),
    );
    h.doc.open('/livro/cap.odt');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Arquivo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Preferências').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Acessibilidade').last);
    await tester.pumpAndSettle();

    final dropdown = find.byWidgetPredicate((w) => w is WDropdown<double>);
    expect(dropdown, findsOneWidget);
    expect(tester.widget<WDropdown<double>>(dropdown).text, '110 %');
    expect(tester.widget<WDropdown<double>>(dropdown).items.length, 13);

    tester.widget<WDropdown<double>>(dropdown).onSelected!(1.5);
    await tester.pumpAndSettle();
    expect(h.settings.uiScale, 1.5);
  });
}
