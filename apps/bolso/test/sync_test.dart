// O acerto com o computador (D-129), com o serviço de verdade no 127.0.0.1.
import 'dart:io';

import 'package:bolso/src/library.dart';
import 'package:bolso/src/sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill_book/book_io.dart';
import 'package:psito_quill_sync/link.dart';
import 'package:psito_quill_sync/server.dart';

// O desktop não é um pacote do app, e a identidade só existe nele.
// ignore: avoid_relative_lib_imports
import '../../../lib/src/sync/identity.dart';
import 'support.dart';

class Desk implements SyncHost {
  final phones = <List<int>>[];
  final numbers = <String>[];
  bool accept = true;
  @override
  List<SharedBook> sharedBooks = [];
  @override
  String get computerName => 'mesa';
  @override
  bool knows(List<int> d) => phones.any((p) => sameBytes(p, d));
  @override
  Future<bool> confirmPhone(String name, List<int> d) async {
    numbers.add(checkNumber(d));
    if (accept) phones.add(d);
    return accept;
  }

  @override
  void phoneSynced(List<int> d) {}
  @override
  Future<void> settled() async {}
}

void main() {
  final id = Identity.create();
  late Desk desk;
  late SyncServer server;
  late FakePhone phone;
  late Library library;
  late PhoneSync sync;
  late String bookDir;

  Future<SyncServer> serve([int port = 0]) => SyncServer.start(
    host: desk,
    certificate: id.certificate,
    privateKey: id.privateKey,
    address: InternetAddress.loopbackIPv4,
    port: port,
  );

  setUp(() async {
    desk = Desk();
    server = await serve();
    phone = FakePhone(tempRoot());
    library = Library(phone, phone.root)..load();
    sync = PhoneSync(phone, library, phone.root);
    bookDir = '${tempRoot()}/Terra.psitobook';
    writeSmallBook(bookDir);
    desk.sharedBooks = [(id: 'l1', dir: bookDir)];
  });
  tearDown(() => server.close());

  PairingLink link() => PairingLink(
    hosts: const ['127.0.0.1'],
    port: server.port,
    fingerprint: id.fingerprint,
    secret: server.offer(const Duration(minutes: 2)),
  );

  List<String> atRoot() =>
      [for (final d in Directory(phone.root).listSync()) nameOf(d.path)]
        ..sort();

  test('Dado o QR lido, quando a pessoa aceita no computador, então os dois '
      'mostram o mesmo número, e o livro chega', () async {
    expect(await sync.pair(link()), isTrue);
    expect(desk.numbers, [sync.number]);
    expect(sync.computer!.name, 'mesa');
    expect(sync.error, isNull);
    expect(library.books.single.title, 'Terra de Poeira');
    expect(nameOf(library.books.single.dir), 'Terra.psitobook');
    expect(atRoot(), ['computador.json', 'livros']);
  });

  test('Dado que a pessoa recusa, então nada fica guardado', () async {
    desk.accept = false;
    expect(await sync.pair(link()), isFalse);
    expect(sync.error, SyncError.refused);
    expect(sync.computer, isNull);
    expect(File('${phone.root}/computador.json').existsSync(), isFalse);
  });

  test(
    'Dado um capítulo mudado no computador, quando o telefone volta depois '
    'de reiniciar, então ele traz a mudança, e o ponto da leitura fica',
    () async {
      await sync.pair(link());
      final dir = library.books.single.dir;
      library.keepPoint(dir, 'c2', 40, isChapter: true);
      final book = readBook(bookDir)..title = 'Terra, segunda versão';
      writeBook(bookDir, book);
      final again = PhoneSync(phone, library, phone.root);
      await again.sync(asked: false);
      expect(again.error, isNull);
      expect(library.books.single.title, 'Terra, segunda versão');
      expect(library.pointOf(dir, 'c2'), 40);
      expect(library.versions['Terra.psitobook'], 2);
      // Nada novo: a cópia não é trocada.
      await again.sync(asked: false);
      expect(library.versions['Terra.psitobook'], 2);
    },
  );

  test('Dado um computador que mudou de porta, então o anúncio na rede diz '
      'onde ele está', () async {
    await sync.pair(link());
    await server.close();
    server = await serve();
    await sync.sync();
    expect(sync.error, SyncError.unreachable);
    phone.announced = (host: '127.0.0.1', port: server.port);
    await sync.sync();
    expect(sync.error, isNull);
    expect(phone.searched.toSet(), {serviceName(id.fingerprint)});
    expect(sync.computer!.port, server.port);
  });

  test('Dado um livro tirado do telefone, então ele não volta sozinho, só '
      'quando a pessoa pede', () async {
    await sync.pair(link());
    library.remove(library.books.single.dir);
    await sync.sync(asked: false);
    expect(library.books, isEmpty);
    await sync.sync(asked: false);
    expect(library.books, isEmpty);
    await sync.sync();
    expect(library.books, hasLength(1));
  });

  test('Dado outro livro com o mesmo nome no telefone, então ele não é '
      'trocado; dada a cópia à mão do mesmo livro, ela é', () async {
    final other = '${phone.root}/livros/Terra.psitobook';
    writeSmallBook(other, title: 'Outro');
    final json = File('$other/livro.json');
    json.writeAsStringSync(
      json.readAsStringSync().replaceAllMapped(
        RegExp('"id": "'),
        (_) => '"id": "x',
      ),
    );
    library.load();
    await sync.pair(link());
    expect(
      {for (final b in library.books) nameOf(b.dir): b.title},
      {'Terra.psitobook': 'Outro', 'Terra 2.psitobook': 'Terra de Poeira'},
    );

    Directory('${phone.root}/livros').deleteSync(recursive: true);
    writeSmallBook(other, title: 'Cópia velha');
    library.load();
    sync.forget();
    await sync.pair(link());
    expect(library.books.single.title, 'Terra de Poeira');
  });

  test('Dado que o computador esqueceu o telefone, então o acerto diz, e o '
      'livro continua aqui', () async {
    await sync.pair(link());
    desk.phones.clear();
    await sync.sync();
    expect(sync.error, SyncError.refused);
    expect(library.books, hasLength(1));
  });

  test(
    'Dado um livro.json estragado no computador, então a cópia boa fica',
    () async {
      await sync.pair(link());
      File('$bookDir/livro.json').writeAsStringSync('{');
      await sync.sync();
      expect(sync.error, isNotNull);
      expect(library.books.single.title, 'Terra de Poeira');
      expect(atRoot(), ['computador.json', 'livros']);
    },
  );

  test('Dado um livro com problema e outro que sumiu do lugar, então os que '
      'estão bons chegam', () async {
    final bad = '${tempRoot()}/Ruim.psitobook';
    writeSmallBook(bad);
    File('$bad/livro.json').writeAsStringSync('{');
    desk.sharedBooks = [
      (id: 'l0', dir: bad),
      (id: 'l9', dir: '/nao/existe.psitobook'),
      (id: 'l1', dir: bookDir),
    ];
    await sync.pair(link());
    expect(sync.computer, isNotNull);
    expect(sync.error, SyncError.changed);
    expect(library.books.single.title, 'Terra de Poeira');
  });

  group('as telas', () {
    testWidgets('Dado um link que chega, então o app pergunta antes de falar '
        'com alguém; cancelar não faz nada', (tester) async {
      final fake = FakePhone(tempRoot());
      await pumpBolso(tester, fake);
      final l = (await tester.runAsync(() async => link()))!;
      fake.sendLink('$l');
      await tester.pumpAndSettle();
      expect(find.text('Parear com este computador?'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(desk.numbers, isEmpty);
      expect(find.text('Parear com o computador'), findsOneWidget);
    });

    testWidgets('Dado um link que não é nosso, então o app diz', (
      tester,
    ) async {
      final fake = FakePhone(tempRoot());
      await pumpBolso(tester, fake);
      fake.sendLink('psitoquill://parear?v=1&h=8.8.8.8&p=1&d=x&s=y');
      await tester.pumpAndSettle();
      expect(
        find.text('Isso não é um código de parear do Quill.'),
        findsOneWidget,
      );
    });
  });
}
