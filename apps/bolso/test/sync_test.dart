// O acerto com o computador (D-129), com o serviço de verdade no 127.0.0.1.
import 'dart:io';

import 'package:bolso/l10n/gen/app_localizations_pt.dart';
import 'package:bolso/src/library.dart';
import 'package:bolso/src/pages/computer_page.dart';
import 'package:bolso/src/phone.dart';
import 'package:bolso/src/sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:psito_quill_book/book_io.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/proposals.dart';
import 'package:psito_quill_sync/fonts.dart';
import 'package:psito_quill_sync/link.dart';
import 'package:psito_quill_sync/packet.dart';
import 'package:psito_quill_sync/server.dart';

// O desktop não é um pacote do app, e a identidade só existe nele.
// ignore: avoid_relative_lib_imports
import '../../../lib/src/sync/identity.dart';
import 'support.dart';

class Desk with SyncHost {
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

  /// O que chegou, e quem junta (null na resposta: agora não dá).
  final packets = <ChangePacket>[];
  Future<PacketAnswer?> Function(ChangePacket) join = (_) async => const [];
  final _answers = <String, PacketAnswer>{};
  @override
  Future<PacketAnswer?> applyChanges(
    SharedBook book,
    List<int> d,
    ChangePacket packet,
  ) async {
    packets.add(packet);
    final known = _answers[packet.id];
    if (known != null) return known;
    final a = await join(packet);
    if (a != null) _answers[packet.id] = a;
    return a;
  }

  List<BookFont> fonts = [];
  final fontFiles = <String, File>{};
  @override
  Future<List<BookFont>> fontsOf(SharedBook book) async => fonts;
  @override
  File? fontFile(String hash) => fontFiles[hash];

  /// As propostas da IA, e o que se faz de cada resposta (null: ocupado).
  List<Proposal> proposals = [];
  final decided = <(String, bool)>[];
  ProposalAnswer? Function(String id) decide = (_) =>
      (outcome: ProposalOutcome.done, title: '');
  @override
  Future<List<Proposal>> proposalsOf(SharedBook book) async => proposals;
  @override
  Future<ProposalAnswer?> decideProposal(
    SharedBook book,
    String id, {
    required bool accept,
  }) async {
    decided.add((id, accept));
    final a = decide(id);
    if (a?.outcome == ProposalOutcome.done) {
      proposals = [
        for (final p in proposals)
          if (p.id != id) p,
      ];
    }
    return a;
  }

  @override
  void phoneSynced(List<int> d) {}
  @override
  Future<void> settled() async {}
}

/// Um acerto sem rede: o que ele deu já está dito.
class ScriptedSync extends PhoneSync {
  ScriptedSync(super.phone, super.library, super.root);
  final asked = <bool>[];
  void Function()? onPair;

  void say(void Function() change) {
    change();
    notifyListeners();
  }

  void pairNow({DateTime? last}) => computer = Computer(
    key: 'k',
    fingerprint: List.filled(32, 1),
    hosts: const ['127.0.0.1'],
    port: 1,
    name: 'mesa',
  )..lastSync = last;

  @override
  Future<bool> pair(PairingLink link) async {
    pairNow(last: DateTime.now());
    onPair?.call();
    notifyListeners();
    return true;
  }

  @override
  Future<void> sync({bool asked = true}) async => this.asked.add(asked);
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
      expect(again.arrived, ['Terra, segunda versão']);
      // Nada novo: a cópia não é trocada.
      await again.sync(asked: false);
      expect(again.arrived, isEmpty);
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
    expect(sync.hasRemoved, isFalse);
    library.remove(library.books.single.dir);
    expect(sync.hasRemoved, isTrue);
    await sync.sync(asked: false);
    expect(library.books, isEmpty);
    await sync.sync(asked: false);
    expect(library.books, isEmpty);
    expect(sync.hasRemoved, isTrue);
    await sync.sync();
    expect(library.books, hasLength(1));
    expect(sync.hasRemoved, isFalse);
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

  group('as propostas da IA (D-166)', () {
    const folder = 'Terra.psitobook';
    setUp(() async {
      desk.proposals = [
        for (final id in ['p2', 'p1'])
          Proposal(
            id: id,
            kind: BeatsProposal.name,
            program: 'claude-ai',
            at: DateTime(2026, 12, 31),
            why: 'x',
            body: const BeatsProposal('c1', ['A volta']),
          ),
      ];
      await sync.pair(link());
    });
    List<String> here(Library l) => [
      for (final p in l.proposals.of(folder)) p.id,
    ];

    test('Quando a pessoa responde, então a resposta vai no próximo acerto, e '
        'a proposta sai da lista', () async {
      expect(here(library), ['p2', 'p1']);
      library.proposals
        ..answer(folder, 'p1', true)
        ..answer(folder, 'p2', false)
        // Voltou atrás antes de ir.
        ..answer(folder, 'p2', null);
      expect(sync.hasUnsent, isTrue);
      // O app fechou no meio: a resposta não se perde.
      final again = Library(phone, phone.root)..load();
      expect(again.proposals.answersOf(folder), {'p1': true});
      await sync.sync();
      expect(sync.error, isNull);
      expect(desk.decided, [('p1', true)]);
      expect(here(library), ['p2']);
      expect(sync.hasUnsent, isFalse);
    });

    test('Dado o livro fechado ou o Quill ocupado, então a resposta espera; '
        'dado que não valeu, a proposta volta a perguntar', () async {
      final box = library.proposals..answer(folder, 'p1', true);
      desk.decide = (_) => (outcome: ProposalOutcome.closed, title: '');
      await sync.sync();
      expect(box.answerOf(folder, 'p1'), isTrue);
      expect(box.saidOf(folder, 'p1')?.outcome, ProposalOutcome.closed);
      desk.decide = (_) => null;
      await sync.sync();
      expect((sync.error, box.answerOf(folder, 'p1')), (null, true));
      desk.decide = (_) => (outcome: ProposalOutcome.tracked, title: 'O poço');
      await sync.sync();
      expect(box.answerOf(folder, 'p1'), isNull);
      expect(box.saidOf(folder, 'p1')?.title, 'O poço');
      expect(here(library), ['p2', 'p1']);
      expect(sync.hasUnsent, isFalse);
    });

    test('Dado texto do telefone que o computador não juntou, então as '
        'respostas esperam por ele', () async {
      final book = readBook(library.dirOf(folder)!);
      final was = NodePlan.of(book.find('c1')!.$1);
      library.pending.putPlan(
        folder,
        'c1',
        was,
        NodePlan(synopsis: 'Nova', status: was.status, beats: was.beats),
      );
      desk.join = (_) async => null;
      library.proposals
        ..answer(folder, 'p1', true)
        ..answer(folder, 'p2', false);
      await sync.sync();
      expect(sync.error, SyncError.busy);
      expect(desk.decided, isEmpty);
      desk.join = (_) async => const [];
      await sync.sync();
      expect(desk.decided, [('p1', true), ('p2', false)]);
      expect(desk.packets, isNotEmpty);
    });

    test('Dado um computador de antes, então a lista fica vazia, e tirar o '
        'livro leva as propostas', () async {
      expect(File('${phone.root}/propostas/$folder.json').existsSync(), isTrue);
      library.remove(library.dirOf(folder)!);
      expect(
        File('${phone.root}/propostas/$folder.json').existsSync(),
        isFalse,
      );
      await server.close();
      server = await SyncServer.start(
        host: desk,
        certificate: id.certificate,
        privateKey: id.privateKey,
        address: InternetAddress.loopbackIPv4,
        can: [
          for (final a in abilities)
            if (a != 'propostas') a,
        ],
      );
      phone.announced = (host: '127.0.0.1', port: server.port);
      await sync.sync();
      expect(sync.error, isNull);
      expect(here(library), isEmpty);
    });
  });

  test('Dado o último acerto, então o texto diz a hora, e o dia se não foi '
      'hoje', () async {
    await initializeDateFormatting('pt');
    final l10n = AppLocalizationsPt();
    final now = DateTime(2026, 12, 26, 11);
    String at(DateTime? d) => lastSyncText(l10n, d, now: now);
    expect(at(null), 'Ainda não sincronizou');
    expect(at(DateTime(2026, 12, 26, 10, 52)), 'Atualizado às 10:52');
    expect(
      at(DateTime(2026, 12, 25, 10, 52)),
      'Atualizado em 25 de dez., às 10:52',
    );
  });

  group('as telas', () {
    late FakePhone fake;
    late ScriptedSync scripted;

    /// O app pareado, com um livro (ou sem).
    Future<void> openPaired(WidgetTester tester, {bool book = true}) async {
      fake = FakePhone(tempRoot());
      if (book) writeSmallBook('${fake.root}/livros/Terra.psitobook');
      await pumpBolso(
        tester,
        fake,
        sync: (l) =>
            scripted = ScriptedSync(fake, l, fake.root)
              ..pairNow(last: DateTime.now()),
      );
      scripted.asked.clear();
    }

    testWidgets('Dado o QR aceito, então o app volta aos livros e diz qual '
        'chegou; sem livro escolhido, fica e diz o que falta', (tester) async {
      final fake = FakePhone(tempRoot());
      late ScriptedSync s;
      await pumpBolso(
        tester,
        fake,
        sync: (l) => s = ScriptedSync(fake, l, fake.root),
      );
      final l = (await tester.runAsync(() async => link()))!;
      s.onPair = () => s.nothingShared = true;
      fake.sendLink('$l');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Parear'));
      await tester.pumpAndSettle();
      expect(find.text('Pareado com mesa'), findsOneWidget);
      expect(find.textContaining('Nenhum livro foi escolhido'), findsOneWidget);

      s.onPair = () => s
        ..nothingShared = false
        ..arrived = ['Dustland'];
      fake.sendLink('$l');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Parear'));
      await tester.pumpAndSettle();
      expect(find.text('Dustland chegou ao telefone'), findsOneWidget);
      expect(find.text('Seus livros'), findsOneWidget);
    });

    testWidgets('Dado o telefone pareado, então os livros só falam da '
        'sincronização se algo pede a pessoa; puxar a lista sincroniza', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openPaired(tester);
      await toShelf(tester);
      expect(find.textContaining('Atualizado às'), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await tester.fling(
        find.text('Terra de Poeira'),
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle();
      expect(scripted.asked, [false]);
      // Quem pediu ouve no que deu.
      expect(find.textContaining('Atualizado às'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      scripted.say(() => scripted.step = SyncStep.bringing);
      await tester.pump();
      expect(find.text('Sincronizando…'), findsNothing);
      scripted.say(
        () => scripted
          ..step = SyncStep.idle
          ..error = SyncError.unreachable,
      );
      await tester.pump();
      expect(find.textContaining('Atualizado às'), findsNothing);
      scripted.say(() => scripted.error = SyncError.refused);
      await tester.pump();
      await tester.tap(find.textContaining('não aceitou este telefone'));
      await tester.pumpAndSettle();
      expect(find.text('Pareado com mesa'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('Dado o telefone pareado sem livros, então a tela diz como '
        'mandar um, e não pede para parear de novo', (tester) async {
      await openPaired(tester, book: false);
      expect(find.textContaining('Levar para o telefone'), findsOneWidget);
      expect(find.text('Parear com o computador'), findsNothing);
      await tester.tap(find.byTooltip('Mais opções'));
      await tester.pumpAndSettle();
      expect(find.text('Abrir uma pasta do telefone'), findsOneWidget);
    });

    testWidgets('Dado um livro tirado, então a tela do computador o traz de '
        'volta a pedido', (tester) async {
      await openPaired(tester);
      await toShelf(tester);
      scripted.computer!.books['l1'] = null;
      await tester.tap(find.byTooltip('Computador'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trazer de volta os livros tirados'));
      expect(scripted.asked, [true]);
    });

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

    testWidgets('Dado o código lido dentro do app, então pareia sem perguntar '
        'de novo; para trocar de computador, pergunta', (tester) async {
      final fake = FakePhone(tempRoot());
      late ScriptedSync s;
      await pumpBolso(
        tester,
        fake,
        sync: (l) => s = ScriptedSync(fake, l, fake.root),
      );
      final l = (await tester.runAsync(() async => link()))!;
      fake.onScan = () async => '$l';
      s.onPair = () => s.nothingShared = true;
      await tester.tap(find.byTooltip('Computador'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ler o código QR'));
      await tester.pumpAndSettle();
      expect(find.text('Parear com este computador?'), findsNothing);
      expect(find.text('Pareado com mesa'), findsOneWidget);
      await tester.tap(find.text('Parear outro computador'));
      await tester.pumpAndSettle();
      expect(find.textContaining('deixa de se acertar'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
    });

    testWidgets('Dada a câmera negada, então o app diz os outros caminhos; '
        'desistir da leitura não diz nada', (tester) async {
      final fake = FakePhone(tempRoot());
      await pumpBolso(tester, fake);
      Navigator.of(tester.element(find.byType(Scaffold).first)).push(
        computerRoute(PhoneSync(fake, Library(fake, fake.root), fake.root)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ler o código QR'));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      fake.onScan = () async => throw const NoCameraException(denied: true);
      await tester.tap(find.text('Ler o código QR'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Sem acesso à câmera'), findsOneWidget);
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
