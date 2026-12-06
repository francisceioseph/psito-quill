// A sonda do tema do sistema (Etapa 9 dos ajustes, Fase 1, C9.5). Ela só LÊ:
// imprime o brilho que o Flutter dá e cada mudança por 60 s. Quem troca o
// tema do sistema é a pessoa. Fica fora do ./test.sh:
//   flutter test --run-skipped -d linux integration_test/system_theme_probe_test.dart
@Tags(['sonda'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Sonda: o brilho do sistema e as mudanças ao vivo', (
    tester,
  ) async {
    const seconds = 60;
    final left = ValueNotifier(seconds);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ValueListenableBuilder(
              valueListenable: left,
              builder: (context, s, _) => Text(
                'Troque o tema do sistema (claro/escuro): $s s\n'
                'Brilho agora: '
                '${View.of(context).platformDispatcher.platformBrightness.name}',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );

    final dispatcher = tester.binding.platformDispatcher;
    void say(String what) {
      // ignore: avoid_print
      print('SONDA|${DateTime.now().toIso8601String()}|$what');
    }

    say('inicial: ${dispatcher.platformBrightness.name}');
    final before = dispatcher.onPlatformBrightnessChanged;
    dispatcher.onPlatformBrightnessChanged = () {
      before?.call();
      say('mudou: ${dispatcher.platformBrightness.name}');
    };
    addTearDown(() => dispatcher.onPlatformBrightnessChanged = before);

    while (left.value > 0) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 1)),
      );
      left.value--;
      await tester.pump();
    }
    say('final: ${dispatcher.platformBrightness.name}');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
