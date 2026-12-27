// O livro como entrada, a busca e as ideias (D-140).
import 'dart:io';

import 'package:bolso/src/finder.dart';
import 'package:bolso/src/library.dart';
import 'package:bolso/src/pages/capture_sheet.dart';
import 'package:bolso/src/pending.dart';
import 'package:bolso/src/sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_sync/packet.dart';

import '../../../test/support/odt_stub.dart';
import 'support.dart';

const folder = 'Terra.psitobook';

FindDoc doc(String id, List<String> paras, {String title = 'x'}) => (
  id: id,
  title: title,
  path: null,
  paras: paras,
  synopsis: '',
  beats: const [],
);

FindResult search(List<FindDoc> docs, String q) =>
    findIn(docs, [for (final d in docs) d.paras!], q);

void main() {
  group('a busca', () {
    test('Dado um texto com acentos, então acha sem eles, no lugar certo, e '
        'conta todos', () {
      final r = search([
        doc('a', ['Nada.', 'O Poço, o poco e o POÇO.']),
      ], 'poço');
      expect(r.total, 3);
      expect(r.hits.map((h) => h.para), [1, 1, 1]);
      expect(r.hits.map((h) => h.text.substring(h.start, h.end)), [
        'Poço',
        'poco',
        'POÇO',
      ]);
    });

    test('Dado um parágrafo longo, então o trecho corta em palavras inteiras, '
        'com o achado dentro', () {
      final long = '${'palavra ' * 40}achado ${'depois ' * 40}'.trim();
      final h = search([
        doc('a', [long]),
      ], 'achado').hits.single;
      expect(h.text.substring(h.start, h.end), 'achado');
      expect(h.text, startsWith('…palavra '));
      expect(h.text, endsWith('depois…'));
      expect(h.text.length, lessThan(150));
    });

    test('Dado uma letra que muda de tamanho em minúscula, então o lugar não '
        'se perde', () {
      final h = search([
        doc('a', ['İİİ sino']),
      ], 'sino').hits.single;
      expect(h.text.substring(h.start, h.end), 'sino');
    });

    test('Dados mais achados do que cabem, então o total é o de verdade', () {
      final r = search([
        doc('a', [for (var i = 0; i < 500; i++) 'sino']),
      ], 'sino');
      expect((r.hits.length, r.total), (maxHits, 500));
    });

    test('Dado um livro de 42 capítulos, então a primeira resposta vem em '
        'menos de um segundo', () async {
      final dir = tempRoot();
      final docs = <FindDoc>[];
      for (var c = 0; c < 42; c++) {
        final path = '$dir/$c.odt';
        writeOdtStub(path, [
          for (var i = 0; i < 60; i++)
            'Parágrafo $i ${'de um capítulo comprido como os de verdade ' * 6}',
          if (c == 41) 'A última palavra é farol.',
        ]);
        docs.add((
          id: '$c',
          title: 'Capítulo $c',
          path: path,
          paras: null,
          synopsis: '',
          beats: const [],
        ));
      }
      final watch = Stopwatch()..start();
      final finder = BookFinder(docs);
      final old = finder.find('far'), now = finder.find('farol');
      expect(await old, isNull, reason: 'a última pergunta vale');
      expect((await now)!.hits.single.doc, 41);
      expect(watch.elapsedMilliseconds, lessThan(1000));
      finder.close();
    });
  });

  group('as ideias no pacote', () {
    late Pending pending;
    setUp(() {
      final root = tempRoot();
      Directory('$root/livros/$folder').createSync(recursive: true);
      pending = (Library(FakePhone(root), root)..load()).pending;
    });
    final paras = [
      Para('Text body', const [ParaRun('Medo de água.')]),
    ];

    test('Dada uma nota, então ela vai como nota; a um computador que não as '
        'conhece, como rascunho, com o mesmo id, até depois de tentar', () {
      final id = pending.addIdea(folder, 'Teo', paras, kind: NoteKind.place);
      final first = pending.toSend(folder)!;
      expect(first.notes.single.kind, NoteKind.place);
      expect(ChangePacket.fromJson(first.toJson()).notes.single.id, id);
      final old = pending.toSend(folder, notes: false)!;
      expect(old.id, first.id);
      expect(old.notes, isEmpty);
      expect((old.drafts.single.id, old.drafts.single.title), (id, 'Teo'));
      expect(pending.textOf(folder, id)!.paras, paras);
    });

    test(
      'Dado um pacote com uma nota travada ou torta, então ele se recusa',
      () {
        for (final bad in [
          {'id': '../x', 'titulo': 't', 'tipo': 'lugar', 'texto': <Object?>[]},
          {'id': 'n', 'titulo': 't', 'tipo': 1, 'texto': <Object?>[]},
          {
            'id': 'n',
            'titulo': 't',
            'tipo': 'lugar',
            'texto': [
              {'trava': 'x', 'texto': 'y'},
            ],
          },
        ]) {
          expect(
            () => ChangePacket.fromJson({
              'pacote': 'p1',
              'rascunhos': <Object?>[],
              'textos': <Object?>[],
              'planos': <Object?>[],
              'notas': [bad],
            }),
            throwsFormatException,
          );
        }
      },
    );

    test('O título sai das primeiras palavras', () {
      expect(titleOf('  Uma torre \ne um rio'), 'Uma torre');
      expect(
        titleOf('A segunda corda é a do balde que ninguém mais usa'),
        'A segunda corda é a do balde que…',
      );
      expect(titleOf('x' * 60), '${'x' * 40}…');
    });
  });

  group('as telas', () {
    late FakePhone phone;
    setUp(() {
      phone = FakePhone(tempRoot());
      writeSmallBook('${phone.root}/livros/$folder');
    });
    PhoneSync linked(Library l) => PhoneSync(phone, l, phone.root)
      ..computer = (Computer(
        key: 'k',
        fingerprint: List.filled(32, 1),
        hosts: const [],
        port: 1,
      )..books['l1'] = folder);

    Future<void> hits(WidgetTester tester, String q) async {
      await tester.enterText(find.byKey(const Key('buscar')), q);
      for (var i = 0; i < 50; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        if (find.textContaining('resultado').evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();
    }

    testWidgets('Dado o capítulo em que parei, quando abro o app, então um '
        'toque me leva a ele, com o começo do parágrafo no cartão', (
      tester,
    ) async {
      final library = await pumpBolso(tester, phone);
      expect(find.text('Continuar em'), findsNothing);
      await tapAndRead(tester, find.text('O poço'));
      await tester.drag(
        find.byKey(const Key('leitura')),
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();
      final point = library.pointOf('${phone.root}/livros/$folder', 'c2');

      await tester.pumpWidget(const SizedBox());
      await pumpBolso(tester, phone);
      expect(find.text('Seus livros'), findsNothing);
      expect(find.text('Parágrafo $point do poço.'), findsOneWidget);
      await tapAndRead(tester, find.text('Continuar em'));
      expect(
        find.text('Parágrafo $point do poço.', findRichText: true),
        findsOneWidget,
      );
      await toShelf(tester);
      await toShelf(tester);
      expect(find.text('Seus livros'), findsOneWidget);
    });

    testWidgets('Dados dois livros, então o app abre no último; sem nenhum '
        'aberto, na estante', (tester) async {
      writeSmallBook('${phone.root}/livros/B.psitobook', title: 'Silício');
      await pumpBolso(tester, phone);
      expect(find.text('Seus livros'), findsOneWidget);
      await tester.tap(find.text('Silício'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await pumpBolso(tester, phone);
      expect(find.text('Silício'), findsOneWidget);
      expect(find.text('Seus livros'), findsNothing);
    });

    testWidgets('Dada uma ideia, quando a guardo, então ela fica nos '
        'rascunhos, com o título das primeiras palavras, em dois toques', (
      tester,
    ) async {
      final library = await pumpBolso(tester, phone, sync: linked);
      await tester.tap(find.byTooltip('Anotar uma ideia'));
      await tester.pumpAndSettle();
      // O campo já está pronto para escrever.
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.enterText(
        find.byKey(const Key('ideia')),
        'Uma torre.\n\nE um rio.',
      );
      await tester.pump();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('Guardada nos rascunhos'), findsOneWidget);
      final d = library.pending.draftsOf(folder).single;
      expect(d.title, 'Uma torre.');
      expect([for (final p in d.paras) p.text], ['Uma torre.', 'E um rio.']);
      expect(library.jot, isEmpty);
      await tester.tap(find.text('Abrir'));
      await waitReading(tester);
      expect(find.text('E um rio.', findRichText: true), findsOneWidget);
    });

    testWidgets('Dada uma ideia guardada, então o aviso some sozinho, sem '
        'tapar a busca', (tester) async {
      await pumpBolso(tester, phone, sync: linked);
      await tester.tap(find.byTooltip('Anotar uma ideia'));
      await tester.pumpAndSettle();
      // O campo já está pronto para escrever.
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.enterText(
        find.byKey(const Key('ideia')),
        'Uma torre.\n\nE um rio.',
      );
      await tester.pump();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('Guardada nos rascunhos'), findsOneWidget);
      // O aviso some sozinho: senão ficaria por cima da busca.
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.text('Guardada nos rascunhos'), findsNothing);
    });

    testWidgets('Dada uma ideia não guardada, quando fecho a folha, então ela '
        'volta, até depois de reabrir o app; a nota e a batida vão ao lugar '
        'delas', (tester) async {
      var library = await pumpBolso(tester, phone, sync: linked);
      Future<void> sheet() async {
        await tester.tap(find.byTooltip('Anotar uma ideia'));
        await tester.pumpAndSettle();
      }

      await sheet();
      expect(find.text('Batida'), findsNothing, reason: 'sem capítulo lido');
      await tester.enterText(find.byKey(const Key('ideia')), 'Medo de água');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      library = await pumpBolso(tester, phone, sync: linked);
      await sheet();
      expect(find.text('Medo de água'), findsOneWidget);
      await tester.tap(find.text('Nota'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lugares'));
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(library.pending.notesOf(folder).single.kind, NoteKind.place);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Notas'));
      await tester.pumpAndSettle();
      await tapAndRead(tester, find.text('Medo de água'));
      await toShelf(tester);

      await tester.tap(find.text('Livro'));
      await tester.pumpAndSettle();
      await tapAndRead(tester, find.text('A poeira'));
      await toShelf(tester);
      await sheet();
      await tester.enterText(find.byKey(const Key('ideia')), 'O nó\nse solta');
      await tester.tap(find.text('Batida'));
      await tester.pumpAndSettle();
      expect(find.text('Entra no plano de A poeira.'), findsOneWidget);
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      final node = library.open('${phone.root}/livros/$folder')!.find('c1')!.$1;
      expect(
        library.pending.planOf(folder, node).beats.last.text,
        'O nó se solta',
      );
    });

    testWidgets('Dado o widget da tela de início, então a folha abre por cima '
        'do que está na tela; sem livro do computador, o app explica', (
      tester,
    ) async {
      await pumpBolso(tester, phone, sync: linked);
      await tapAndRead(tester, find.text('A poeira'));
      phone.sendLink(captureLink);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ideia')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('leitura')), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await pumpBolso(tester, phone);
      expect(find.byTooltip('Anotar uma ideia'), findsNothing);
      phone.sendLink(captureLink);
      await tester.pumpAndSettle();
      expect(find.textContaining('traga um livro'), findsOneWidget);
    });

    testWidgets('Dada uma palavra, quando a busco, então vejo onde ela está, e '
        'tocar abre o capítulo no parágrafo', (tester) async {
      await pumpBolso(tester, phone);
      await tester.tap(find.text('Buscar'));
      await tester.pumpAndSettle();
      await hits(tester, 'paragrafo 150 do');
      expect(find.text('1 resultado'), findsOneWidget);
      await tapAndRead(tester, find.text('O poço'));
      expect(
        find.text('Parágrafo 150 do poço.', findRichText: true).hitTestable(),
        findsOneWidget,
      );
      await toShelf(tester);
      await hits(tester, 'ana');
      // A sinopse, a batida e o texto.
      expect(find.text('A poeira · Sinopse'), findsOneWidget);
      await tester.tap(find.text('A poeira · Batida'));
      await tester.pumpAndSettle();
      expect(find.text('Ana e Teo chegam'), findsWidgets);
    });

    testWidgets('Dado o que escrevi e ainda não foi, então a busca o acha', (
      tester,
    ) async {
      final library = await pumpBolso(tester, phone, sync: linked);
      library.pending.addIdea(folder, 'Farol', [
        Para('Text body', const [ParaRun('A luz gira.')]),
      ]);
      await tester.tap(find.text('Buscar'));
      await tester.pumpAndSettle();
      await hits(tester, 'luz');
      await tapAndRead(tester, find.text('Farol'));
      expect(find.text('A luz gira.', findRichText: true), findsOneWidget);
    });

    testWidgets('As telas novas passam nas diretrizes, no claro e no escuro', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      for (final b in Brightness.values) {
        tester.platformDispatcher.platformBrightnessTestValue = b;
        await tester.pumpWidget(const SizedBox());
        await pumpBolso(tester, phone, sync: linked);
        Future<void> check() async {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }

        await tester.tap(find.text('Buscar'));
        await tester.pumpAndSettle();
        await hits(tester, 'ana');
        await check();
        await tester.tap(find.text('Fechar'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Notas'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Anotar uma ideia'));
        await tester.pumpAndSettle();
        await check();
      }
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
      handle.dispose();
    });
  });
}
