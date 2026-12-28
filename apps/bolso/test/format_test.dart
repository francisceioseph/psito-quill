// O painel Formatar, a cena nova e os capítulos escritos no telefone (D-147).
import 'dart:convert';

import 'package:bolso/src/library.dart';
import 'package:bolso/src/pending.dart';
import 'package:bolso/src/sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_sync/packet.dart';

import '../../../test/support/odt_stub.dart';
import 'support.dart';

const folder = 'Terra.psitobook';

void main() {
  late Library library;
  late String home;

  Future<void> openBook(WidgetTester tester, {String? body}) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final phone = FakePhone(tempRoot());
    home = '${phone.root}/livros/$folder';
    writeSmallBook(home);
    if (body != null) {
      writeOdtWithContent('$home/capitulos/002-o-poco.odt', contentXml(body));
    }
    await pumpBolso(
      tester,
      phone,
      sync: (l) => PhoneSync(phone, library = l, phone.root)
        ..computer = (Computer(
          key: 'k',
          fingerprint: List.filled(32, 1),
          hosts: const [],
          port: 1,
        )..books['l1'] = folder),
    );
    await tester.tap(find.text('Terra de Poeira'));
    await tester.pumpAndSettle();
  }

  Finder para(String t) => find.byWidgetPredicate(
    (w) => w is RichText && w.text.toPlainText().endsWith(t),
  );
  final field = writing;
  Offset letter(WidgetTester tester, String t, int i) {
    final p = tester.renderObject<RenderParagraph>(para(t));
    final at = p.text.toPlainText().length - t.length + i;
    final b = p
        .getBoxesForSelection(
          TextSelection(baseOffset: at, extentOffset: at + 1),
        )
        .first
        .toRect();
    return p.localToGlobal(b.centerLeft + const Offset(1, 0));
  }

  /// Abre o capítulo e o campo no parágrafo [t], com o teclado na tela.
  Future<void> write(WidgetTester tester, String t) async {
    await tapAndRead(tester, find.text('O poço').last);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.tapAt(letter(tester, t, 5));
    await tester.pumpAndSettle();
    expect(field, findsOneWidget);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
  }

  /// Abre um painel; o teclado do sistema desce aos poucos, como no Android.
  Future<void> panel(WidgetTester tester, String name) async {
    await tester.tap(find.byTooltip(name));
    await tester.pump();
    for (final left in [300.0, 220.0, 90.0, 12.0, 0.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: left);
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));
  }

  List<Para> paras([String id = 'c2']) =>
      library.pending.textOf(folder, id)?.paras ?? const [];
  Book book() => library.pending.over(folder, library.open(home)!);

  testWidgets('Dado o teclado que desce para o painel, quando escolho o '
      'estilo, então ele muda, e a escrita continua', (tester) async {
    await openBook(tester);
    await write(tester, 'Parágrafo 1 do poço.');
    await panel(tester, 'Estilo');
    expect(field, findsOneWidget);
    double size() =>
        (tester.renderObject<RenderParagraph>(para('Parágrafo 1 do poço.')).text
                as TextSpan)
            .style!
            .fontSize!;
    final body = size();
    await pick(tester, 'Título 2');
    // O livro ainda não tem esse estilo, e mesmo assim se vê a mudança.
    expect(size(), greaterThan(body));
    expect(paras()[1].style, 'Heading 2');
    expect(paras()[1].align, ParaAlign.style);
    expect(paras()[2].style, isNot('Heading 2'));

    await tester.tap(find.byTooltip('Centralizar'));
    await tester.pump(const Duration(seconds: 1));
    expect(paras()[1].align, ParaAlign.center);

    // O voltar tira o painel; o outro voltar encerra a escrita.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('formatar')), findsNothing);
    expect(field, findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(field, findsNothing);
    expect(para('Parágrafo 1 do poço.'), findsOneWidget);
  });

  testWidgets('Dada uma palavra marcada, então o sublinhado e o riscado são '
      'só dela, e o teclado que sobe tira o painel', (tester) async {
    await openBook(tester);
    await write(tester, 'Parágrafo 1 do poço.');
    final at = penText(tester).indexOf('do');
    await penSelect(tester, at, at + 2);
    await panel(tester, 'Estilo');
    await tester.tap(find.byTooltip('Sublinhado'));
    await tester.tap(find.byTooltip('Riscado'));
    await tester.pump(const Duration(seconds: 1));
    expect(
      [for (final r in paras()[1].runs) (r.text, r.underline, r.strike)],
      [
        ('Parágrafo 1 ', false, false),
        ('do', true, true),
        (' poço.', false, false),
      ],
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('formatar')), findsNothing);
    expect(field, findsOneWidget);
  });

  testWidgets('Dado um parágrafo todo marcado no computador, quando desligo as '
      'marcas, então elas somem da tela na hora, e continuam fora ao voltar', (
    tester,
  ) async {
    await openBook(
      tester,
      body:
          '<text:p text:style-name="P9">Todo marcado.</text:p>'
          '<text:p text:style-name="Text_20_body">Só <text:span '
          'text:style-name="K">isto</text:span> aqui.</text:p>',
    );

    /// As marcas que se veem em cada trecho de [t].
    List<(String, bool, bool, bool, bool)> seen(String t) {
      final out = <(String, bool, bool, bool, bool)>[];
      tester.renderObject<RenderParagraph>(para(t)).text.visitChildren((s) {
        if (s is TextSpan && (s.text ?? '').trim().isNotEmpty) {
          final k = s.style, d = k?.decoration;
          out.add((
            s.text!,
            k?.fontWeight == FontWeight.bold,
            k?.fontStyle == FontStyle.italic,
            d?.contains(TextDecoration.underline) ?? false,
            d?.contains(TextDecoration.lineThrough) ?? false,
          ));
        }
        return true;
      });
      return out;
    }

    await write(tester, 'Todo marcado.');
    expect(seen('Todo marcado.'), [('Todo marcado.', true, true, true, true)]);
    await panel(tester, 'Estilo');
    editorOf(tester).selectAll();
    await tester.pump();
    for (final mark in ['Negrito', 'Itálico', 'Sublinhado', 'Riscado']) {
      // Na seleção toda, a primeira vez liga, e a segunda desliga.
      await tester.tap(find.byTooltip(mark).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(mark).last);
      await tester.pumpAndSettle();
    }
    const plain = [
      ('Todo marcado.', false, false, false, false),
      ('Só isto aqui.', false, false, false, false),
    ];
    expect([...seen('Todo marcado.'), ...seen('Só isto aqui.')], plain);
    editorOf(tester).close();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tapAndRead(tester, find.text('O poço').last);
    expect([...seen('Todo marcado.'), ...seen('Só isto aqui.')], plain);
  });

  testWidgets('Dado um trecho de três parágrafos, então o painel muda os três '
      'e o negrito fica só no trecho', (tester) async {
    await openBook(tester);
    await tapAndRead(tester, find.text('O poço').last);
    final from = letter(tester, 'Parágrafo 1 do poço.', 12);
    final to = letter(tester, 'Parágrafo 3 do poço.', 2);
    final g = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 600));
    await g.moveTo(Offset.lerp(from, to, 0.5)!);
    await tester.pump();
    await g.moveTo(to);
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    await tapInMenu(tester, 'Formatar');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Negrito'));
    await tester.tap(find.byTooltip('Alinhar à direita'));
    await pick(tester, 'Título 3');
    final now = paras();
    expect(
      [for (final p in now.take(5)) p.style == 'Heading 3'],
      [false, true, true, true, false],
    );
    expect(
      [for (final r in now[1].runs) (r.text, r.bold)],
      [('Parágrafo 1 ', false), ('do poço.', true)],
    );
    expect(now[2].runs.single.bold, isTrue);
    expect(now[3].runs.first.bold, isTrue);
    expect(now[3].runs.last.bold, isFalse);
    expect(now[4].runs.single.bold, isFalse);
  });

  testWidgets('Dado o cursor num parágrafo, quando peço uma cena, então vem o '
      'separador e uma linha para escrever, e um desfazer tira tudo', (
    tester,
  ) async {
    await openBook(tester);
    await write(tester, 'Parágrafo 1 do poço.');
    await panel(tester, 'Inserir');
    await pick(tester, 'Nova cena');
    expect(paras(), hasLength(202));
    expect((paras()[2].style, paras()[2].text), ('Cena', '* * *'));
    expect(paras()[3].text, '');
    expect(paras()[3].style, paras()[1].style);
    expect(field, findsOneWidget);
    await tester.tap(find.byTooltip('Desfazer'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));
    expect(library.pending.hasUnsent(folder), isFalse);
  });

  testWidgets('Dado o cursor no meio de um parágrafo, quando divido, então o '
      'resto vira o capítulo seguinte, com o travado e as marcas', (
    tester,
  ) async {
    await openBook(
      tester,
      body:
          '<text:p>Antes do poço.</text:p>'
          '<text:p>Metade daqui.</text:p>'
          '<text:p>Com <text:a xlink:href="quill:nota/n1">Teo</text:a>.</text:p>'
          '<text:p>Fim do poço.</text:p>',
    );
    await write(tester, 'Metade daqui.');
    await penSelect(tester, penText(tester).indexOf('daqui'));
    await panel(tester, 'Inserir');
    await pick(tester, 'Dividir o capítulo aqui');
    await tester.enterText(find.byType(TextField).last, 'A outra metade');
    await tester.tap(find.text('Dividir'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));

    expect([for (final p in paras()) p.text], ['Antes do poço.', 'Metade ']);
    final [_, _, node] = book().chapters.toList();
    expect(node.title, 'A outra metade');
    expect(
      [for (final p in paras(node.id)) (p.text, p.locked)],
      [('daqui.', false), ('Com Teo.', true), ('Fim do poço.', false)],
    );
    // O texto que saiu só existe ali: não se descarta sem querer.
    expect(library.pending.canDiscard(folder, node.id), isFalse);
    final packet = library.pending.toSend(folder)!;
    expect(packet.needsEditing, isTrue);
    expect(packet.chapters.single.source, 'c2');

    await tester.tap(find.text('Abrir'));
    await waitReading(tester);
    expect(para('Com Teo.'), findsOneWidget);
    expect(find.text('A outra metade'), findsWidgets);
  });

  testWidgets('Dado o cursor no começo do livro, então não há o que dividir', (
    tester,
  ) async {
    await openBook(tester);
    await write(tester, 'Parágrafo 0 do poço.');
    await penSelect(tester, 0);
    await panel(tester, 'Inserir');
    await pick(tester, 'Dividir o capítulo aqui');
    expect(find.textContaining('texto antes e depois'), findsOneWidget);
    expect(library.pending.hasUnsent(folder), isFalse);
  });

  testWidgets('Dado o livro, quando crio um capítulo e escrevo, então ele '
      'está na lista e conta as palavras do dia', (tester) async {
    await openBook(tester);
    await tester.tap(find.byTooltip('Estante, computador e letra'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Novo capítulo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'A corda');
    await tester.tap(find.text('Criar'));
    await waitReading(tester);
    expect(field, findsOneWidget);
    await penType(tester, 'Ana puxou a corda.');
    await tester.pump(const Duration(milliseconds: 600));
    final node = book().chapters.last;
    expect(node.title, 'A corda');
    expect(paras(node.id).single.text, 'Ana puxou a corda.');
    expect(library.pending.grewOf(folder, node.id), 4);

    await tester.tap(find.byTooltip('Fechar o teclado'));
    await tester.pumpAndSettle();
    await toShelf(tester);
    await tester.ensureVisible(find.text('A corda').last);
    await tester.pumpAndSettle();
    // No "Continuar em" e na lista.
    expect(find.text('A corda'), findsNWidgets(2));
  });

  testWidgets('Dado um capítulo segurado na lista, então mudo o título, e '
      'voltar ao de antes não deixa nada a mandar', (tester) async {
    await openBook(tester);
    Future<void> rename(String was, String now) async {
      await tester.ensureVisible(find.text(was).last);
      await tester.pumpAndSettle();
      await tester.longPress(find.text(was).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mudar o título'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, now);
      await tester.tap(find.text('Mudar'));
      await tester.pumpAndSettle();
    }

    await rename('O poço', 'O poço seco');
    expect(find.text('O poço seco'), findsWidgets);
    final t = library.pending.toSend(folder, fresh: false);
    expect(t, isNull);
    expect(book().find('c2')!.$1.title, 'O poço seco');
    await rename('O poço seco', 'O poço');
    expect(library.pending.hasUnsent(folder), isFalse);
  });

  group('o diário', () {
    late String root;
    late Pending d;
    Para p(String t) => Para('Text body', [ParaRun(t)]);
    setUp(() => d = Pending(root = tempRoot()));

    Book small() => Book(
      title: 'L',
      nodes: [
        BookNode(id: 'c1', kind: BookNodeKind.chapter, title: 'Um'),
        BookNode(id: 'c2', kind: BookNodeKind.chapter, title: 'Dois'),
      ],
    );

    test('Dado um capítulo dividido e o resto dividido de novo, então os dois '
        'partem do mesmo documento e ficam na ordem', () {
      final a = d.addChapter(
        folder,
        'A',
        after: 'c1',
        source: 'c1',
        paras: [p('a'), p('b')],
      );
      final b = d.addChapter(folder, 'B', after: a, source: a, paras: [p('b')]);
      expect(d.sourceOf(folder, b), 'c1');
      final original = small();
      expect(
        [for (final c in d.over(folder, original).chapters) c.title],
        ['Um', 'A', 'B', 'Dois'],
      );
      expect(original.chapters, hasLength(2));
      // Guardado: o app fechado e aberto vê o mesmo.
      expect(
        [for (final c in Pending(root).over(folder, small()).chapters) c.id],
        ['c1', a, b, 'c2'],
      );
      // A cópia já com eles não os repete.
      final there = d.over(folder, small());
      expect(d.over(folder, there).chapters, hasLength(4));
    });

    test('Dado o título de um capítulo já enviado, então vai como mudança, e '
        'o de um que ainda não foi, dentro dele', () {
      final a = d.addChapter(folder, 'A', after: 'c1', paras: [p('a')]);
      d.putTitle(folder, a, 'A', 'AA');
      final sent = d.toSend(folder)!;
      expect(sent.chapters.single.title, 'AA');
      expect(sent.titles, isEmpty);
      d.putTitle(folder, a, 'AA', 'AAA');
      expect(d.over(folder, small()).find(a)!.$1.title, 'AAA');
      d.settle(folder, const []);
      final next = d.toSend(folder)!;
      expect(next.chapters, isEmpty);
      expect((next.titles.single.base, next.titles.single.now), ('AA', 'AAA'));
    });

    test('Dado o pacote com tudo, então ele vai e volta igual', () {
      final sent = ChangePacket(
        'x',
        texts: [
          (id: 'c1', edit: TextEdit([p('a')], [(origin: 0, para: p('b'))])),
        ],
        chapters: [
          (
            id: 'n',
            title: 'N',
            after: 'c1',
            source: 'c1',
            paras: [
              Para('Heading 1', [
                const ParaRun.of('t', ParaRun.allFlags),
              ], align: ParaAlign.justify),
            ],
          ),
        ],
        titles: [(id: 'c1', base: 'Um', now: 'Uma')],
      );
      final json = jsonEncode(sent.toJson());
      final back = ChangePacket.fromJson(
        jsonDecode(json) as Map<String, Object?>,
      );
      expect(jsonEncode(back.toJson()), json);
      expect(back.chapters.single.paras, sent.chapters.single.paras);
      expect(back.needsEditing, isTrue);
    });
  });
}
