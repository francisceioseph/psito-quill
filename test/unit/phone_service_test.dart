// O acerto com o telefone, do lado do computador (D-129): desligado por
// padrão, os telefones e os livros guardados, e a pergunta à pessoa.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/sync/avahi.dart';
import 'package:psito_quill/src/sync/phone_service.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/book_io.dart';
import 'package:psito_quill_sync/client.dart';
import 'package:psito_quill_sync/link.dart';

void main() {
  late Directory tmp;
  late PhoneService service;

  PhoneService make() => PhoneService(
    Directory('${tmp.path}/telefone'),
    address: InternetAddress.loopbackIPv4,
    announce: false,
  );

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('telefone-');
    service = make();
  });
  tearDown(() async {
    await service.setEnabled(false);
    service.dispose();
    tmp.deleteSync(recursive: true);
  });

  Future<bool> reachable(int port) async {
    try {
      (await Socket.connect('127.0.0.1', port)).destroy();
      return true;
    } on SocketException {
      return false;
    }
  }

  Future<(SyncClient, PairingLink)> scan(PhoneService s) async {
    final link = (await s.beginPairing())!;
    final c = await SyncClient.connect([
      (host: link.hosts.first, port: link.port),
    ], link.fingerprint);
    addTearDown(c.close);
    return (c, link);
  }

  Future<void> untilAsked(PhoneService s) async {
    while (s.request == null) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  test('Dado o Quill novo, então nada é ligado, criado nem atendido', () async {
    await service.resume();
    expect(service.enabled, isFalse);
    expect(service.state, PhoneServiceState.off);
    expect(tmp.listSync(), isEmpty);
    expect(await service.beginPairing(), isNull);
  });

  test('Dado ligado e desligado, então a porta abre e fecha', () async {
    await service.setEnabled(true);
    expect(service.state, PhoneServiceState.on);
    final port = service.port;
    expect(await reachable(port), isTrue);
    await service.setEnabled(false);
    expect(await reachable(port), isFalse);
  });

  test(
    'Dado um telefone aceito e um livro escolhido, quando o Quill reinicia, '
    'então os dois continuam, e a chave do telefone não está no disco',
    () async {
      final dir = '${tmp.path}/L.psitobook';
      createBookDir(dir);
      writeBook(dir, Book(title: 'L'));
      await service.setEnabled(true);
      service.share(dir, true);
      final (c, link) = await scan(service);
      final key = newSecret();
      final done = c.pair(link.secret, key, 'Pixel');
      await untilAsked(service);
      expect(service.request, (
        name: 'Pixel',
        number: checkNumber(digestOf(key)),
      ));
      service.answerRequest(true);
      await done;
      await c.done();
      expect(service.phones.single.lastSync, isNotNull);
      await service.setEnabled(false);
      await service.setEnabled(true);
      service.dispose();

      service = make();
      await service.resume();
      expect(service.state, PhoneServiceState.on);
      expect(service.phones.single.name, 'Pixel');
      expect(service.isShared(dir), isTrue);
      for (final f in Directory('${tmp.path}/telefone').listSync()) {
        expect((f as File).readAsStringSync(), isNot(contains(key)));
      }
      final again = await SyncClient.connect([
        (host: '127.0.0.1', port: service.port),
      ], link.fingerprint);
      addTearDown(again.close);
      await again.hello(key);
      expect((await again.books()).single.folder, 'L.psitobook');

      service.forget(service.phones.single);
      await expectLater(again.books(), throwsA(isA<SyncException>()));
    },
  );

  test('Dada a janela fechada com um telefone à espera, então ele é recusado, '
      'e o código não vale mais', () async {
    await service.setEnabled(true);
    final (c, link) = await scan(service);
    final refused = expectLater(
      c.pair(link.secret, newSecret(), 'x'),
      throwsA(
        isA<SyncException>().having((e) => e.error, '', SyncError.refused),
      ),
    );
    await untilAsked(service);
    service.cancelPairing();
    await refused;
    expect(service.phones, isEmpty);
    expect(service.request, isNull);
  });

  test(
    'Dada uma gravação em andamento, então a lista do livro espera',
    () async {
      var busy = true;
      final s = PhoneService(
        Directory('${tmp.path}/outro'),
        isBusy: () => busy,
        announce: false,
      );
      addTearDown(s.dispose);
      var ready = false;
      final f = s.settled().then((_) => ready = true);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(ready, isFalse);
      busy = false;
      await f;
    },
  );

  test('Dado um telefone.json estragado, então o Quill abre desligado', () {
    Directory('${tmp.path}/telefone').createSync();
    File('${tmp.path}/telefone/telefone.json').writeAsStringSync('{"liga');
    final s = make();
    addTearDown(s.dispose);
    expect(s.enabled, isFalse);
  });

  test('o anúncio não aceita um nome que não seja o nosso', () async {
    expect(await Announcement.publish("x', 1) --", 1), isNull);
  });
}
