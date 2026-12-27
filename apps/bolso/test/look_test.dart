// O livro com a cara dele no telefone (D-136), a sincronização em segundos
// (D-137) e a pontuação de livro (D-138).
import 'dart:io';

import 'package:bolso/src/fonts.dart';
import 'package:bolso/src/library.dart';
import 'package:bolso/src/pages/runs_controller.dart';
import 'package:bolso/src/pending.dart';
import 'package:bolso/src/sync.dart';
import 'package:bolso/src/theme.dart';
import 'package:bolso/src/typeset.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill_book/book_io.dart';
import 'package:psito_quill_book/chapter_text.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/overlay.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_sync/fonts.dart' show fontHash;
import 'package:psito_quill_sync/link.dart';
import 'package:psito_quill_sync/packet.dart';
import 'package:psito_quill_sync/server.dart';

// O desktop não é um pacote do app, e a identidade só existe nele.
// ignore: avoid_relative_lib_imports
import '../../../lib/src/sync/identity.dart';
import '../../../test/support/odt_stub.dart';
import 'support.dart';

class _Desk with SyncHost {
  _Desk(this.dir);
  final String dir;
  final phones = <List<int>>[];
  final packets = <ChangePacket>[];
  PacketAnswer answer = const [];
  List<BookFont> fonts = [];
  final files = <String, File>{};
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
    packets.add(packet);
    return answer;
  }

  @override
  Future<List<BookFont>> fontsOf(SharedBook book) async => fonts;
  @override
  File? fontFile(String hash) => files[hash];
  @override
  void phoneSynced(List<int> d) {}
  @override
  Future<void> settled() async {}
}

class _Live implements LiveText {
  _Live(this.onFlush);
  final void Function() onFlush;
  int rebased = 0;
  @override
  void flush() => onFlush();
  @override
  void rebase() => rebased++;
}

void main() {
  final light = bolsoTheme(Brightness.light).colorScheme;
  final dark = bolsoTheme(Brightness.dark).colorScheme;

  group('as fontes', () {
    late String root;
    late FontShelf shelf;
    late BookFont verdana;
    setUp(() {
      root = tempRoot();
      shelf = FontShelf(root);
      final bytes = File('assets/fontes/Gelasio.ttf').readAsBytesSync();
      final f = (hash: fontHash(bytes), size: bytes.length);
      shelf.keepFile(f, bytes);
      verdana = BookFont('Verdana', files: [f]);
    });

    test('Dada uma fonte que veio, então ela se usa depois de carregada, só no '
        'livro dela, e continua depois de reiniciar', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      shelf.keepBook('A', [
        verdana,
        const BookFont('Foo', gap: FontGap.forbidden),
      ]);
      expect(shelf.nameFor('A', 'Verdana'), 'sans-serif');
      await shelf.prepare('A', ['Verdana', 'Foo']);
      expect(shelf.nameFor('A', 'Verdana'), startsWith('livro-'));
      expect(shelf.nameFor('B', 'Verdana'), 'sans-serif');
      expect(shelf.missing('A', ['Verdana', 'Foo', 'Cascadia Mono', 'Bar']), {
        'Foo': FontGap.forbidden,
        'Bar': null,
      });
      final again = FontShelf(root);
      expect(again.of('A', 'Verdana')!.files, verdana.files);
      expect(again.has(verdana.files.single), isTrue);
    });

    test(
      'Dada uma fonte só para ver, então a leitura a usa, e a escrita não',
      () async {
        TestWidgetsFlutterBinding.ensureInitialized();
        shelf.keepBook('A', [
          BookFont('Verdana', files: verdana.files, viewOnly: true),
        ]);
        await shelf.prepare('A', ['Verdana']);
        expect(shelf.nameFor('A', 'Verdana'), startsWith('livro-'));
        expect(shelf.nameFor('A', 'Verdana', writing: true), 'sans-serif');
      },
    );

    test('Dado um arquivo dividido por dois livros, então ele só sai com o '
        'último', () {
      final f = verdana.files.single;
      shelf
        ..keepBook('A', [verdana])
        ..keepBook('B', [verdana])
        ..drop('A');
      expect(shelf.has(f), isTrue);
      shelf.drop('B');
      expect(shelf.has(f), isFalse);
    });

    test('Dada uma que não veio, então aparece a mais parecida', () {
      expect(alikeFont('Georgia'), 'Gelasio');
      expect(alikeFont('Times New Roman'), 'Tinos');
      expect(alikeFont('Arial'), 'Arimo');
      expect(alikeFont('Fira Code'), 'Cascadia Mono');
      expect(alikeFont('Open Sans'), 'sans-serif');
      expect(alikeFont('Garamond'), 'serif');
    });
  });

  group('a página', () {
    Typeset page(ColorScheme s) =>
        Typeset(s, fontSize: 20, bodyPt: 10, fontOf: (f) => f);

    test('Dado um título do livro, então ele cresce na proporção do papel, com '
        'a fonte dele', () {
      final s = page(light)
          .styleOf(const TextLook(font: 'Georgia', size: 18, italic: true));
      expect((s.fontFamily, s.fontSize), ('Georgia', 36));
      expect(
        (s.fontStyle, s.fontWeight),
        (FontStyle.italic, FontWeight.normal),
      );
      // Um título de capa não toma a tela inteira.
      expect(page(light).styleOf(const TextLook(size: 72)).fontSize, 40);
    });

    test('Dadas as cores do livro, então a tinta quase preta vira a do tema, e '
        'as outras se leem nos dois', () {
      double contrast(Color a, Color b) {
        final x = a.computeLuminance(), y = b.computeLuminance();
        return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
      }

      for (final s in [light, dark]) {
        expect(
          page(s).styleOf(const TextLook(color: 0x2A2A2A)).color,
          s.onSurface,
        );
        for (final c in [0x990000, 0x999999, 0x555555, 0xFFFF00, 0x0000FF]) {
          final got = page(s).colorOf(c)!;
          expect(contrast(got, s.surface), greaterThanOrEqualTo(4.5));
        }
      }
      expect(page(light).colorOf(0x990000), const Color(0xFF990000));
    });
  });

  test('Dado um parágrafo mexido e um novo, então o mexido guarda a cara dele, '
      'e o novo tem a do vizinho do mesmo estilo', () {
    const styles =
        '<office:styles><style:style style:name="Corpo" style:family="paragraph">'
        '<style:paragraph-properties fo:text-align="justify"/>'
        '<style:text-properties fo:font-family="Verdana" fo:font-size="10pt"/>'
        '</style:style></office:styles>';
    const body =
        '<office:document-content><office:automatic-styles>'
        '<style:style style:name="P1" style:family="paragraph" style:parent-style-name="Corpo">'
        '<style:paragraph-properties fo:text-align="center"/></style:style>'
        '</office:automatic-styles><office:body><office:text>'
        '<text:p text:style-name="Corpo">Um</text:p>'
        '<text:p text:style-name="P1">Dois</text:p>'
        '</office:text></office:body></office:document-content>';
    final text = parseChapterText(body, stylesXml: styles);
    final file = parseParagraphs(body).paras;
    Para p(String t) => Para('Corpo', [ParaRun(t)]);
    final f = framesOf(text, file, [p('Um'), p('Dois mexido')]);
    expect(f[1].look.align, BlockAlign.center);
    final g = framesOf(text, file, [p('Um'), p('Dois'), p('Três')]);
    expect(g[2].look.align, BlockAlign.center);
    expect(g[2].look.font, 'Verdana');
    final h = framesOf(text, file, [p('Um'), p('Novo'), p('Dois')]);
    expect(h[1].look.align, BlockAlign.justify);
    final shown = overlayText(text, file, [p('Um'), p('Dois mexido')]);
    expect(shown.blocks.last.look.align, BlockAlign.center);
    expect(shown.fonts, {'Verdana'});
    expect(shown.bodySize, 10);
  });

  group('a pontuação de livro', () {
    /// Digita [keys] uma a uma, como um teclado.
    (String, RunsController, int) type(String keys, {bool smart = true}) {
      final c = RunsController(const [])..smart = smart;
      addTearDown(c.dispose);
      var steps = 0;
      c.onSmart = () => steps++;
      for (final k in keys.split('')) {
        final v = c.value, at = v.selection.baseOffset;
        c.value = TextEditingValue(
          text: v.text.replaceRange(at, at, k),
          selection: TextSelection.collapsed(offset: at + 1),
        );
      }
      return (c.runs.map((r) => r.text).join(), c, steps);
    }

    test('Dado o que se digita, então sai como num livro', () {
      expect(type('"Vem", disse. ("Já")').$1, '“Vem”, disse. (“Já”)');
      expect(type("copo d'água 'sim'").$1, 'copo d’água ‘sim’');
      expect(type('- Vem').$1, '— Vem');
      expect(type('Ela -- só ela -- veio...').$1, 'Ela — só ela — veio…');
      expect(type('guarda-chuva e 1.5').$1, 'guarda-chuva e 1.5');
      expect(type('"a" -- b...', smart: false).$1, '"a" -- b...');
    });

    test(
      'Dada uma troca, então ela é um passo só dela, e o cursor fica depois',
      () {
        final (_, c, steps) = type('--');
        expect(steps, 2);
        expect(c.selection.baseOffset, 2);
      },
    );

    test('Dado o botão do travessão, então no começo é uma fala', () {
      final (_, c, _) = type('');
      c.insertDash();
      expect(c.runs.single.text, '— ');
      c.insertDash();
      expect(c.runs.single.text, '— —');
    });
  });

  group('com os dois abertos', () {
    late _Desk desk;
    late SyncServer server;
    late FakePhone phone;
    late Library library;
    late PhoneSync sync;
    final id = Identity.create();
    const folder = 'Terra.psitobook';

    setUp(() async {
      final dir = '${tempRoot()}/$folder';
      writeSmallBook(dir);
      desk = _Desk(dir);
      server = await SyncServer.start(
        host: desk,
        certificate: id.certificate,
        privateKey: id.privateKey,
        address: InternetAddress.loopbackIPv4,
      );
      phone = FakePhone(tempRoot());
      library = Library(phone, phone.root)..load();
      sync = PhoneSync(phone, library, phone.root);
      await sync.pair(
        PairingLink(
          hosts: const ['127.0.0.1'],
          port: server.port,
          fingerprint: id.fingerprint,
          secret: server.offer(const Duration(minutes: 2)),
        ),
      );
      expect(sync.error, isNull);
    });
    tearDown(() async {
      sync.dispose();
      await server.close();
    });

    Future<void> until(bool Function() ok, {int seconds = 5}) async {
      final w = Stopwatch()..start();
      while (!ok() && w.elapsed.inSeconds < seconds) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(ok(), isTrue);
    }

    TextEdit edit(String t) => TextEdit(
      [
        Para('Text body', const [ParaRun('O fim na torre.')]),
      ],
      [
        (origin: 0, para: Para('Text body', [ParaRun(t)])),
      ],
    );

    test(
      'Dado um capítulo salvo no computador, então ele chega em segundos, só '
      'ele, também com uma leitura aberta',
      () async {
        final home = library.dirOf(folder)!;
        final other = File('$home/capitulos/001-a-poeira.odt').statSync();
        library.readerOpened();
        sync.resume();
        await Future<void>.delayed(const Duration(milliseconds: 600));
        writeOdtWithContent(
          '${desk.dir}/notas/teo.odt',
          contentXml('<text:p>Neto do balseiro.</text:p>'),
        );
        await until(
          () =>
              readChapterText('$home/notas/teo.odt')!.blocks.single.text ==
              'Neto do balseiro.',
        );
        expect(
          File('$home/capitulos/001-a-poeira.odt').statSync().modified,
          other.modified,
        );
        expect(
          Directory(phone.root).listSync().map((d) => nameOf(d.path)),
          isNot(contains(startsWith('entrada-'))),
        );
      },
    );

    test(
      'Dado que se escreve, então o texto vai numa pausa, sem fechar, e o que '
      'vem depois parte dele',
      () async {
        sync.resume();
        final live = _Live(
          () => library.pending.putText(folder, 'r1', edit('O fim no mar.')),
        );
        library.live = live;
        live.flush();
        expect(library.pending.stateOf(folder, 'r1'), DocState.here);
        await until(() => desk.packets.isNotEmpty, seconds: 14);
        await until(
          () =>
              library.pending.stateOf(folder, 'r1') == DocState.there ||
              live.rebased > 0,
        );
        expect(
          desk.packets.first.texts.single.edit.paras.single.text,
          'O fim no mar.',
        );
        expect(live.rebased, greaterThan(0));
      },
      timeout: const Timeout(Duration(seconds: 40)),
    );

    test(
      'Dado que o computador não juntou, então a escrita aberta não insiste, '
      'e o que se fechou vai',
      () async {
        desk.answer = [const Conflict(ConflictKind.text, 'O fim', 'x')];
        final live = library.live = _Live(() {});
        library.pending.putText(folder, 'r1', edit('Um.'));
        await sync.sync(asked: false);
        expect(desk.packets, hasLength(1));
        library.pending.putText(folder, 'r1', edit('Dois.'));
        await sync.sync(asked: false);
        expect(desk.packets, hasLength(1));
        expect(live, isNotNull);
        library.live = null;
        await sync.sync(asked: false);
        expect(desk.packets, hasLength(2));
      },
    );

    test(
      'Dadas as fontes do livro, então vêm uma vez, conferidas, e saem com o '
      'livro',
      () async {
        final f = File('assets/fontes/Gelasio.ttf');
        final h = fontHash(f.readAsBytesSync());
        desk
          ..files[h] = f
          ..fonts = [
            BookFont('Verdana', files: [(hash: h, size: f.lengthSync())]),
            const BookFont('Foo', gap: FontGap.absent),
          ];
        writeBook(desk.dir, readBook(desk.dir)..title = 'Outra');
        await sync.sync(asked: false);
        expect(sync.error, isNull);
        expect(library.fonts.of(folder, 'Verdana')!.files.single.hash, h);
        expect(library.fonts.of(folder, 'Foo')!.gap, FontGap.absent);
        library.remove(library.dirOf(folder)!);
        expect(library.fonts.of(folder, 'Verdana'), isNull);
      },
    );

    test('Dada uma queda no meio da troca, então ela se completa ao abrir', () {
      final from = Directory('${phone.root}/entrada-rede/notas')
        ..createSync(recursive: true);
      writeOdtWithContent(
        '${from.path}/teo.odt',
        contentXml('<text:p>Inteiro.</text:p>'),
      );
      File('${phone.root}/entrada-rede/pronto.json').writeAsStringSync(
        '{"livro":"$folder","arquivos":["livro.json","notas/teo.odt",'
        '"capitulos/001-a-poeira.odt","capitulos/002-o-poco.odt"]}',
      );
      final again = Library(phone, phone.root)..load();
      final home = again.dirOf(folder)!;
      expect(
        readChapterText('$home/notas/teo.odt')!.blocks.single.text,
        'Inteiro.',
      );
      // O rascunho saiu do livro no computador.
      expect(File('$home/rascunhos/fim.odt').existsSync(), isFalse);
      expect(Directory('${phone.root}/entrada-rede').existsSync(), isFalse);
      expect(again.books.single.title, 'Terra de Poeira');
    });
  });
}
