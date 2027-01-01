// O sinal do acerto ao lado das palavras (D-169).
import 'package:bolso/src/library.dart';
import 'package:bolso/src/pages/sync_mark.dart';
import 'package:bolso/src/sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  const folder = 'Terra.psitobook';
  final mark = find.byType(SyncMark);
  final turning = find.descendant(
    of: mark,
    matching: find.byType(RotationTransition),
  );
  Finder saying(String label) =>
      find.descendant(of: mark, matching: find.byTooltip(label));

  Future<ShownSync> write(WidgetTester tester) async {
    final phone = FakePhone(tempRoot());
    writeSmallBook('${phone.root}/livros/$folder');
    late ShownSync sync;
    await pumpBolso(
      tester,
      phone,
      sync: (Library l) => sync = ShownSync(phone, l, phone.root)
        ..computer = (Computer(
          key: 'k',
          fingerprint: List.filled(32, 1),
          hosts: const [],
          port: 1,
        )..books['l1'] = folder),
    );
    await tapAndRead(tester, find.text('O poço'));
    expect(mark, findsNothing, reason: 'lendo, silêncio');
    await tester.tap(find.text('Parágrafo 1 do poço.', findRichText: true));
    await tester.pumpAndSettle();
    // Ao abrir, o app já pediu uma vez.
    return sync..asked = 0;
  }

  testWidgets('Em dia, um visto; escrevi, espera; o computador atende, gira '
      'até o fim da volta', (tester) async {
    final sync = await write(tester);
    expect(saying('Tudo no computador'), findsOneWidget);

    await penWrite(tester, '${penText(tester)} Mais duas.');
    await tester.pump(const Duration(seconds: 2));
    expect(saying('Guardado no telefone'), findsOneWidget);

    // Procurar o computador sem a pessoa pedir não gira.
    sync.show(SyncStep.connecting);
    await tester.pump();
    expect(turning, findsNothing);

    // Um acerto de um instante ainda dá uma volta inteira.
    sync
      ..show(SyncStep.bringing)
      ..show(SyncStep.idle);
    await tester.pump();
    expect(turning, findsOneWidget);
    expect(saying('Sincronizando…'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    expect(turning, findsOneWidget);
    await tester.pumpAndSettle();
    expect(turning, findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('O toque sincroniza sem fechar o teclado, e diz se o computador '
      'está longe', (tester) async {
    final sync = await write(tester);
    sync.result = SyncError.unreachable;
    await tester.tap(mark);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(sync.asked, 1);
    expect(turning, findsOneWidget, reason: 'a pessoa pediu');
    await tester.pumpAndSettle();
    expect(find.textContaining('Computador fora de alcance'), findsOneWidget);
    expect(find.text('800 palavras'), findsOneWidget, reason: 'ainda escreve');
  });

  testWidgets('Com o computador fora de alcance, as setas riscadas, sem piscar '
      'a cada tentativa; quando ele atende, o visto volta', (tester) async {
    final sync = await write(tester);
    final away = find.byIcon(Icons.sync_disabled);
    sync.show(SyncStep.idle, error: SyncError.unreachable);
    await tester.pumpAndSettle();
    expect(away, findsOneWidget);
    expect(
      find.byTooltip(RegExp('Computador fora de alcance')),
      findsOneWidget,
    );
    sync.show(SyncStep.connecting);
    await tester.pump();
    expect(away, findsOneWidget);
    sync.show(SyncStep.bringing);
    await tester.pump();
    expect(turning, findsOneWidget);
    sync.show(SyncStep.idle);
    await tester.pumpAndSettle();
    expect(saying('Tudo no computador'), findsOneWidget);
  });

  testWidgets('O que não passa sozinho muda o sinal, e o toque abre a tela do '
      'computador', (tester) async {
    final sync = await write(tester);
    sync.show(SyncStep.idle, error: SyncError.refused);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.sync_problem), findsOneWidget);
    await tester.tap(mark);
    await tester.pumpAndSettle();
    expect(find.text('Sincronizar agora'), findsOneWidget);
    expect(sync.asked, 0);
  });

  testWidgets('Com menos movimento, o sinal só muda de cor', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final sync = await write(tester);
    sync.show(SyncStep.bringing);
    await tester.pump();
    expect(turning, findsNothing);
    expect(saying('Sincronizando…'), findsOneWidget);
    sync.show(SyncStep.idle);
    await tester.pumpAndSettle();
  });
}
