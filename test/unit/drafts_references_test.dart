// Os rascunhos e a referência (Etapa 13, D-113), e a mesma classe (o livro é
// mais que a árvore): o título da aba, apagar, a recuperação, os
// instantâneos, a busca e o limite de abas. Pelo motor falso, num livro numa
// pasta temporária (nunca os livros de verdade).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/snapshots.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/recovery.dart';
import 'package:psito_quill/src/document/search.dart';
import 'package:psito_quill/src/document/workspace.dart';

import '../support/harness.dart';

void main() {
  late Harness h;
  late String dir;
  setUp(() => h = Harness());
  tearDown(() => h.dispose());

  Future<void> settle([int ms = 50]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  /// O livro: os capítulos 7 e 8, o rascunho "O fim na torre" e a Bíblia
  /// (fixa, se [pinned]).
  Future<void> openBook({bool pinned = false}) async {
    dir = '${h.dir.path}/Dustland.psitobook';
    createBookDir(dir);
    Directory('$dir/rascunhos').createSync();
    Directory('$dir/referencia').createSync();
    File('$dir/capitulos/007-o-poco.odt').writeAsStringSync('poço');
    File('$dir/capitulos/008-a-torre.odt').writeAsStringSync('torre');
    File('$dir/rascunhos/o-fim-na-torre.odt').writeAsStringSync('fim');
    File('$dir/referencia/biblia.odt').writeAsStringSync('bíblia');
    writeBook(
      dir,
      Book(
        title: 'Dustland',
        nodes: [
          BookNode(
            id: 'c7',
            kind: BookNodeKind.chapter,
            title: 'O Poço',
            file: 'capitulos/007-o-poco.odt',
            words: 100,
          ),
          BookNode(
            id: 'c8',
            kind: BookNodeKind.chapter,
            title: 'A Torre',
            file: 'capitulos/008-a-torre.odt',
            words: 200,
          ),
        ],
        drafts: [
          BookNode(
            id: 'r1',
            kind: BookNodeKind.chapter,
            title: 'O fim na torre',
            file: 'rascunhos/o-fim-na-torre.odt',
            words: 50,
            beats: [Beat('Ela sobe')],
          ),
        ],
        references: [
          BookNode(
            id: 'f1',
            kind: BookNodeKind.chapter,
            title: 'Bíblia',
            file: 'referencia/biblia.odt',
            pinned: pinned,
          ),
        ],
      ),
    );
    await h.workspace.openPath(dir);
    await settle();
  }

  String? pathOfTab(int i) => h.doc.tabPath(h.doc.tabs[i]);

  group('criar e abrir', () {
    test(
      'Dado um livro sem estilos.ott, quando crio um rascunho, então ele '
      'nasce dos estilos do primeiro capítulo, sem o texto (D-117)',
      () async {
        await openBook();
        String? seen;
        h.kit.onConvert = (source, target, format) {
          if (target.endsWith('.fodt')) {
            File(target).writeAsStringSync(
              '<office:document><office:styles><style:style name="Cena"/>'
              '</office:styles><office:body><office:text><text:p>Segredo'
              '</text:p></office:text></office:body></office:document>',
            );
          } else {
            if (source.endsWith('-estilos.fodt')) {
              seen = File(source).readAsStringSync();
            }
            File(target).writeAsBytesSync(const []);
          }
        };
        final node = await h.workspace.newDraft('Outro final');
        await settle();
        expect(node!.file, 'rascunhos/outro-final.odt');
        final calls = h.kit.conversions.reversed.take(2).toList().reversed;
        expect(calls.first.$1, '$dir/capitulos/007-o-poco.odt');
        expect(calls.first.$3, 'fodt');
        expect(calls.last.$2, '$dir/rascunhos/outro-final.odt');
        expect(seen, contains('name="Cena"'));
        expect(seen, isNot(contains('Segredo')));
        // O molde temporário não fica.
        expect(File(calls.last.$1).existsSync(), isFalse);
      },
    );

    test('Quando crio um rascunho, então nasce rascunhos/<slug>.odt (pelo '
        'pqk_convert, do estilos.ott) e abre numa aba', () async {
      await openBook();
      File('$dir/estilos.ott').writeAsStringSync('modelo');
      final node = await h.workspace.newDraft('Outro final!');
      await settle();
      expect(node, isNotNull);
      expect(node!.file, 'rascunhos/outro-final.odt');
      expect(h.kit.conversions.last, (
        '$dir/estilos.ott',
        '$dir/rascunhos/outro-final.odt',
        'odt',
      ));
      expect(readBook(dir).drafts.map((d) => d.title), [
        'O fim na torre',
        'Outro final!',
      ]);
      expect(h.doc.path, '$dir/rascunhos/outro-final.odt');
      expect(h.workspace.book.docAt(h.doc.path)?.kind, BookDocKind.draft);
      // Um segundo com o mesmo título não pisa no primeiro.
      final again = await h.workspace.newDraft('Outro final');
      expect(again!.file, 'rascunhos/outro-final-2.odt');
    });

    test('Dados um rascunho e uma referência abertos, então as abas dizem '
        '"Rascunho · O fim na torre" e "Bíblia" (a classe 1)', () async {
      await openBook();
      final b = h.workspace.book;
      h.workspace.openBookDoc(b.book!.findAny('r1')!);
      await settle();
      h.workspace.openBookDoc(b.book!.findAny('f1')!);
      await settle();
      final draft = b.docAt('$dir/rascunhos/o-fim-na-torre.odt');
      final ref = b.docAt('$dir/referencia/biblia.odt');
      expect(
        (draft?.kind, draft?.title),
        (BookDocKind.draft, 'O fim na torre'),
      );
      expect((ref?.kind, ref?.title), (BookDocKind.reference, 'Bíblia'));
      expect(
        b.docAt('$dir/capitulos/007-o-poco.odt')?.kind,
        BookDocKind.chapter,
      );
      expect(b.chapterAt('$dir/rascunhos/o-fim-na-torre.odt'), isNull);
    });
  });

  group('promover', () {
    test(
      'Dado um rascunho aberto e modificado, quando o promovo depois do '
      'capítulo 8, então o arquivo vai para capitulos/009-<slug>.odt, o nó '
      'entra na árvore, a aba fica no lugar, e a meta de hoje não pula',
      () async {
        await openBook();
        final b = h.workspace.book;
        await b.refreshWords();
        final before = b.writtenToday();
        h.workspace.openBookDoc(b.book!.findAny('r1')!);
        await settle();
        final tab = h.doc.currentTab!;
        final index = h.doc.tabs.indexOf(tab);
        h.doc.insertText('mais');
        h.workspace.onUnsaved = () async => UnsavedChoice.save;

        final ok = await h.workspace.promoteDraft('r1', afterId: 'c8');
        await settle();

        expect(ok, isTrue);
        final saved = readBook(dir);
        expect([for (final c in saved.chapters) c.id], ['c7', 'c8', 'r1']);
        expect(saved.chapters.last.file, 'capitulos/009-o-fim-na-torre.odt');
        expect(saved.chapters.last.beats.single.text, 'Ela sobe');
        expect(saved.drafts, isEmpty);
        expect(
          File('$dir/capitulos/009-o-fim-na-torre.odt').existsSync(),
          isTrue,
        );
        expect(File('$dir/rascunhos/o-fim-na-torre.odt').existsSync(), isFalse);
        expect(h.doc.tabs.indexOf(tab), index, reason: 'a aba fica no lugar');
        expect(h.doc.tabPath(tab), '$dir/capitulos/009-o-fim-na-torre.odt');
        // As 50 palavras do rascunho entram na base: hoje não pula.
        expect(b.writtenToday(), before);
      },
    );

    test('Dado que o livro.json não grava, quando promovo, então o arquivo '
        'volta a rascunhos/ (Unidade de Trabalho)', () async {
      await openBook();
      // Sem escrever na pasta do livro: o livro.json não grava, mas as
      // pastas dos capítulos e dos rascunhos continuam graváveis.
      Process.runSync('chmod', ['a-w', dir]);
      addTearDown(() => Process.runSync('chmod', ['u+w', dir]));
      final ok = await h.workspace.promoteDraft('r1', afterId: 'c8');
      Process.runSync('chmod', ['u+w', dir]);
      expect(ok, isFalse);
      expect(File('$dir/rascunhos/o-fim-na-torre.odt').existsSync(), isTrue);
      expect(
        File('$dir/capitulos/009-o-fim-na-torre.odt').existsSync(),
        isFalse,
      );
      final b = h.workspace.book.book!;
      expect(b.drafts.single.id, 'r1');
      expect(b.drafts.single.file, 'rascunhos/o-fim-na-torre.odt');
      expect([for (final c in b.chapters) c.id], ['c7', 'c8']);
    });

    test(
      'Dado um capítulo e um rascunho, quando promovo "no lugar de" o '
      'capítulo, então o capítulo vai para rascunhos/, o rascunho para '
      'capitulos/ com o número do capítulo, e uma falha desfaz os dois',
      () async {
        await openBook();
        final ok = await h.workspace.promoteDraft('r1', replaceId: 'c7');
        expect(ok, isTrue);
        var saved = readBook(dir);
        expect([for (final c in saved.chapters) c.id], ['r1', 'c8']);
        expect(saved.chapters.first.file, 'capitulos/007-o-fim-na-torre.odt');
        expect(saved.drafts.single.id, 'c7');
        expect(saved.drafts.single.file, 'rascunhos/o-poco.odt');
        expect(
          File('$dir/capitulos/007-o-fim-na-torre.odt').readAsStringSync(),
          'fim',
        );
        expect(File('$dir/rascunhos/o-poco.odt').readAsStringSync(), 'poço');

        // A falha: a troca de volta, sem o livro.json gravar.
        Process.runSync('chmod', ['a-w', dir]);
        addTearDown(() => Process.runSync('chmod', ['u+w', dir]));
        final again = await h.workspace.promoteDraft('c7', replaceId: 'r1');
        Process.runSync('chmod', ['u+w', dir]);
        expect(again, isFalse);
        saved = readBook(dir);
        expect([for (final c in saved.chapters) c.id], ['r1', 'c8']);
        expect(
          File('$dir/capitulos/007-o-fim-na-torre.odt').readAsStringSync(),
          'fim',
        );
        expect(File('$dir/rascunhos/o-poco.odt').readAsStringSync(), 'poço');
        final mem = h.workspace.book.book!;
        expect([for (final c in mem.chapters) c.id], ['r1', 'c8']);
        expect(mem.drafts.single.file, 'rascunhos/o-poco.odt');
      },
    );

    test('Dado um capítulo, quando o movo para rascunhos, então ele sai da '
        'árvore e do compilar', () async {
      await openBook();
      final ok = await h.workspace.demoteChapter('c8');
      expect(ok, isTrue);
      final saved = readBook(dir);
      expect([for (final c in saved.chapters) c.id], ['c7']);
      expect(saved.drafts.map((d) => d.id), ['r1', 'c8']);
      expect(saved.drafts.last.file, 'rascunhos/a-torre.odt');
      expect(File('$dir/rascunhos/a-torre.odt').existsSync(), isTrue);
      expect(h.workspace.book.book!.words, 100);
    });
  });

  group('a referência fixa', () {
    test('Dada uma referência fixa, quando abro o livro, então ela abre numa '
        'aba, e o limite não a descarrega', () async {
      await openBook(pinned: true);
      final bible = '$dir/referencia/biblia.odt';
      expect([
        for (var i = 0; i < h.doc.tabs.length; i++) pathOfTab(i),
      ], contains(bible));
      // A fixa abre de fundo: a tela fica com o primeiro capítulo.
      expect(h.doc.path, '$dir/capitulos/007-o-poco.odt');
      // Mais capítulos que o limite, todos salvos.
      for (var i = 0; i < DocumentController.maxLoadedTabs + 2; i++) {
        await h.workspace.openPath(h.file('outro-$i.odt'));
        await settle(10);
      }
      final tab = h.doc.tabs.firstWhere((t) => h.doc.tabPath(t) == bible);
      expect(tab.engineId, isNotNull, reason: 'a fixa não descarrega');
    });
  });

  group('a mesma classe', () {
    test('Quando renomeio um rascunho aberto, então o título muda e o arquivo '
        'não (não tem número: o acerto do D-100 o ignora)', () async {
      await openBook();
      h.workspace.openBookDoc(h.workspace.book.book!.findAny('r1')!);
      await settle();
      final opens = h.kit.opened.length;
      await h.workspace.renameChapter('r1', 'Outro fim');
      await settle();
      final saved = readBook(dir).drafts.single;
      expect(saved.title, 'Outro fim');
      expect(saved.file, 'rascunhos/o-fim-na-torre.odt');
      expect(h.kit.opened.length, opens, reason: 'a aba não reabre');
      expect(
        h.workspace.book.docAt(h.doc.path)?.title,
        'Outro fim',
        reason: 'a aba diz o título novo',
      );
    });

    test('Quando apago um rascunho aberto, então a aba fecha antes, e o '
        'arquivo vai para a lixeira (a classe 1, o removeChapter)', () async {
      await openBook();
      h.workspace.openBookDoc(h.workspace.book.book!.findAny('r1')!);
      await settle();
      expect(h.doc.path, '$dir/rascunhos/o-fim-na-torre.odt');
      final ok = await h.workspace.removeChapter('r1');
      expect(ok, isTrue);
      expect(
        h.doc.tabs.where((t) => h.doc.tabPath(t)!.contains('rascunhos/')),
        isEmpty,
      );
      expect(File('$dir/lixeira/o-fim-na-torre.odt').existsSync(), isTrue);
      expect(readBook(dir).drafts, isEmpty);
    });

    test('Dado um rascunho modificado e uma queda, então a recuperação o '
        'oferece (a classe 1)', () async {
      final saved = DocumentController.autosaveEvery,
          pause = DocumentController.autosavePause;
      DocumentController.autosaveEvery = const Duration(milliseconds: 60);
      DocumentController.autosavePause = const Duration(milliseconds: 30);
      addTearDown(() {
        DocumentController.autosaveEvery = saved;
        DocumentController.autosavePause = pause;
      });
      final rec = Directory('${h.dir.path}/recuperacao');
      h.doc.recovery = RecoveryStore(rec, session: 'agora');
      await openBook();
      h.workspace.openBookDoc(h.workspace.book.book!.findAny('r1')!);
      await settle();
      h.doc.insertText('fim novo');
      await settle(200);
      final after = RecoveryStore(rec, session: 'depois').pending();
      expect(after.map((e) => e.original), [
        '$dir/rascunhos/o-fim-na-torre.odt',
      ]);
    });

    test('Quando faço um instantâneo de uma referência, então ele vai para '
        'versoes/<id> (a classe 1)', () async {
      await openBook();
      final ref = h.workspace.book.book!.findAny('f1')!;
      h.workspace.openBookDoc(ref);
      await settle();
      expect(h.workspace.book.snapshotNodeAt(h.doc.path)?.id, 'f1');
      final s = await h.workspace.takeSnapshot(ref, name: 'antes');
      expect(s, isNotNull);
      expect(listSnapshots(dir, 'f1').single.name, 'antes');
      expect(Directory('$dir/$versionsDir/f1').existsSync(), isTrue);
    });

    test('Dada a busca no livro, então ela não acha texto de rascunho, a não '
        'ser com "Também rascunhos e referência"', () async {
      await openBook();
      // O falso grava o texto do arquivo como o content.xml: um ODT de
      // verdade com a palavra só no rascunho.
      File('test/fixtures/capitulo-curto.odt')
          .copySync('$dir/rascunhos/o-fim-na-torre.odt');
      File('$dir/capitulos/007-o-poco.odt').deleteSync();
      File('$dir/capitulos/008-a-torre.odt').deleteSync();
      const q = SearchQuery('poeira');
      final plain = await h.workspace.searchBook(q);
      expect(plain.chapters, isEmpty);
      final all = await h.workspace.searchBook(q, includeExtras: true);
      expect(all.chapters.map((c) => c.id), ['r1']);
    });
  });
}
