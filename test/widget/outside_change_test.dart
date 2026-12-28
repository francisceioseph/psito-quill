// A pergunta do arquivo mudado por fora (D-152): os três botões, o texto de
// cada caso, o Esc, e a volta do foco, no moderno e no Clássico.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/commands/command_registry.dart';

import '../support/harness.dart';

void main() {
  late Harness h;
  setUp(() => h = Harness());
  tearDown(() => h.dispose());

  for (final theme in ['claro', 'classico97']) {
    testWidgets('$theme: a volta do foco pergunta; Esc deixa para depois, e '
        'Ctrl+S pergunta de novo', (tester) async {
      tester.view
        ..physicalSize = const Size(1366, 768)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      h.workspace.outside.settle = Duration.zero;
      h.settings
        ..useTheme(theme)
        ..shortcuts = ShortcutScheme.wordEn;
      final path = h.file('conto.odt');
      await tester.pumpWidget(
        QuillApp(
          workspace: h.workspace,
          settings: h.settings,
          window: h.window,
        ),
      );
      await h.workspace.openPath(path);
      await tester.pumpAndSettle();
      h.doc.insertText('x');
      await tester.pumpAndSettle();
      File('test/fixtures/capitulo-curto.odt').copySync(path);

      for (final s in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pumpAndSettle();
      expect(find.textContaining('mudou fora do Quill'), findsOneWidget);
      expect(find.textContaining('num arquivo ao lado'), findsOneWidget);
      expect(find.text('Usar o do arquivo'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.textContaining('mudou fora do Quill'), findsNothing);
      expect(h.kit.saved, isEmpty);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ficar com o meu'));
      await tester.pumpAndSettle();
      expect(h.kit.saved.single.$1, path);
      expect(
        File('${h.dir.path}/conto (Mudado por fora).odt').existsSync(),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
