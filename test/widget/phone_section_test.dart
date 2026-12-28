// As Preferências do telefone e a janela de parear (D-129).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/sync/phone_service.dart';
import 'package:psito_quill/src/ui/organisms/phone_pairing_dialog.dart';
import 'package:psito_quill/src/ui/organisms/preferences_view.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';
import 'package:psito_quill_sync/client.dart';
import 'package:psito_quill_sync/link.dart';

import '../support/harness.dart';
import 'helpers.dart';

void main() {
  late Directory tmp;
  late PhoneService service;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('telefone-');
    service = PhoneService(
      Directory('${tmp.path}/telefone'),
      address: InternetAddress.loopbackIPv4,
      announce: false,
    );
  });

  /// O que fala com a rede e com o disco precisa do tempo de verdade.
  Future<void> real(WidgetTester tester, [int ms = 150]) async {
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: ms)),
    );
    await tester.pumpAndSettle();
  }

  /// [tap]: liga pelo interruptor. Sem ele, o serviço liga fora do relógio
  /// falso do teste, que não deixaria a conversa com o telefone andar.
  Future<void> open(WidgetTester tester, {bool tap = false}) async {
    if (!tap) await tester.runAsync(() => service.setEnabled(true));
    tester.view
      ..physicalSize = const Size(1366, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      themed(
        SingleChildScrollView(
          child: PreferencesView(
            settings: Harness().settings,
            phone: service,
            openBookDir: '/livros/Dustland.psitobook',
            initial: PreferencesSection.phone,
          ),
        ),
        claro,
      ),
    );
    if (!tap) return;
    await tester.tap(find.bySemanticsLabel('Levar os livros ao telefone'));
    await real(tester, 400);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.runAsync(() => service.setEnabled(false));
    await tester.pumpWidget(const SizedBox());
    service.dispose();
    tmp.deleteSync(recursive: true);
  }

  testWidgets('Dado o interruptor desligado, quando o ligo, então aparecem os '
      'telefones e o livro aberto, que ainda não vai', (tester) async {
    await open(tester, tap: true);
    expect(service.state, PhoneServiceState.on);
    expect(find.text('Nenhum telefone pareado.'), findsOneWidget);
    expect(service.sharedBooks, isEmpty);
    await tester.tap(find.bySemanticsLabel('Dustland'));
    await tester.pumpAndSettle();
    expect(service.isShared('/livros/Dustland.psitobook'), isTrue);
    await close(tester);
  });

  testWidgets('Dado um telefone que leu o QR, então a janela mostra o nome e o '
      'número; aceito, ele entra na lista, e dá para esquecê-lo', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Parear um telefone…'));
    await real(tester);
    expect(
      find.bySemanticsLabel('Código QR para parear o telefone'),
      findsOneWidget,
    );

    final key = newSecret();
    late SyncClient c;
    await tester.runAsync(() async {
      final link = (await service.beginPairing())!;
      c = await SyncClient.connect([
        (host: '127.0.0.1', port: link.port),
      ], link.fingerprint);
      c.pair(link.secret, key, 'Pixel 8').ignore();
    });
    await real(tester);
    expect(find.text('Pixel 8 quer parear'), findsOneWidget);
    expect(find.text(checkNumber(digestOf(key))), findsOneWidget);
    await tester.tap(find.text('É o mesmo número'));
    await real(tester);
    expect(find.text('Pixel 8 está pareado'), findsOneWidget);
    await tester.tap(find.text('Fechar'));
    await tester.pumpAndSettle();
    expect(find.text('Pixel 8'), findsOneWidget);

    await tester.tap(find.text('Esquecer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Esquecer').last);
    await tester.pumpAndSettle();
    expect(service.phones, isEmpty);
    c.close();
    await close(tester);
  });

  testWidgets('Dado que recuso o telefone, então a janela oferece outro '
      'código', (tester) async {
    await open(tester);
    await tester.tap(find.text('Parear um telefone…'));
    await real(tester);
    service.confirmPhone('Estranho', digestOf('x')).ignore();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recusar'));
    await tester.pumpAndSettle();
    expect(find.text('O código venceu.'), findsOneWidget);
    await tester.tap(find.text('Gerar outro código'));
    await real(tester);
    expect(
      find.bySemanticsLabel('Código QR para parear o telefone'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    await close(tester);
  });

  group('"Levar para o telefone…" (D-130)', () {
    const book = '/livros/Dustland.psitobook';
    Finder qr() => find.bySemanticsLabel('Código QR para parear o telefone');

    Future<void> take(WidgetTester tester) async {
      await tester.pumpWidget(
        themed(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showTakeToPhone(context, service, book),
              child: const Text('levar'),
            ),
          ),
          claro,
        ),
      );
      await tester.tap(find.text('levar'));
      // Ligar são várias idas ao disco e à rede, cada uma numa volta.
      for (var i = 0; i < 5; i++) {
        await real(tester);
      }
    }

    testWidgets('Dado o serviço desligado, quando o abro, então ele liga, '
        'escolhe o livro e mostra o QR; cancelado, tudo volta', (tester) async {
      await take(tester);
      expect(find.text('Levar Dustland para o telefone'), findsOneWidget);
      expect(find.textContaining('Para desligar'), findsOneWidget);
      expect(qr(), findsOneWidget);
      expect(service.isShared(book), isTrue);
      await tester.tap(find.text('Cancelar'));
      await real(tester);
      expect(service.isShared(book), isFalse);
      expect(service.enabled, isFalse);
      expect(service.state, PhoneServiceState.off);
      await close(tester);
    });

    testWidgets('Dado o serviço já ligado com outro livro, quando cancelo, '
        'então ele continua ligado, e só este livro sai', (tester) async {
      await tester.runAsync(() => service.setEnabled(true));
      service.share('/livros/Outro.psitobook', true);
      await take(tester);
      await tester.tap(find.text('Cancelar'));
      await real(tester);
      expect(service.state, PhoneServiceState.on);
      expect(service.isShared(book), isFalse);
      expect(service.isShared('/livros/Outro.psitobook'), isTrue);
      await close(tester);
    });

    testWidgets('Dado um telefone aceito, então a janela diz quando o livro '
        'chega; da próxima vez, diz para onde ele vai', (tester) async {
      await tester.runAsync(() => service.setEnabled(true));
      await take(tester);
      final digest = digestOf('x');
      service.confirmPhone('Pixel 8', digest).ignore();
      await tester.pumpAndSettle();
      await tester.tap(find.text('É o mesmo número'));
      await tester.pumpAndSettle();
      expect(find.text('Dustland está a caminho…'), findsOneWidget);
      service.phoneSynced(digest);
      await tester.pumpAndSettle();
      expect(find.textContaining('Dustland já está no telefone'), findsOne);
      await tester.tap(find.text('Fechar'));
      await real(tester);
      expect(service.isShared(book), isTrue);

      await take(tester);
      expect(find.textContaining('Dustland vai para Pixel 8'), findsOneWidget);
      expect(qr(), findsNothing);
      await tester.tap(find.text('Parear outro telefone'));
      await real(tester);
      expect(qr(), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await real(tester);
      expect(service.isShared(book), isTrue);
      expect(service.state, PhoneServiceState.on);
      await close(tester);
    });
  });
}
