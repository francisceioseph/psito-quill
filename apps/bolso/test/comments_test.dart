// Os comentários e as versões no telefone (D-142): o que se faz numa conversa
// vai uma vez só, com a conexão cortada em cada ponto, e as duas telas.
import 'dart:io';
import 'dart:typed_data';

import 'package:bolso/src/desk.dart';
import 'package:bolso/src/library.dart';
import 'package:bolso/src/pages/versions_page.dart';
import 'package:bolso/src/pages/when_text.dart';
import 'package:bolso/src/pending.dart';
import 'package:bolso/src/sync.dart';
import 'package:bolso/src/version_diff.dart';
import 'package:bolso/l10n/gen/app_localizations_pt.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_sync/client.dart';
import 'package:psito_quill_sync/fonts.dart';
import 'package:psito_quill_sync/link.dart';
import 'package:psito_quill_sync/packet.dart';
import 'package:psito_quill_sync/server.dart';

// O desktop não é um pacote do app, e a identidade só existe nele.
// ignore: avoid_relative_lib_imports
import '../../../lib/src/sync/identity.dart';
import '../../../test/support/odt_stub.dart';
import 'support.dart';

Para p(String t) => Para('Text body', [ParaRun(t)]);

String note(String who, String at, String text, String attrs) =>
    '<office:annotation $attrs><dc:creator>$who</dc:creator><dc:date>$at'
    '</dc:date><text:p>$text</text:p></office:annotation>';

/// O capítulo com uma conversa em "dois dois", na segunda vez dele.
String body({List<CommentChange> done = const []}) {
  final resolved = done.any((c) => c.action == CommentAction.resolve);
  return '<text:p>Um.</text:p><text:p>dois e '
      '${note('Bia', '2026-12-20T10:00:00', 'Qual?', 'office:name="a" loext:resolved="$resolved"')}'
      'dois<office:annotation-end office:name="a"/>'
      '${[for (final c in done)
        if (c.action == CommentAction.reply) note('Ana', c.when, c.text, 'loext:parent-name="a"')].join()}'
      ' e três.</text:p><text:p>Fim.</text:p>';
}

const file = 'capitulos/001-a-poeira.odt';

class _Host with SyncHost {
  _Host(this.dir);
  final String dir;
  final phones = <List<int>>[];
  final answers = <String, PacketAnswer>{};
  final done = <CommentChange>[];
  final restored = <String>[];
  Future<void> Function()? before, after;
  @override
  List<SharedBook> get sharedBooks => [(id: 'l1', dir: dir)];
  @override
  String get computerName => 'mesa';
  @override
  bool knows(List<int> d) => phones.any((x) => sameBytes(x, d));
  @override
  Future<bool> confirmPhone(String name, List<int> d) async {
    phones.add(d);
    return true;
  }

  @override
  Future<PacketAnswer?> applyChanges(
    SharedBook book,
    List<int> d,
    ChangePacket packet,
  ) async {
    if (before case final cut?) {
      await cut();
      return null;
    }
    if (answers[packet.id] case final a?) return a;
    done.addAll(packet.comments);
    writeOdtWithContent('$dir/$file', contentXml(body(done: done)));
    answers[packet.id] = const [];
    await after?.call();
    return const [];
  }

  @override
  List<DocVersion> versionsOf(SharedBook book, String doc) => [
    (file: 'v.odt', at: DateTime(2026, 12, 20), name: 'Antes', words: 3),
  ];
  @override
  Future<bool> restoreVersion(SharedBook book, String doc, String f) async {
    restored.add(f);
    writeOdtWithContent('$dir/$file', contentXml('<text:p>Era.</text:p>'));
    return true;
  }

  @override
  Future<List<BookFont>> fontsOf(SharedBook book) async => const [];
  @override
  File? fontFile(String hash) => null;
  @override
  void phoneSynced(List<int> d) {}
  @override
  Future<void> settled() async {}
}

/// O computador das telas, sem rede.
class _Desk implements Desk {
  Set<String> abilities = {'comentarios', 'versoes', 'revisao'};
  List<DocVersion> all = const [];
  Uint8List bytes = Uint8List(0);
  SyncError? error;
  final asked = <String>[];
  @override
  bool can(String what) => abilities.contains(what);
  @override
  Future<List<DocVersion>> versions(String folder, String doc) async =>
      error == null ? all : throw SyncException(error!);
  @override
  Future<Uint8List> version(String folder, String doc, String file) async =>
      bytes;
  @override
  Future<void> restore(String folder, String doc, String file) async {
    if (error != null) throw SyncException(error!);
    asked.add(file);
  }
}

void main() {
  const folder = 'Terra.psitobook';

  group('o diário', () {
    late Pending d;
    late String root;
    final t = parseThreads(contentXml(body())).single;
    setUp(() => d = Pending(root = tempRoot()));

    test('Dado resolver e reabrir antes de ir, então nada vai', () {
      d
        ..putComment(folder, 'c1', t, CommentAction.resolve)
        ..putComment(folder, 'c1', t, CommentAction.reopen);
      expect(d.hasUnsent(folder), isFalse);
      // A caminho, reabrir é uma mudança nova.
      d.putComment(folder, 'c1', t, CommentAction.resolve);
      expect(d.toSend(folder)!.comments, hasLength(1));
      d.putComment(folder, 'c1', t, CommentAction.reopen);
      expect(d.commentsOver(folder, 'c1', [t]).single.resolved, isFalse);
      d.settle(folder, const []);
      expect(d.toSend(folder)!.comments.single.action, CommentAction.reopen);
    });

    test('Dadas duas respostas iguais no mesmo segundo, então são duas; uma '
        'que não foi se apaga', () {
      final at = DateTime(2026, 12, 26, 9);
      for (var i = 0; i < 2; i++) {
        d.putComment(folder, 'c1', t, CommentAction.reply, text: 'Sim', at: at);
      }
      final now = d.commentsOver(folder, 'c1', [t]).single;
      expect(now.replies, hasLength(2));
      final last = now.replies.last.key;
      d.dropComment(folder, d.replyId(folder, 'c1', last.date, last.text));
      expect(d.commentsOver(folder, 'c1', [t]).single.replies, hasLength(1));
      expect(Pending(root).toSend(folder)!.comments, hasLength(1));
    });

    test('Dado um computador antigo, então os comentários esperam aqui, e o '
        'resto vai', () {
      d.putComment(folder, 'c1', t, CommentAction.resolve);
      expect(d.toSend(folder, comments: false), isNull);
      d.putText(folder, 'c1', TextEdit([p('a')], [(origin: 0, para: p('b'))]));
      final sent = d.toSend(folder, comments: false)!;
      expect((sent.texts.length, sent.comments.length), (1, 0));
      expect(d.hasFreshText(folder), isFalse);
      d.settle(folder, const []);
      expect(d.toSend(folder)!.comments, hasLength(1));
      // Um que ficou antigo no meio também não os perde.
      expect(d.toSend(folder, comments: false), isNull);
      expect(Pending(root).toSend(folder)!.comments, hasLength(1));
    });
  });

  group('a conversa cortada', () {
    final id = Identity.create();
    late _Host desk;
    late SyncServer server;
    late FakePhone phone;
    late Library library;
    late PhoneSync sync;
    late String home;

    Future<SyncServer> serve([int port = 0]) => SyncServer.start(
      host: desk,
      certificate: id.certificate,
      privateKey: id.privateKey,
      address: InternetAddress.loopbackIPv4,
      port: port,
    );
    void restart() {
      library = Library(phone, phone.root)..load();
      sync = PhoneSync(phone, library, phone.root);
    }

    List<BookThread> threads() => library.pending.commentsOver(
      home,
      'c1',
      readThreads('${library.dirOf(home)}/$file')!,
    );
    setUp(() async {
      final dir = '${tempRoot()}/$folder';
      writeSmallBook(dir);
      writeOdtWithContent('$dir/$file', contentXml(body()));
      desk = _Host(dir);
      server = await serve();
      phone = FakePhone(tempRoot());
      restart();
      expect(
        await sync.pair(
          PairingLink(
            hosts: const ['127.0.0.1'],
            port: server.port,
            fingerprint: id.fingerprint,
            secret: server.offer(const Duration(minutes: 2)),
          ),
        ),
        isTrue,
      );
      home = nameOf(library.books.single.dir);
      expect(sync.can('comentarios'), isTrue);
      final t = threads().single;
      library.pending
        ..putComment(home, 'c1', t, CommentAction.reply, text: 'O de casa.')
        ..putComment(home, 'c1', t, CommentAction.resolve);
    });
    tearDown(() => server.close());

    final cuts = <String, Future<void> Function()>{
      'antes de falar com ele': () async => server.close(),
      'antes de ele juntar': () async =>
          desk.before = () async => server.close(),
      'depois de juntar, antes da resposta': () async =>
          desk.after = () async => server.close(),
      'depois da resposta, antes da cópia nova': () async =>
          desk.after = () async =>
              File('${desk.dir}/livro.json')
                  .renameSync('${desk.dir}/livro.fora'),
      'em ponto nenhum': () async {},
    };
    for (final MapEntry(key: name, value: cut) in cuts.entries) {
      test('Dada a queda $name, então nada se perde nem se repete', () async {
        await cut();
        await sync.sync();
        // Com ou sem queda, a tela mostra o que se fez.
        restart();
        expect(threads().single.resolved, isTrue);
        expect(threads().single.replies.single.key.text, 'O de casa.');
        desk
          ..before = null
          ..after = null;
        final out = File('${desk.dir}/livro.fora');
        if (out.existsSync()) out.renameSync('${desk.dir}/livro.json');
        await server.close();
        server = await serve(server.port);
        await sync.sync();
        expect(sync.error, isNull);
        expect(desk.done, hasLength(2));
        expect(library.pending.hasUnsent(home), isFalse);
        expect(threads().single.replies.single.key.author, 'Ana');
        expect(threads().single.resolved, isTrue);
      });
    }

    test('Dado o pedido de volta, então o que se escreveu vai antes, e a cópia '
        'vem como ficou', () async {
      expect((await sync.versions(home, 'c1')).single.name, 'Antes');
      await sync.restore(home, 'c1', 'v.odt');
      expect(desk.restored, ['v.odt']);
      expect(desk.done, hasLength(2));
      expect(
        readParagraphs('${library.dirOf(home)}/$file')!.paras.single.text,
        'Era.',
      );
    });

    test(
      'Dado um texto que o computador não juntou, então a volta se recusa',
      () async {
        final base = readParagraphs('${library.dirOf(home)}/$file')!.paras;
        library.pending.putText(
          home,
          'c1',
          TextEdit(base, [(origin: 0, para: p('Outro.'))]),
        );
        library.writerOpened();
        await expectLater(
          sync.restore(home, 'c1', 'v.odt'),
          throwsA(isA<SyncException>()),
        );
        expect(desk.restored, isEmpty);
      },
    );
  });

  group('a comparação', () {
    String show(DiffPara d) => d
        .map(
          (x) => switch (x.kind) {
            DiffKind.same => x.text,
            DiffKind.now => '[-${x.text}]',
            DiffKind.version => '[+${x.text}]',
          },
        )
        .join();
    test('Dado um parágrafo mexido, um que saiu e um que entrou, então cada um '
        'se vê no lugar', () {
      final d = diffVersion(
        [
          p('Um.'),
          p('Ela não respondeu. Olhou para trás e seguiu.'),
          p('Novo aqui.'),
        ],
        [
          p('Velho.'),
          p('Um.'),
          p('Ela não respondeu. Olhou para o céu e seguiu.'),
        ],
      );
      expect(d.map(show), [
        '[+Velho.]',
        'Um.',
        'Ela não respondeu. Olhou para [-trás ][+o céu ]e seguiu.',
        '[-Novo aqui.]',
      ]);
    });
    test('Dados dois textos sem nada em comum, então não se misturam', () {
      expect(
        show(diffWords('Ana desceu a ladeira', 'Um vento frio veio')),
        '[-Ana desceu a ladeira][+Um vento frio veio]',
      );
    });
  });

  test('As datas se dizem como se fala', () async {
    await initializeDateFormatting('pt');
    final l = AppLocalizationsPt(), now = DateTime(2026, 1, 1, 9);
    expect(whenText(l, DateTime(2026, 1, 1, 8, 5), now: now), 'hoje, 08:05');
    expect(whenText(l, DateTime(2025, 12, 31, 22), now: now), 'ontem, 22:00');
    expect(
      whenText(l, DateTime(2025, 12, 20), now: now),
      '20 de dezembro de 2025',
    );
  });

  group('as telas', () {
    late FakePhone phone;
    late _Desk desk;
    late String dir;
    setUp(() {
      phone = FakePhone(tempRoot());
      desk = _Desk();
      dir = '${phone.root}/livros/$folder';
      writeSmallBook(dir);
      writeOdtWithContent('$dir/$file', contentXml(body()));
    });
    Future<Library> open(WidgetTester tester) async {
      final l = await pumpBolso(tester, phone)
        ..isLinked = ((_) => true)
        ..desk = desk;
      await tapAndRead(tester, find.text('A poeira'));
      return l;
    }

    Future<void> menu(WidgetTester tester, String item) async {
      await tester.tap(find.byTooltip('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(item));
      await tester.pumpAndSettle();
    }

    Future<void> comments(WidgetTester tester) async {
      await tester.tap(find.byTooltip(RegExp('^Revisão')));
      await tester.pumpAndSettle();
    }

    testWidgets('Dado um comentário, então a marca o abre; responder e '
        'resolver ficam no diário, e a marca some', (tester) async {
      final l = await open(tester);
      // O trecho comentado é o segundo "dois".
      TextSpan? lit;
      tester
          .widget<RichText>(find.textContaining('dois e', findRichText: true))
          .text
          .visitChildren((s) {
            if (s is TextSpan && s.style?.backgroundColor != null) lit = s;
            return true;
          });
      expect(lit!.toPlainText(), 'dois');

      await tester.tap(find.byTooltip('1 comentário'));
      await tester.pumpAndSettle();
      expect(find.text('Qual?'), findsOneWidget);
      await tester.tap(find.text('Responder'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('resposta')), 'O de casa');
      // Fechar no meio não perde o que se escrevia.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('1 comentário'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Responder'));
      await tester.pumpAndSettle();
      expect(find.text('O de casa'), findsOneWidget);
      await tester.tap(find.text('Responder').last);
      await tester.pumpAndSettle();
      expect(find.text('Você · vai na próxima sincronização'), findsOneWidget);
      await tester.tap(find.text('Resolver'));
      await tester.pumpAndSettle();
      expect(find.text('Capítulo revisto'), findsOneWidget);
      expect(find.textContaining('1 comentário resolvido'), findsOneWidget);
      final sent = l.pending.toSend(folder)!;
      expect(sent.comments.map((c) => c.action), [
        CommentAction.reply,
        CommentAction.resolve,
      ]);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byTooltip('1 comentário'), findsNothing);
      // O resolvido continua atrás do botão da barra.
      await comments(tester);
      await tester.tap(find.text('Ver a lista'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Qual?'));
      await tester.pumpAndSettle();
      expect(find.text('Reabrir'), findsOneWidget);
      // O texto fica à vista, e o voltar fecha só o cartão.
      expect(
        find.textContaining('dois e', findRichText: true).hitTestable(),
        findsOneWidget,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Reabrir'), findsNothing);
      expect(find.byKey(const Key('leitura')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Dadas duas conversas, então as setas vão de uma à outra; sem '
        'nenhuma, o app diz', (tester) async {
      writeOdtWithContent(
        '$dir/$file',
        contentXml(
          '${body()}<text:p>${note('Bia', '2026-12-21T10:00:00', 'Outra?', 'office:name="b"')}'
          'quatro<office:annotation-end office:name="b"/></text:p>',
        ),
      );
      await open(tester);
      await comments(tester);
      expect(find.text('2 para rever'), findsOneWidget);
      expect(find.text('Qual?'), findsOneWidget);
      await tester.tap(find.byTooltip('Próxima'));
      await tester.pumpAndSettle();
      expect(find.text('Outra?'), findsOneWidget);
      expect(find.text('Qual?'), findsNothing);
      await tester.tap(find.byTooltip('Anterior'));
      await tester.pumpAndSettle();
      expect(find.text('Qual?'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tapAndRead(tester, find.text('Próximo capítulo'));
      await comments(tester);
      expect(find.text('Este texto não tem nada por rever.'), findsOneWidget);
    });

    testWidgets('Dado um computador antigo, então se lê, e não se promete '
        'responder', (tester) async {
      desk.abilities = {};
      await open(tester);
      await comments(tester);
      expect(find.text('Qual?'), findsOneWidget);
      expect(find.text('Responder'), findsNothing);
      expect(find.textContaining('versão nova do Quill'), findsOneWidget);
    });

    testWidgets('Dada a letra a 200% e uma tela pequena, então as conversas '
        'cabem', (tester) async {
      tester.view
        ..physicalSize = const Size(320, 640)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester);
      await tester.tap(find.byTooltip('1 comentário'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    });

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pumpAndSettle();
    }

    testWidgets('Dada uma versão, então se vê o que muda, os iguais se dobram, '
        'e a volta se confirma', (tester) async {
      final v = '${tempRoot()}/v.odt';
      writeOdtWithContent(
        v,
        contentXml(
          '<text:p>Um.</text:p>${body().substring('<text:p>Um.</text:p>'.length).replaceFirst('Fim.', 'Era o fim.')}',
        ),
      );
      desk
        ..bytes = File(v).readAsBytesSync()
        ..all = [
          (file: 'v.odt', at: DateTime(2025, 12, 20), name: '', words: 7),
        ];
      await open(tester);
      await tester.tap(find.byTooltip('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Versões'));
      await settle(tester);
      expect(find.text('Versões de A poeira'), findsOneWidget);
      expect(find.text('Guardada sozinha · 7 palavras'), findsOneWidget);
      // A mais nova já vem aberta.
      expect(find.text('20 de dezembro de 2025'), findsOneWidget);
      expect(
        find.textContaining('Era o fim.', findRichText: true),
        findsOneWidget,
      );
      await tester.tap(find.text('Voltar a esta versão'));
      await tester.pumpAndSettle();
      desk.error = SyncError.busy;
      await tester.tap(find.text('Voltar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('nada mudou'), findsOneWidget);
      desk.error = null;
      await tester.tap(find.text('Voltar a esta versão'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Voltar'));
      await tester.pumpAndSettle();
      expect(desk.asked, ['v.odt']);
      expect(find.byType(VersionsPage), findsNothing);
      expect(find.byKey(const Key('leitura')), findsOneWidget);
    });

    testWidgets('Dado o computador longe, então as versões dizem por quê, e se '
        'tenta de novo', (tester) async {
      desk.error = SyncError.unreachable;
      await open(tester);
      await menu(tester, 'Versões');
      expect(find.text('Tentar de novo'), findsOneWidget);
      desk.error = null;
      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      expect(find.textContaining('ainda não guardou'), findsOneWidget);
    });
  });
}
