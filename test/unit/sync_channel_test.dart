// O canal com o telefone (D-129), com o TLS de verdade no 127.0.0.1: quem é
// recusado, e o livro que chega por diferença.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/sync/identity.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/book_io.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_book/proposals.dart';
import 'package:psito_quill_sync/client.dart';
import 'package:psito_quill_sync/fonts.dart';
import 'package:psito_quill_sync/link.dart';
import 'package:psito_quill_sync/manifest.dart';
import 'package:psito_quill_sync/packet.dart';
import 'package:psito_quill_sync/server.dart';

class FakeHost with SyncHost {
  final phones = <List<int>>[];
  final asked = <String>[];
  bool accept = true;
  int syncs = 0;
  @override
  List<SharedBook> sharedBooks = [];
  @override
  String get computerName => 'mesa';
  @override
  bool knows(List<int> d) => phones.any((p) => sameBytes(p, d));
  @override
  Future<bool> confirmPhone(String name, List<int> d) async {
    asked.add(name);
    if (accept) phones.add(d);
    return accept;
  }

  /// O que chegou, e o que se responde.
  final packets = <ChangePacket>[];
  PacketAnswer? answer = const [];
  @override
  Future<PacketAnswer?> applyChanges(
    SharedBook book,
    List<int> d,
    ChangePacket packet,
  ) async {
    packets.add(packet);
    return answer;
  }

  @override
  Future<List<BookFont>> fontsOf(SharedBook book) async => fonts;
  @override
  File? fontFile(String hash) => fontFiles[hash];
  List<BookFont> fonts = [];
  final fontFiles = <String, File>{};

  DayWords? day;
  @override
  Future<DayWords?> dayOf(SharedBook book) async => day;

  final versions = <String, File>{};
  final restored = <String>[];
  @override
  List<DocVersion> versionsOf(SharedBook book, String doc) => [
    for (final v in versions.keys)
      (file: v, at: DateTime(2026, 12, 20), name: 'Antes', words: 3),
  ];
  @override
  File? versionFile(SharedBook book, String doc, String file) => versions[file];
  @override
  Future<bool> restoreVersion(SharedBook book, String doc, String file) async {
    restored.add('$doc/$file');
    return accept;
  }

  List<Proposal> proposals = [];
  final decided = <(String, bool)>[];
  ProposalAnswer? outcome = (outcome: ProposalOutcome.done, title: '');
  @override
  Future<List<Proposal>> proposalsOf(SharedBook book) async => proposals;
  @override
  Future<ProposalAnswer?> decideProposal(
    SharedBook book,
    String id, {
    required bool accept,
  }) async {
    decided.add((id, accept));
    return outcome;
  }

  @override
  String stateMark = '';

  @override
  void phoneSynced(List<int> d) => syncs++;
  @override
  Future<void> settled() async {}
}

void main() {
  final me = Identity.create(), other = Identity.create();
  final lo = InternetAddress.loopbackIPv4;
  late FakeHost host;
  late SyncServer server;
  late Directory tmp;

  Future<SyncServer> serve(Identity id, {List<int>? chain}) => SyncServer.start(
    host: host,
    certificate: chain ?? id.certificate,
    privateKey: id.privateKey,
    address: lo,
    firstTimeout: const Duration(milliseconds: 400),
  );

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('canal-');
    host = FakeHost();
    server = await serve(me);
  });
  tearDown(() async {
    await server.close();
    tmp.deleteSync(recursive: true);
  });

  Future<SyncClient> dial({SyncServer? to, Identity? expect}) async {
    final c = await SyncClient.connect([
      (host: '127.0.0.1', port: (to ?? server).port),
    ], (expect ?? me).fingerprint);
    addTearDown(c.close);
    return c;
  }

  Matcher fails(SyncError e) =>
      throwsA(isA<SyncException>().having((x) => x.error, 'erro', e));

  Future<String> paired() async {
    final key = newSecret();
    final c = await dial();
    await c.pair(server.offer(const Duration(minutes: 2)), key, 'Pixel');
    c.close();
    return key;
  }

  group('as propostas da IA (D-166)', () {
    Proposal beats(String id, {String? beat}) => Proposal(
      id: id,
      kind: BeatsProposal.name,
      program: 'claude-ai',
      at: DateTime(2026, 12, 31),
      why: 'Falta a volta.',
      body: BeatsProposal('c1', [beat ?? 'Ana volta']),
    );

    test('Dado um livro escolhido, então elas vêm inteiras, e a resposta volta '
        'com o que o computador fez', () async {
      host
        ..sharedBooks = [(id: 'l1', dir: tmp.path)]
        ..proposals = [beats('p1')];
      final c = await dial();
      await c.hello(await paired());
      expect(c.can('propostas'), isTrue);
      final p = (await c.proposals('l1')).single;
      expect((p.id, p.why, p.program), ('p1', 'Falta a volta.', 'claude-ai'));
      expect((p.body! as BeatsProposal).beats, ['Ana volta']);

      host.outcome = (outcome: ProposalOutcome.tracked, title: 'A poeira');
      final a = await c.decide('l1', 'p1', accept: true);
      expect((a.outcome, a.title), (ProposalOutcome.tracked, 'A poeira'));
      host.outcome = null;
      await expectLater(
        c.decide('l1', 'p1', accept: false),
        fails(SyncError.busy),
      );
      expect(host.decided, [('p1', true), ('p1', false)]);
    });

    test('Dado um livro que não foi escolhido, então nada sai e nada se '
        'decide', () async {
      host.proposals = [beats('p1')];
      final key = await paired();
      final c = await dial();
      await c.hello(key);
      await expectLater(c.proposals('l1'), fails(SyncError.changed));
      await expectLater(
        c.decide('l1', 'p1', accept: true),
        fails(SyncError.changed),
      );
      // Um id torto corta a conversa.
      host.sharedBooks = [(id: 'l1', dir: tmp.path)];
      await expectLater(
        c.decide('l1', '../p1', accept: true),
        fails(SyncError.broken),
      );
      expect(host.decided, isEmpty);
    });

    test(
      'Dado mais do que cabe numa resposta, então vêm as primeiras',
      () async {
        host
          ..sharedBooks = [(id: 'l1', dir: tmp.path)]
          ..proposals = [
            for (var i = 0; i < 5; i++) beats('p$i', beat: 'x' * (1 << 20)),
          ];
        final c = await dial();
        await c.hello(await paired());
        expect([for (final p in await c.proposals('l1')) p.id], ['p0', 'p1']);
      },
    );

    test(
      'Dado um telefone à espera, quando chega uma proposta ou o livro abre, '
      'então ele sabe',
      () async {
        createBookDir(tmp.path);
        writeBook(tmp.path, Book(title: 'L', nodes: []));
        host.sharedBooks = [(id: 'l1', dir: tmp.path)];
        final c = await dial();
        await c.hello(await paired());
        final was = await c.waitChange('');
        final next = c.waitChange(was);
        await Future<void>.delayed(const Duration(milliseconds: 200));
        File('${tmp.path}/$proposalsFileName').writeAsStringSync('{}');
        final then = await next.timeout(const Duration(seconds: 5));
        expect(then, isNot(was));
        final open = c.waitChange(then);
        await Future<void>.delayed(const Duration(milliseconds: 200));
        host.stateMark = '-aberto';
        server.nudge();
        expect(await open.timeout(const Duration(seconds: 5)), '$then-aberto');
      },
    );
  });

  group('o pareamento', () {
    test('Dado o QR na tela, quando o telefone manda o segredo e a pessoa '
        'aceita, então ele entra, e volta só com a chave', () async {
      final key = await paired();
      expect(host.asked, ['Pixel']);
      final c = await dial();
      await c.hello(key);
      expect(c.computerName, 'mesa');
    });

    test('Dado que a pessoa recusa, então o telefone não entra', () async {
      host.accept = false;
      final c = await dial();
      final key = newSecret();
      await expectLater(
        c.pair(server.offer(const Duration(minutes: 1)), key, 'x'),
        fails(SyncError.refused),
      );
      await expectLater((await dial()).hello(key), fails(SyncError.refused));
    });

    test('Dado nenhum QR, um QR usado, vencido ou recolhido, então o segredo '
        'não vale e ninguém é perguntado', () async {
      Future<void> refuse(String s) async => expectLater(
        (await dial()).pair(s, newSecret(), 'x'),
        fails(SyncError.refused),
      );
      await refuse(newSecret());
      final used = server.offer(const Duration(minutes: 2));
      await (await dial()).pair(used, newSecret(), 'a');
      await refuse(used);
      await refuse(server.offer(const Duration(milliseconds: -1)));
      final gone = server.offer(const Duration(minutes: 2));
      server.withdrawOffer();
      await refuse(gone);
      expect(host.asked, ['a']);
    });

    test('Dado um segredo errado, então ele queima também o certo', () async {
      final right = server.offer(const Duration(minutes: 2));
      await expectLater(
        (await dial()).pair(newSecret(), newSecret(), 'x'),
        fails(SyncError.refused),
      );
      await expectLater(
        (await dial()).pair(right, newSecret(), 'x'),
        fails(SyncError.refused),
      );
      expect(host.asked, isEmpty);
    });

    test('Dado um telefone desconhecido ou esquecido, então ele é recusado, e '
        'a conversa aberta acaba', () async {
      await expectLater(
        (await dial()).hello(newSecret()),
        fails(SyncError.refused),
      );
      final key = await paired();
      final c = await dial();
      await c.hello(key);
      host.phones.clear();
      server.drop(digestOf(key));
      await expectLater(c.books(), fails(SyncError.broken));
      await expectLater((await dial()).hello(key), fails(SyncError.refused));
    });
  });

  group('quem finge', () {
    test('Dado outro computador no endereço, então o telefone para antes de '
        'mandar a chave', () async {
      final fake = await serve(other);
      addTearDown(fake.close);
      await expectLater(dial(to: fake), fails(SyncError.impostor));
    });

    test('Dado um computador falso que manda junto o certificado do '
        'verdadeiro, em qualquer ordem, então também não passa', () async {
      final fake = await serve(
        other,
        chain: [...other.certificate, ...me.certificate],
      );
      addTearDown(fake.close);
      await expectLater(dial(to: fake), fails(SyncError.impostor));
      // O certificado do verdadeiro na frente, sem a chave dele.
      expect(
        () => serve(other, chain: [...me.certificate, ...other.certificate]),
        throwsA(isA<TlsException>()),
      );
    });

    test(
      'Dado um telefone que só fala o TLS 1.2, então não há conversa',
      () async {
        // O teto do cliente não se escolhe no Dart: quem prova é o openssl.
        final r = await Process.run('openssl', [
          's_client',
          '-connect',
          '127.0.0.1:${server.port}',
          '-tls1_2',
        ]);
        expect(r.exitCode, isNot(0));
      },
      skip: Process.runSync('which', ['openssl']).exitCode != 0,
    );
  });

  group('quem abusa', () {
    /// Quanto o serviço leva para fechar [s].
    Future<int> untilClosed(Socket s) async {
      final t = Stopwatch()..start();
      await s
          .drain<void>()
          .timeout(const Duration(seconds: 4))
          .catchError((Object e) => e is TimeoutException ? throw e : null);
      s.destroy();
      return t.elapsedMilliseconds;
    }

    Future<SecureSocket> raw() => SecureSocket.connect(
      lo,
      server.port,
      context: SecurityContext(withTrustedRoots: false),
      onBadCertificate: (_) => true,
    );

    test(
      'Dado quem conecta e cala, com ou sem TLS, então o prazo o derruba',
      () async {
        expect(
          await untilClosed(await Socket.connect(lo, server.port)),
          lessThan(2000),
        );
        expect(await untilClosed(await raw()), lessThan(2000));
        final half = await raw();
        half.write('{"quill":1,');
        expect(await untilClosed(half), lessThan(2000));
      },
    );

    test('Dado lixo, uma mensagem enorme ou JSON de outra forma, então a '
        'conexão cai, e o serviço continua', () async {
      final s = await Socket.connect(lo, server.port);
      s.write('GET / HTTP/1.0\r\n\r\n');
      await untilClosed(s);
      for (final m in [
        'x' * 5000,
        '[1]\n',
        '{"quill":1,"ola":3}\n',
        '\xff\n',
      ]) {
        final t = await raw();
        t.write(m);
        await untilClosed(t);
      }
      final key = await paired();
      await (await dial()).hello(key);
    });

    test('Dado conexões demais, então as que passam do teto caem na hora, e '
        'depois do prazo há lugar de novo', () async {
      final many = [
        for (var i = 0; i < SyncServer.maxConnections + 4; i++)
          await Socket.connect(lo, server.port),
      ];
      await Future.wait(many.map(untilClosed));
      final key = await paired();
      await (await dial()).hello(key);
    });

    test('Dado um telefone pareado que pede um caminho fora do livro, então a '
        'conexão cai sem entregar nada', () async {
      final dir = _book(tmp.path);
      File('$dir/segredo.txt').writeAsStringSync('nada disso');
      host.sharedBooks = [(id: 'l1', dir: dir)];
      final key = await paired();
      for (final p in [
        'segredo.txt',
        '../../etc/passwd',
        '/etc/passwd',
        'versoes/x.odt',
      ]) {
        final s = await raw();
        s.write('${jsonEncode({'quill': protocolVersion, 'ola': key})}\n');
        s.write(
          '${jsonEncode({
            'pede': 'arquivos',
            'livro': 'l1',
            'caminhos': [p],
          })}\n',
        );
        final got = await utf8.decodeStream(s.cast<List<int>>());
        expect(got.trim().split('\n'), hasLength(1), reason: p);
        expect(got, contains('"ok":true'));
      }
    });
  });

  group('o livro', () {
    late String dir, key;
    setUp(() async {
      dir = _book(tmp.path);
      host.sharedBooks = [(id: 'l1', dir: dir)];
      key = await paired();
    });

    Future<int?> bring(String to, {String? current}) async {
      final c = await dial();
      await c.hello(key);
      expect(await c.books(), [(id: 'l1', folder: 'Livro.psitobook')]);
      final n = await c.bringBook('l1', '${tmp.path}/$to', current: current);
      await c.done();
      return n;
    }

    test('Dado um documento com versões, então elas se listam, uma se lê e uma '
        'se pede de volta; um caminho de fora se recusa', () async {
      host
        ..versions['v1.odt'] = (File('${tmp.path}/v1.odt')
          ..writeAsStringSync('era assim'))
        ..day = (day: '2026-12-26', base: {'c1': 7});
      final c = await dial();
      await c.hello(key);
      expect(c.can('comentarios') && c.can('versoes'), isTrue);
      final day = (await c.day('l1'))!;
      expect((day.day, day.base['c1']), ('2026-12-26', 7));
      final v = (await c.versions('l1', 'c1')).single;
      expect((v.file, v.name, v.words), ('v1.odt', 'Antes', 3));
      expect(utf8.decode(await c.version('l1', 'c1', v.file)), 'era assim');
      await c.restore('l1', 'c1', v.file);
      expect(host.restored, ['c1/v1.odt']);
      for (final bad in ['../v1.odt', 'v2.odt']) {
        await expectLater(
          c.version('l1', 'c1', bad),
          throwsA(isA<SyncException>()),
        );
      }
      host.accept = false;
      await expectLater(
        c.restore('l1', 'c1', v.file),
        throwsA(
          isA<SyncException>().having((e) => e.error, 'erro', SyncError.busy),
        ),
      );
      c.close();
    });

    test('Dado um livro escolhido, então vêm o livro.json e os documentos '
        'dele, e nada mais da pasta', () async {
      File('$dir/capitulos/solto.odt').writeAsStringSync('fora do livro');
      Directory('$dir/versoes').createSync();
      File('$dir/versoes/v.odt').writeAsStringSync('velho');
      expect(await bring('a'), 4);
      final names = [
        for (final f in Directory('${tmp.path}/a').listSync(recursive: true))
          if (f is File) f.path.substring('${tmp.path}/a/'.length),
      ]..sort();
      expect(names, [
        'capitulos/001-um.odt',
        'capitulos/002-dois.odt',
        'livro.json',
        'notas/ana.odt',
      ]);
      expect(readBook('${tmp.path}/a').title, 'Livro');
      expect(host.syncs, 1);
    });

    test('Dado nada mudado, então nada vem; dado um capítulo mudado, então só '
        'ele vem, e o resto sai da cópia', () async {
      await bring('a');
      final a = '${tmp.path}/a';
      expect(await bring('b', current: a), isNull);
      expect(Directory('${tmp.path}/b').existsSync(), isFalse);
      File('$dir/capitulos/002-dois.odt').writeAsStringSync('dois, de novo');
      expect(await bring('b', current: a), 1);
      expect(
        File('${tmp.path}/b/capitulos/002-dois.odt').readAsStringSync(),
        'dois, de novo',
      );
      expect(
        File('${tmp.path}/b/capitulos/001-um.odt').readAsStringSync(),
        'um',
      );
    });

    test('Dado um arquivo grande, então ele chega inteiro', () async {
      final big = Uint8List(6 << 20);
      for (var i = 0; i < big.length; i++) {
        big[i] = (i * 31 + i ~/ 977) & 255;
      }
      File('$dir/capitulos/001-um.odt').writeAsBytesSync(big);
      await bring('a');
      expect(File('${tmp.path}/a/capitulos/001-um.odt').readAsBytesSync(), big);
    });

    test('Dado um livro que deixou de ser escolhido, então o telefone não o '
        'traz mais', () async {
      final c = await dial();
      await c.hello(key);
      host.sharedBooks = [];
      expect(await c.books(), isEmpty);
      await expectLater(
        c.bringBook('l1', '${tmp.path}/a'),
        fails(SyncError.changed),
      );
    });
  });

  group('o que vem de fora', () {
    test('o link vai e volta, e um que aponte para fora da rede local ou não '
        'esteja inteiro não vale', () {
      final link = PairingLink(
        hosts: ['192.168.0.7', '10.1.2.3'],
        port: 48231,
        fingerprint: me.fingerprint,
        secret: newSecret(),
      );
      final text = '$link';
      expect(text.length, lessThan(220));
      final back = PairingLink.parse(text)!;
      expect(back.hosts, link.hosts);
      expect(back.fingerprint, link.fingerprint);
      expect(back.secret, link.secret);
      for (final bad in [
        text.replaceFirst('10.1.2.3', '8.8.8.8'),
        text.replaceFirst('10.1.2.3', 'exemplo.com'),
        text.replaceFirst('v=1', 'v=2'),
        text.replaceFirst('48231', '99999'),
        text.replaceFirst('psitoquill', 'https'),
        text.substring(0, text.length - 5),
        '',
        'psitoquill://parear?%zz',
      ]) {
        expect(PairingLink.parse(bad), isNull, reason: bad);
      }
    });

    test('os caminhos: só o livro.json e os ODTs das pastas do livro', () {
      for (final ok in ['livro.json', 'capitulos/001-a.odt', 'notas/ana.odt']) {
        expect(isBookFile(ok), isTrue, reason: ok);
      }
      for (final bad in [
        '../livro.json',
        'capitulos/../x.odt',
        'capitulos/a/b.odt',
        '/capitulos/a.odt',
        'capitulos/.a.odt',
        'versoes/a.odt',
        'capitulos/a.txt',
        'capitulos/a\n.odt',
        '',
      ]) {
        expect(isBookFile(bad), isFalse, reason: bad);
      }
    });

    test('só os endereços da rede local', () {
      for (final ok in [
        '10.0.0.1',
        '172.16.0.1',
        '172.31.9.9',
        '192.168.1.1',
        '169.254.1.1',
      ]) {
        expect(isLocalHost(ok), isTrue, reason: ok);
      }
      for (final bad in [
        '8.8.8.8',
        '172.32.0.1',
        '100.64.0.1',
        '192.169.0.1',
        '::1',
        'localhost',
      ]) {
        expect(isLocalHost(bad), isFalse, reason: bad);
      }
    });

    test('o nome do aparelho sai curto e sem caracteres escondidos', () {
      expect(cleanName(' Pixel\u202e\n 8 '), 'Pixel 8');
      expect(cleanName('a' * 100), hasLength(40));
      expect(checkNumber(digestOf('x')), matches(r'^\d{3} \d{3}$'));
    });
  });

  test('a identidade fica guardada, só para esta conta', () {
    final dir = Directory('${tmp.path}/telefone');
    final a = Identity.load(dir);
    expect(Identity.load(dir).fingerprint, a.fingerprint);
    expect(dir.statSync().modeString(), 'rwx------');
  });

  group('o que o telefone mudou', () {
    late String key;
    setUp(() async {
      host.sharedBooks = [(id: 'l1', dir: _book(tmp.path))];
      key = await paired();
    });
    final base = [
      Para('Text body', const [ParaRun('Um.')]),
    ];
    ChangePacket packet() => ChangePacket(
      'x1',
      plans: [
        (
          id: 'c1',
          base: const NodePlan(),
          now: const NodePlan(synopsis: 'ação 😀'),
        ),
      ],
      texts: [
        (
          id: 'c1',
          edit: TextEdit(base, [
            (
              origin: 0,
              para: Para('Text body', const [ParaRun('Dois.', italic: true)]),
            ),
          ]),
        ),
      ],
      drafts: [(id: 'd1', title: 'Ideia\n', paras: base)],
    );

    test(
      'Dado um pacote, então ele chega inteiro, e a resposta volta',
      () async {
        host.answer = const [Conflict(ConflictKind.beat, 'Um', 'perdida')];
        final c = await dial();
        await c.hello(key);
        final r = await c.sendChanges('l1', packet());
        expect(r.single.text, 'perdida');
        final got = host.packets.single;
        expect(
          jsonEncode(got.toJson()),
          jsonEncode(
            (packet().toJson()
              ..['rascunhos'] = [
                {
                  'id': 'd1',
                  'titulo': 'Ideia',
                  'texto': [base.single.toJson()],
                },
              ]),
          ),
        );
        // A conversa continua na mesma conexão.
        expect(await c.books(), hasLength(1));
      },
    );

    test('Dado que o computador não pode agora, ou o livro não foi escolhido, '
        'então o telefone sabe, e a conversa continua', () async {
      host.answer = null;
      final c = await dial();
      await c.hello(key);
      await expectLater(c.sendChanges('l1', packet()), fails(SyncError.busy));
      await expectLater(
        c.sendChanges('l9', packet()),
        fails(SyncError.changed),
      );
      expect(host.packets, hasLength(1));
      expect(await c.books(), hasLength(1));
    });

    test('Dado um pacote torto, enorme ou sem parear, então a conexão cai, e '
        'nada chega ao livro', () async {
      Future<void> refuse(
        Map<String, Object?> ask,
        List<int> body, {
        String? as,
      }) async {
        final s = await SecureSocket.connect(
          lo,
          server.port,
          context: SecurityContext(withTrustedRoots: false),
          onBadCertificate: (_) => true,
        );
        s.write(
          '${jsonEncode({'quill': protocolVersion, 'ola': as ?? key})}\n${jsonEncode(ask)}\n',
        );
        s.add(body);
        final got = await utf8
            .decodeStream(s.cast<List<int>>())
            .catchError((Object _) => '');
        expect(got.trim().split('\n').length, lessThanOrEqualTo(1));
      }

      Future<void> bad(Object? j, {String? as}) {
        final b = utf8.encode(jsonEncode(j));
        return refuse(
          {'pede': 'mudancas', 'livro': 'l1', 't': b.length},
          b,
          as: as,
        );
      }

      final ok = packet().toJson();
      await bad([1]);
      await bad({...ok, 'pacote': '../x'});
      await bad({
        ...ok,
        'rascunhos': [
          {'id': '../../x', 'titulo': '', 'texto': <Object?>[]},
        ],
      });
      await bad({
        ...ok,
        'textos': [
          {
            'id': 'c1',
            'base': <Object?>[],
            'agora': [3],
          },
        ],
      });
      await bad({
        ...ok,
        'planos': [3],
      });
      await bad(ok, as: newSecret());
      await refuse({
        'pede': 'mudancas',
        'livro': 'l1',
        't': maxPacketBytes + 1,
      }, const []);
      await refuse({'pede': 'mudancas', 'livro': 'l1', 't': -1}, const []);
      expect(host.packets, isEmpty);
      await (await dial()).hello(key);
    });
  });
}

String _book(String root) {
  final dir = '$root/Livro.psitobook';
  createBookDir(dir);
  void put(String f, String text) => File('$dir/$f')
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(text);
  put('capitulos/001-um.odt', 'um');
  put('capitulos/002-dois.odt', 'dois');
  put('notas/ana.odt', 'ana');
  writeBook(
    dir,
    Book(
      title: 'Livro',
      nodes: [
        BookNode(
          id: 'c1',
          kind: BookNodeKind.chapter,
          title: 'Um',
          file: 'capitulos/001-um.odt',
        ),
        BookNode(
          id: 'c2',
          kind: BookNodeKind.chapter,
          title: 'Dois',
          file: 'capitulos/002-dois.odt',
        ),
      ],
      notes: [BookNote(id: 'n1', name: 'Ana', file: 'notas/ana.odt')],
    ),
  );
  return dir;
}
