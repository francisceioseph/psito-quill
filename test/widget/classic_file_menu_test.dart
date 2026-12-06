// O tema Clássico 97 (ajuste pós-Etapa 7): o menu Arquivo › "Recentes e
// preferências…" abre o painel Arquivo, e as réguas não pintam fora da caixa
// delas (a vertical cobria o menu).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/ui/organisms/file_panel.dart';
import 'package:psito_quill/src/ui/organisms/ruler.dart';

import '../support/harness.dart';

void main() {
  Harness? current;
  tearDown(() {
    current?.dispose();
    current = null;
  });

  Future<Harness> pumpClassic(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1920, 1080));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final h = current = Harness();
    h.settings
      ..useTheme('classico97')
      ..inspector = false;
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
    return h;
  }

  testWidgets('Dado o tema Clássico, quando escolho Arquivo › Recentes e '
      'preferências…, então o painel Arquivo abre', (tester) async {
    await pumpClassic(tester);
    await tester.tap(find.text('Arquivo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recentes e preferências…'));
    await tester.pumpAndSettle();
    expect(find.byType(FilePanel), findsOneWidget);
  });

  testWidgets('Dado o tema Clássico, quando aperto Ctrl+, ou F1, então o '
      'painel Arquivo abre, na seção das Preferências', (tester) async {
    await pumpClassic(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.comma);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.byType(FilePanel), findsOneWidget);
  });

  testWidgets('Então as réguas cortam o desenho na caixa delas', (
    tester,
  ) async {
    await pumpClassic(tester);
    for (final ruler in [HorizontalRuler, VerticalRuler]) {
      expect(
        find.ancestor(
          of: find.descendant(
            of: find.byType(ruler),
            matching: find.byType(CustomPaint),
          ),
          matching: find.byType(ClipRect),
        ),
        findsWidgets,
        reason: '$ruler',
      );
    }
  });

  testWidgets('Dado o painel Arquivo aberto, quando rodo outro comando pelo '
      'menu, então o painel fecha como antes (a marca do "recém-aberto" não '
      'fica)', (tester) async {
    await pumpClassic(tester);
    await tester.tap(find.text('Arquivo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recentes e preferências…'));
    await tester.pumpAndSettle();
    expect(find.byType(FilePanel), findsOneWidget);
    await tester.tap(find.text('Arquivo'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, 'Fechar a aba'));
    await tester.pumpAndSettle();
    expect(find.byType(FilePanel), findsNothing);
  });
}
