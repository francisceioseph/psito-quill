// Escrever no telefone (D-132, D-133): o diário, a troca cortada em cada
// ponto, o campo com negrito e itálico, e as telas.
import 'dart:io';
import 'dart:math';

import 'package:bolso/src/library.dart';
import 'package:bolso/src/pages/page_bars.dart';
import 'package:bolso/src/pages/runs_controller.dart';
import 'package:bolso/src/pending.dart';
import 'package:bolso/src/sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/book_io.dart';
import 'package:psito_quill_book/chapter_text.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/overlay.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_sync/fonts.dart';
import 'package:psito_quill_sync/link.dart';
import 'package:psito_quill_sync/packet.dart';
import 'package:psito_quill_sync/server.dart';

// O desktop não é um pacote do app, e a identidade só existe nele.
// ignore: avoid_relative_lib_imports
import '../../../lib/src/sync/identity.dart';
import '../../../test/support/odt_stub.dart';
import 'support.dart';

Para p(String t, {bool i = false}) =>
    Para('Text body', [ParaRun(t, italic: i)]);
TextEdit edit(List<Para> base, List<(int?, String)> now) =>
    TextEdit(base, [for (final (o, t) in now) (origin: o, para: p(t))]);

/// O computador que junta de verdade o plano, no `livro.json`.
class Joiner with SyncHost {
  Joiner(this.dir);
  final String dir;
  final phones = <List<int>>[];
  final seen = <String>[];
  final answers = <String, PacketAnswer>{};
  int applied = 0;

  /// Corta a conexão depois de juntar, antes da resposta.
  Future<void> Function()? cut;
  bool can = true;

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
    seen.add(packet.id);
    if (!can) return null;
    if (answers[packet.id] case final a?) return a;
    applied++;
    final b = readBook(dir);
    final lost = <Conflict>[];
    for (final c in packet.plans) {
      final n = b.findAny(c.id)!;
      final r = mergePlan(c.base, c.now, NodePlan.of(n));
      r.plan.applyTo(n);
      lost.addAll([for (final (k, t) in r.lost) Conflict(k, n.title, t)]);
    }
    writeBook(dir, b);
    answers[packet.id] = lost;
    await cut?.call();
    return lost;
  }

  @override
  Future<List<BookFont>> fontsOf(SharedBook book) async => fonts;
  @override
  File? fontFile(String hash) => fontFiles[hash];
  List<BookFont> fonts = [];
  final fontFiles = <String, File>{};

  @override
  void phoneSynced(List<int> d) {}
  @override
  Future<void> settled() async {}
}

void main() {
  group('o diário', () {
    late String root;
    setUp(() => root = tempRoot());
    const f = 'Terra.psitobook';

    test('Dado um texto mudado, então ele continua aqui depois de reiniciar, e '
        'voltar ao que era o apaga', () {
      final base = [p('um'), p('dois')];
      Pending(root).putText(f, 'c1', edit(base, [(0, 'um'), (1, 'três')]));
      final again = Pending(root);
      expect(again.textOf(f, 'c1')!.paras.last.text, 'três');
      expect(again.hasUnsent(f), isTrue);
      again.putText(f, 'c1', edit(base, [(0, 'um'), (1, 'dois')]));
      expect(again.hasUnsent(f), isFalse);
      expect(Directory('$root/escrito').listSync(), isEmpty);
    });

    test('Dado um pacote enviado, então o que se escreve depois parte dele, e '
        'vai no seguinte', () {
      final d = Pending(root)
        ..putText(f, 'c1', edit([p('um')], [(0, 'dois')]))
        ..putPlan(f, 'c1', const NodePlan(), const NodePlan(synopsis: 'a'));
      final draft = d.addDraft(f, 'Ideia');
      final sent = d.toSend(f)!;
      expect(d.toSend(f)!.id, sent.id, reason: 'o mesmo, até assentar');
      final mid = d.textOf(f, 'c1')!;
      expect(mid.base.single.text, 'dois');
      d
        ..putText(f, 'c1', edit(mid.base, [(0, 'três')]))
        ..putText(f, draft, edit(d.textOf(f, draft)!.base, [(0, 'torre')]))
        ..settle(f, const [Conflict(ConflictKind.beat, 'Um', 'x')]);
      final next = Pending(root).toSend(f)!;
      expect(next.id, isNot(sent.id));
      expect(next.drafts, isEmpty);
      expect({for (final t in next.texts) t.id}, {'c1', draft});
      expect(next.plans, isEmpty);
      expect(Pending(root).lostOf(f).single.text, 'x');
    });

    test('Dado um arquivo ilegível, então ele fica de lado, e nada se escreve '
        'por cima', () {
      File('$root/escrito/$f.json')
        ..createSync(recursive: true)
        ..writeAsStringSync('{"agora": 3');
      final d = Pending(root)..addDraft(f, 'x');
      expect(d.draftsOf(f), hasLength(1));
      final names = [
        for (final e in Directory('$root/escrito').listSync()) nameOf(e.path),
      ];
      expect(names.where((n) => n.contains('ilegivel')), hasLength(1));
    });
  });

  group('a troca cortada', () {
    final id = Identity.create();
    late Joiner desk;
    late SyncServer server;
    late FakePhone phone;
    late Library library;
    late PhoneSync sync;
    late String folder;

    Future<SyncServer> serve([int port = 0, List<String> can = abilities]) =>
        SyncServer.start(
          can: can,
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

    BookNode here() => library.open(library.dirOf(folder)!)!.findAny('c1')!;
    String synopsis() => library.pending.planOf(folder, here()).synopsis;
    void write(String text) {
      final before = library.pending.planOf(folder, here());
      library.pending.putPlan(
        folder,
        'c1',
        before,
        before.copyWith(
          synopsis: text,
          beats: [...before.beats, (id: 'n$text', text: text, done: false)],
        ),
      );
    }

    setUp(() async {
      final dir = '${tempRoot()}/Terra.psitobook';
      writeSmallBook(dir);
      desk = Joiner(dir);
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
      folder = nameOf(library.books.single.dir);
    });
    tearDown(() => server.close());

    void allArrived({int times = 1}) {
      final there = readBook(desk.dir).findAny('c1')!;
      expect(there.synopsis, 'nova');
      expect(there.beats.where((b) => b.text == 'nova'), hasLength(1));
      expect(here().synopsis, 'nova');
      expect(library.pending.hasUnsent(folder), isFalse);
      expect(desk.applied, times);
    }

    test('Dado o computador perto, então a mudança vai, a cópia nova vem, e o '
        'diário se esvazia', () async {
      write('nova');
      expect(sync.hasUnsent, isTrue);
      await sync.sync();
      expect(sync.error, isNull);
      allArrived();
      expect(phone.scheduled, isTrue);
    });

    test('Dado um computador de antes, então o capítulo novo espera aqui, a '
        'cópia vem mesmo assim, e com o Quill atualizado ele vai', () async {
      await server.close();
      server = await serve(server.port, ['espera']);
      restart();
      final id = library.pending.addChapter(
        folder,
        'A corda',
        after: 'c1',
        paras: [p('Ana puxou.')],
      );
      final there = readBook(desk.dir);
      there.findAny('c2')!.title = 'O poço seco';
      writeBook(desk.dir, there);
      await sync.sync();
      expect(sync.error, SyncError.version);
      expect(desk.seen, isEmpty);
      final copy = library.open(library.dirOf(folder)!)!;
      expect(copy.findAny('c2')!.title, 'O poço seco');
      expect(library.pending.over(folder, copy).find(id), isNotNull);

      await server.close();
      server = await serve(server.port);
      await sync.sync();
      expect(sync.error, isNull);
      expect(desk.applied, 1);
      expect(library.pending.hasUnsent(folder), isFalse);
    });

    test('Dada a queda depois de juntar e antes da resposta, então o mesmo '
        'pacote volta, até depois de reiniciar, e nada se duplica', () async {
      write('nova');
      desk.cut = () async => server.close();
      await sync.sync();
      expect(sync.error, isNotNull);
      expect(synopsis(), 'nova');
      desk.cut = null;
      server = await serve(server.port);
      restart();
      expect(synopsis(), 'nova');
      await sync.sync();
      expect(sync.error, isNull);
      expect(desk.seen.toSet(), hasLength(1));
      allArrived();
    });

    test(
      'Dada a queda depois da resposta e antes da cópia nova, então idem',
      () async {
        write('nova');
        // O livro fica ilegível para quem o busca, só desta vez.
        final book = File('${desk.dir}/livro.json');
        late List<int> good;
        desk.cut = () async {
          good = book.readAsBytesSync();
          book.writeAsStringSync('{');
        };
        await sync.sync();
        expect(sync.error, isNotNull);
        expect(library.pending.hasUnsent(folder), isTrue);
        desk.cut = null;
        book.writeAsBytesSync(good);
        restart();
        await sync.sync();
        expect(sync.error, isNull);
        allArrived();
      },
    );

    test(
      'Dado o computador fora, ou que não pode agora, então tudo espera',
      () async {
        write('nova');
        desk.can = false;
        await sync.sync();
        expect(sync.error, SyncError.busy);
        final port = server.port;
        await server.close();
        await sync.sync();
        expect(sync.error, SyncError.unreachable);
        expect(synopsis(), 'nova');
        desk.can = true;
        server = await serve(port);
        await sync.sync();
        allArrived();
      },
    );

    test('Dada a sinopse mudada nos dois, então fica a de lá, e a daqui volta '
        'na lista, também depois de reiniciar', () async {
      write('nova');
      final b = readBook(desk.dir);
      b.findAny('c1')!.synopsis = 'a do computador';
      writeBook(desk.dir, b);
      await sync.sync();
      expect(here().synopsis, 'a do computador');
      restart();
      expect(library.pending.lostOf(folder).single.text, 'nova');
      expect(here().beats.map((b) => b.text), contains('nova'));
    });

    test('Dado um campo aberto, então o pacote não se congela, e no fundo nada '
        'acontece; fechado, vai', () async {
      write('nova');
      library.writerOpened();
      await sync.syncInBackground();
      await sync.sync();
      expect(desk.seen, isEmpty);
      library.writerClosed();
      await sync.syncInBackground();
      allArrived();
      sync.setBackground(false);
      expect(phone.scheduled, isFalse);
      restart();
      expect(sync.computer!.background, isFalse);
    });

    test('Dado o telefone que esquece o computador e pareia de novo, então o '
        'que se escreveu vai', () async {
      write('nova');
      sync.forget();
      expect(phone.scheduled, isFalse);
      expect(library.isLinked(folder), isFalse);
      await sync.pair(
        PairingLink(
          hosts: const ['127.0.0.1'],
          port: server.port,
          fingerprint: id.fingerprint,
          secret: server.offer(const Duration(minutes: 2)),
        ),
      );
      expect(sync.error, isNull);
      allArrived();
    });
  });

  group('o campo', () {
    TextEditingValue at(String t, int o) => TextEditingValue(
      text: t,
      selection: TextSelection.collapsed(offset: o),
    );
    List<(int, String)> marks(RunsController c) => [
      for (final r in c.runs) (r.flags, r.text),
    ];

    test('Dado um trecho em itálico, quando se escreve no meio e se apaga, '
        'então as marcas acompanham', () {
      final c = RunsController([
        const ParaRun('ab'),
        const ParaRun('cd', italic: true),
      ], offset: 3);
      addTearDown(c.dispose);
      final m = c.text[0];
      c.value = at('${m}abcXd', 5);
      expect(marks(c), [(0, 'ab'), (2, 'cXd')]);
      c.value = at('${m}aXd', 2);
      expect(marks(c), [(0, 'a'), (2, 'Xd')]);
      c.toggle(ParaRun.boldFlag);
      c.value = at('${m}a1Xd', 3);
      expect(marks(c), [(0, 'a'), (1, '1'), (2, 'Xd')]);
      c.selection = const TextSelection(baseOffset: 1, extentOffset: 5);
      c.toggle(ParaRun.italicFlag);
      expect(marks(c), [(2, 'a'), (3, '1'), (2, 'Xd')]);
    });

    test(
      'Dado o Enter e um colar de várias linhas, então o texto se parte',
      () {
        final c = RunsController([const ParaRun('abcd', bold: true)]);
        addTearDown(c.dispose);
        final got = <List<String>>[];
        c.onNewLine = (parts, _) =>
            got.add([for (final x in parts) x.map((r) => r.text).join()]);
        c.value = at('${c.text[0]}ab\ncd', 4);
        expect(got.single, ['ab', 'cd']);
      },
    );

    test('Dado o apagar no começo, então pede para juntar; sem ter com quem, o '
        'texto fica', () {
      final c = RunsController([const ParaRun('ab')], offset: 0);
      addTearDown(c.dispose);
      var asked = 0;
      c.onStartDeleted = () {
        asked++;
        return false;
      };
      c.value = at('ab', 0);
      expect(asked, 1);
      expect(marks(c), [(0, 'ab')]);
      expect(c.selection.baseOffset, 1);
    });

    test('Dadas mil mudanças sorteadas, então o texto e as marcas têm sempre o '
        'mesmo tamanho', () {
      final r = Random(7);
      final c = RunsController([const ParaRun('começo 😀')]);
      addTearDown(c.dispose);
      for (var i = 0; i < 1000; i++) {
        final t = c.text, a = 1 + r.nextInt(t.length);
        final z = a + r.nextInt(t.length - a + 1);
        final add = ['', 'x', 'aa', ' '][r.nextInt(4)];
        final now = t.replaceRange(a, z, add);
        c.value = at(now, a + add.length);
        if (r.nextInt(5) == 0) c.toggle(1 << r.nextInt(4));
        expect(c.runs.map((x) => x.text).join(), now.substring(1));
      }
    });
  });

  test('Dado um texto mudado por cima da cópia, então o resto se lê como veio, '
      'com as notas e os links', () {
    final xml = contentXml(
      '<text:p/>'
      '<text:p>Um <text:note><text:note-citation>1</text:note-citation>'
      '<text:note-body><text:p>Nota.</text:p></text:note-body></text:note></text:p>'
      '<table:table><table:table-row><table:table-cell><text:p>A</text:p>'
      '<text:p>B</text:p></table:table-cell></table:table-row></table:table>'
      '<text:p>Dois</text:p>',
    );
    final file = parseParagraphs(xml).paras, text = parseChapterText(xml);
    expect([for (final b in text.blocks) b.source], [1, 2, 2, 3]);
    final out = overlayText(text, file, [
      ...file.take(3),
      p('Três'),
      p('Quatro'),
    ]);
    expect(
      [for (final b in out.blocks) b.text],
      ['Um ', 'A', 'B', 'Três', 'Quatro'],
    );
    expect(out.blocks.first.runs.last.note, 0);
  });

  group('as telas', () {
    /// O livro na estante, como se tivesse vindo do computador pareado.
    Future<(Library, String)> open(WidgetTester tester) async {
      final phone = FakePhone(tempRoot());
      const folder = 'Terra.psitobook';
      writeSmallBook('${phone.root}/livros/$folder');
      final library = await pumpBolso(
        tester,
        phone,
        sync: (l) {
          final s = PhoneSync(phone, l, phone.root);
          return s
            ..computer = (Computer(
              key: 'k',
              fingerprint: List.filled(32, 1),
              hosts: const [],
              port: 1,
            )..books['l1'] = folder);
        },
      );
      await tester.tap(find.text('Terra de Poeira'));
      await tester.pumpAndSettle();
      return (library, folder);
    }

    Finder para(String t) => find.byWidgetPredicate(
      (w) =>
          w is RichText && w.text.toPlainText(includePlaceholders: false) == t,
    );
    Finder field() => find.byKey(const Key('campo'));
    TextEditingController ctl(WidgetTester t) =>
        t.widget<TextField>(field()).controller!;

    testWidgets('Dado um capítulo do computador, quando escrevo, então a '
        'leitura mostra o novo, e o diário o guarda', (tester) async {
      final (library, folder) = await open(tester);
      await tapAndRead(tester, find.text('O poço').last);
      await tester.tap(para('Parágrafo 1 do poço.'));
      await tester.pumpAndSettle();
      final m = ctl(tester).text[0];
      // Muda, divide com o Enter e escreve no novo.
      await tester.enterText(field(), '${m}Ana desceu.');
      await tester.enterText(field(), '${m}Ana desceu.\n');
      await tester.pumpAndSettle();
      // O teclado continua, agora no parágrafo novo.
      expect(tester.testTextInput.isVisible, isTrue);
      expect(tester.testTextInput.editingState!['text'], m);
      expect(tester.widget<TextField>(field()).focusNode!.hasFocus, isTrue);
      await tester.tap(find.byTooltip('Itálico'));
      await tester.pump();
      await tester.enterText(field(), '${ctl(tester).text}Escuro.');
      await tester.pump(const Duration(milliseconds: 500));
      final now = library.pending.textOf(folder, 'c2')!;
      expect(now.paras, hasLength(201));
      expect(now.now[1].origin, 1);
      expect(now.now[2].origin, isNull);
      expect(now.paras[2].runs.single.italic, isTrue);
      await tester.tap(find.byTooltip('Fechar o teclado'));
      await waitReading(tester);
      expect(para('Ana desceu.'), findsOneWidget);
      expect(para('Escuro.'), findsOneWidget);
      expect(para('Parágrafo 2 do poço.'), findsOneWidget);
      // Desistir volta ao que veio.
      await tester.tap(find.byTooltip('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Desistir das mudanças'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Desistir das mudanças').last);
      await waitReading(tester);
      expect(para('Parágrafo 1 do poço.'), findsOneWidget);
      expect(library.pending.hasUnsent(folder), isFalse);
    });

    testWidgets('Dado o que se escreveu, dividiu, juntou e mudou de estilo, '
        'então desfazer volta tudo, e refazer traz tudo', (tester) async {
      final (library, folder) = await open(tester);
      await tapAndRead(tester, find.text('O poço').last);
      final undo = find.byTooltip('Desfazer'), redo = find.byTooltip('Refazer');
      bool can(Finder f) =>
          f.evaluate().isNotEmpty &&
          tester
                  .widget<IconButton>(
                    find
                        .ancestor(of: f, matching: find.byType(IconButton))
                        .first,
                  )
                  .onPressed !=
              null;
      await tester.tap(para('Parágrafo 1 do poço.'));
      await tester.pumpAndSettle();
      final m = ctl(tester).text[0];
      Future<void> write(String t) async {
        await tester.enterText(field(), '$m$t');
        await tester.pump();
      }

      // Duas frases são dois passos; o Enter, o estilo e o juntar, um cada.
      await write('Ana desceu. ');
      await write('Ana desceu. Olhou');
      await write('Ana desceu. Olhou\n');
      await write('Teo.');
      ctl(tester).selection = const TextSelection(
        baseOffset: 1,
        extentOffset: 5,
      );
      await tester.tap(find.byTooltip('Negrito'));
      await tester.pump();
      await tester.tap(find.byTooltip('Estilo'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Título 2').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Título 2').last);
      await tester.pumpAndSettle();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'Teo.',
          selection: TextSelection.collapsed(offset: 0),
        ),
      );
      await tester.pumpAndSettle();
      expect(ctl(tester).text, '${m}Ana desceu. OlhouTeo.');
      await tester.pump(const Duration(milliseconds: 500));
      final last = library.pending.textOf(folder, 'c2')!.paras;
      expect(last, hasLength(200));
      expect(last[1].runs.last.bold, isTrue);

      final seen = <String>[];
      while (can(find.byIcon(Icons.undo))) {
        await tester.tap(undo);
        await tester.pumpAndSettle();
        seen.add(ctl(tester).text.substring(1));
        expect(tester.testTextInput.isVisible, isTrue);
      }
      expect(seen, [
        'Teo.',
        'Teo.',
        'Teo.',
        '',
        'Ana desceu. Olhou',
        'Ana desceu. ',
        'Parágrafo 1 do poço.',
      ]);
      // Desfeito tudo, não há o que mandar ao computador.
      await tester.pump(const Duration(milliseconds: 500));
      expect(library.pending.hasUnsent(folder), isFalse);

      while (can(find.byIcon(Icons.redo))) {
        await tester.tap(redo);
        await tester.pumpAndSettle();
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(library.pending.textOf(folder, 'c2')!.paras, last);

      // Escrever de novo esquece o que se desfez.
      await tester.tap(undo);
      await tester.pumpAndSettle();
      expect(can(find.byIcon(Icons.redo)), isTrue);
      await write('Outro.');
      expect(can(find.byIcon(Icons.redo)), isFalse);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('Dado o que se mudou longe da tela, então desfazer leva até '
        'lá', (tester) async {
      await open(tester);
      await tapAndRead(tester, find.text('O poço').last);
      await tester.tap(para('Parágrafo 1 do poço.'));
      await tester.pumpAndSettle();
      await tester.enterText(field(), '${ctl(tester).text[0]}Mudou.');
      await tester.pump(const Duration(seconds: 2));
      await tester.tap(find.byTooltip('Fechar o teclado'));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const Key('leitura')),
        const Offset(0, -4000),
      );
      await tester.pumpAndSettle();
      expect(para('Mudou.'), findsNothing);
      // O que se desfaz continua com o teclado fechado e aberto de novo. O
      // primeiro toque traz as barras; o segundo escreve.
      final far = find
          .byWidgetPredicate(
            (w) =>
                w is RichText && w.text.toPlainText().startsWith('Parágrafo'),
          )
          .hitTestable()
          .at(3);
      await tester.tap(far);
      await tester.pumpAndSettle();
      expect(field(), findsNothing);
      await tester.tap(far);
      await tester.pumpAndSettle();
      expect(field(), findsOneWidget);
      await tester.tap(find.byTooltip('Desfazer'));
      await tester.pumpAndSettle();
      expect(field().hitTestable(), findsOneWidget);
      expect(ctl(tester).text, endsWith('Parágrafo 1 do poço.'));
    });

    testWidgets('Dado o apagar no começo, então o parágrafo junta com o de '
        'cima, e um travado não muda', (tester) async {
      final (library, folder) = await open(tester);
      await tapAndRead(tester, find.text('O poço').last);
      await tester.tap(para('Parágrafo 1 do poço.'));
      await tester.pumpAndSettle();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'Parágrafo 1 do poço.',
          selection: TextSelection.collapsed(offset: 0),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        ctl(tester).text,
        endsWith('Parágrafo 0 do poço.Parágrafo 1 do poço.'),
      );
      await tester.tap(find.byTooltip('Fechar o teclado'));
      await waitReading(tester);
      expect(library.pending.textOf(folder, 'c2')!.paras, hasLength(199));
      await tester.tap(find.byType(BackButton).last);
      await tester.pumpAndSettle();
      await tapAndRead(tester, find.text('A poeira').last);
      expect(find.byIcon(Icons.lock_outline), findsNothing);
      await tester.tap(para('A poeira').first);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.lock_outline), findsNWidgets(3));
      // Um travado diz por quê.
      await tester.tapAt(
        tester.getTopRight(find.byIcon(Icons.lock_outline).first) -
            const Offset(80, -8),
      );
      await tester.pump();
      expect(find.textContaining('só se muda no computador'), findsOneWidget);
    });

    testWidgets('Dado o que já foi ao computador, quando volto a escrever, '
        'então a mudança parte do que foi, e o desfazer continua', (
      tester,
    ) async {
      final (library, folder) = await open(tester);
      await tapAndRead(tester, find.text('O poço').last);
      await tester.tap(para('Parágrafo 1 do poço.'));
      await tester.pumpAndSettle();
      await tester.enterText(field(), '${ctl(tester).text[0]}Ana.');
      await tester.tap(find.byTooltip('Fechar o teclado'));
      await tester.pumpAndSettle();
      expect(library.live, isNull);
      expect(library.pending.toSend(folder), isNotNull);

      await tester.tap(para('Parágrafo 2 do poço.'));
      await tester.pumpAndSettle();
      expect(library.live, isNotNull);
      await tester.enterText(field(), '${ctl(tester).text[0]}Teo.');
      await tester.pump(const Duration(seconds: 2));
      final next = library.pending.textOf(folder, 'c2')!;
      expect(next.base[1].text, 'Ana.');
      expect(next.base[2].text, 'Parágrafo 2 do poço.');
      expect(next.now[2].origin, 2);

      await tester.tap(find.byTooltip('Desfazer'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Desfazer'));
      await tester.pumpAndSettle();
      expect(ctl(tester).text, endsWith('Parágrafo 1 do poço.'));
      await tester.pump(const Duration(seconds: 2));
      final back = library.pending.textOf(folder, 'c2')!;
      expect(back.base[1].text, 'Ana.');
      expect(back.paras[1].text, 'Parágrafo 1 do poço.');
    });

    testWidgets('Dado um capítulo que muda no computador enquanto escrevo, '
        'então o meu texto fica, e a mudança aparece ao parar', (tester) async {
      final (library, folder) = await open(tester);
      await tapAndRead(tester, find.text('O poço').last);
      await tester.tap(para('Parágrafo 1 do poço.'));
      await tester.pumpAndSettle();
      final from = library.newIncoming();
      Directory('$from/capitulos').createSync(recursive: true);
      writeOdtStub('$from/capitulos/002-o-poco.odt', [
        for (var i = 0; i < 200; i++)
          i == 3 ? 'De lá.' : 'Parágrafo $i do poço.',
      ]);
      library.patch(from, folder, [
        'livro.json',
        'capitulos/001-a-poeira.odt',
        'capitulos/002-o-poco.odt',
      ]);
      await waitReading(tester);
      expect(field(), findsOneWidget);
      expect(para('De lá.'), findsNothing);
      await tester.tap(find.byTooltip('Fechar o teclado'));
      await waitReading(tester);
      expect(para('De lá.'), findsOneWidget);
      expect(library.pending.hasUnsent(folder), isFalse);
    });

    testWidgets('Dado o dedo que rola, então as barras somem para a frente e '
        'voltam para trás, e um tremor não as mexe', (tester) async {
      await open(tester);
      await tapAndRead(tester, find.text('O poço').last);
      bool shown() =>
          tester.widget<SlidingBar>(find.byType(SlidingBar).first).shown.value;
      final list = find.byKey(const Key('leitura'));
      Future<void> drag(List<double> steps) async {
        final g = await tester.startGesture(tester.getCenter(list));
        for (final dy in steps) {
          await g.moveBy(Offset(0, dy));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pump(const Duration(milliseconds: 200));
        await g.up();
        await tester.pumpAndSettle();
      }

      expect(shown(), isTrue);
      await drag([-30, -40, -40, 0.4]);
      expect(shown(), isFalse);
      await drag([-30, 5, -30]);
      expect(shown(), isFalse);
      // Com elas escondidas, o toque só as traz.
      await tester.tapAt(tester.getCenter(list));
      await tester.pumpAndSettle();
      expect((shown(), field().evaluate().length), (true, 0));
      await drag([-30, -40]);
      await drag([30, 40]);
      expect(shown(), isTrue);
    });

    testWidgets('Dado o voltar do Android, então ele para de escrever antes de '
        'sair; e o teclado que some também para', (tester) async {
      await open(tester);
      await tapAndRead(tester, find.text('O poço').last);
      addTearDown(tester.view.reset);
      await tester.tap(para('Parágrafo 1 do poço.'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(field(), findsNothing);
      expect(para('Parágrafo 1 do poço.'), findsOneWidget);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.tap(para('Parágrafo 1 do poço.'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 600);
      await tester.pumpAndSettle();
      // Um pisco, na troca de campo, não fecha.
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pump(const Duration(milliseconds: 100));
      tester.view.viewInsets = const FakeViewPadding(bottom: 600);
      await tester.pump(const Duration(seconds: 1));
      expect(field(), findsOneWidget);
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(field(), findsNothing);
    });

    testWidgets(
      'Dado um capítulo sem texto, então a lista diz isso, e um botão '
      'começa a escrever',
      (tester) async {
        final phone = FakePhone(tempRoot());
        const folder = 'Terra.psitobook';
        final home = '${phone.root}/livros/$folder';
        final book = writeSmallBook(home);
        writeOdtStub('$home/capitulos/002-o-poco.odt', ['']);
        book.findAny('c2')!.words = 0;
        writeBook(home, book);
        final library = await pumpBolso(
          tester,
          phone,
          sync: (l) => PhoneSync(phone, l, phone.root)
            ..computer = (Computer(
              key: 'k',
              fingerprint: List.filled(32, 1),
              hosts: const [],
              port: 1,
            )..books['l1'] = folder),
        );
        await tester.tap(find.text('Terra de Poeira'));
        await tester.pumpAndSettle();
        expect(find.text('Ainda sem texto.'), findsOneWidget);
        expect(find.textContaining('1 palavra'), findsNothing);
        await tester.tap(find.text('O poço').last);
        for (
          var i = 0;
          i < 50 && find.text('Escrever').evaluate().isEmpty;
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 20));
        }
        await tester.pumpAndSettle();
        await tester.tap(find.text('Escrever'));
        await tester.pumpAndSettle();
        await tester.enterText(field(), '${ctl(tester).text}Um farol.');
        await tester.pump(const Duration(seconds: 2));
        expect(
          library.pending.textOf(folder, 'c2')!.paras.single.text,
          'Um farol.',
        );
      },
    );

    testWidgets('Dado o botão das aspas, então sem trecho o cursor fica no '
        'meio, e um trecho ganha uma de cada lado', (tester) async {
      await open(tester);
      await tapAndRead(tester, find.text('O poço').last);
      await tester.tap(find.text('Parágrafo 0 do poço.', findRichText: true));
      await tester.pumpAndSettle();
      final c = tester
          .widget<TextField>(find.byKey(const Key('campo')))
          .controller!;
      final was = c.text;
      c.selection = const TextSelection(baseOffset: 1, extentOffset: 10);
      await tester.pump();
      await tester.tap(find.byTooltip('Aspas'));
      await tester.pump();
      expect(c.text, was.replaceFirst('Parágrafo', '“Parágrafo”'));
      c.selection = TextSelection.collapsed(offset: c.text.length);
      await tester.pump();
      await tester.tap(find.byTooltip('Aspas'));
      await tester.pump();
      expect(c.text, endsWith('poço.“”'));
      expect(c.selection.baseOffset, c.text.length - 1);
      await tester.tap(find.byTooltip('Fechar o teclado'));
      await tester.pumpAndSettle();
    });

    testWidgets('Dado o plano, quando mudo a sinopse, o status e as batidas, '
        'então tudo vai para o diário e para a lista', (tester) async {
      final (library, folder) = await open(tester);
      await tapAndRead(tester, find.text('A poeira').last);
      await tester.tap(find.byTooltip('Plano do capítulo'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('sinopse')), 'Outra.');
      await tester.tap(find.text('Revisão').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Marcar como feita'));
      await tester.enterText(find.byKey(const Key('nova-batida')), 'O balde');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ana e Teo chegam'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Apagar a batida'));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byKey(const Key('sinopse')))).pop();
      await tester.pumpAndSettle();
      final node = library.open(library.dirOf(folder)!)!.findAny('c1')!;
      final plan = library.pending.planOf(folder, node);
      expect(plan.synopsis, 'Outra.');
      expect(plan.status, ChapterStatus.revision);
      expect(
        [for (final b in plan.beats) (b.text, b.done)],
        [('A corda', true), ('O balde', false)],
      );
      await tester.tap(find.byType(BackButton).last);
      await tester.pumpAndSettle();
      expect(find.text('1/2'), findsOneWidget);
      expect(find.textContaining('Outra.'), findsOneWidget);
    });

    testWidgets('Dado um rascunho novo, então a página abre pronta, e ele fica '
        'na lista até ir', (tester) async {
      final (library, folder) = await open(tester);
      await tester.tap(find.byTooltip('Novo rascunho'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'A torre');
      await tester.tap(find.text('Criar'));
      await waitReading(tester);
      for (var i = 0; i < 50 && field().evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pumpAndSettle();
      }
      await tester.enterText(field(), '${ctl(tester).text}Um farol.');
      await tester.tap(find.byTooltip('Fechar o teclado'));
      await waitReading(tester);
      expect(para('Um farol.'), findsOneWidget);
      await tester.tap(find.byType(BackButton).last);
      await tester.pumpAndSettle();
      expect(find.text('A torre'), findsOneWidget);
      expect(
        library.pending.draftsOf(folder).single.paras.single.text,
        'Um farol.',
      );
    });

    testWidgets('Dado o que não entrou, então o livro avisa, e a lista se '
        'dispensa', (tester) async {
      final (library, folder) = await open(tester);
      library.pending
        ..addDraft(folder, 'x')
        ..toSend(folder)
        ..settle(folder, const [
          Conflict(ConflictKind.beat, 'A poeira', 'O nó'),
        ]);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Uma mudança não entrou no livro'));
      await tester.pumpAndSettle();
      expect(find.text('O nó'), findsOneWidget);
      await tester.tap(find.text('Já vi, limpar a lista'));
      await tester.pumpAndSettle();
      expect(find.text('Uma mudança não entrou no livro'), findsNothing);
    });

    testWidgets('Dada uma cópia solta, então só se lê', (tester) async {
      final phone = FakePhone(tempRoot());
      writeSmallBook('${phone.root}/livros/Terra.psitobook');
      await pumpBolso(tester, phone);
      await tester.tap(find.text('Terra de Poeira'));
      await tester.pumpAndSettle();
      await tapAndRead(tester, find.text('O poço').last);
      await tester.tap(para('Parágrafo 1 do poço.'));
      await tester.pumpAndSettle();
      expect(field(), findsNothing);
    });
  });
}
