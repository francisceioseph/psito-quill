// A Etapa 4 dos ajustes (A1 e C5, D-100) com o LibreOffice de verdade: a aba
// volta onde estava (a reaberta pelo limite, o zen), e o arquivo do capítulo
// segue o título (com a aba aberta, modificada, ao abrir o livro, e ao
// apagar). A tela confere pelo invariante (o que o motor pintou é o que o
// Dart mostra), sem capturar a tela.
//
// Os cenários rodam em sequência no mesmo motor (o LOK liga uma vez por
// processo). Um cenário que falha é anotado, e os outros seguem.
//
// Roda com `./test.sh --integracao` (abre uma janela). O perfil, os
// documentos, os livros e as preferências são temporários: cópias do
// capítulo de teste, nunca um livro de verdade.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/compile.dart';
import 'package:psito_quill/src/book/docx_import.dart' show KitConverter;
import 'package:psito_quill/src/book/odt_zip.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/search.dart';
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/files/lo_lock.dart';
import 'package:psito_quill/src/files/recent_files.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/kit/lok/lok_quill_kit.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import '../test/support/harness.dart' show FakeFileDialogs, FakeAppWindow;
import 'support/engine_memory_clipboard.dart';
import 'support/screen_invariant.dart';

const papelClaro = 0xFFFFFF;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Etapa 4: a aba volta onde estava, e o arquivo segue o título', (
    tester,
  ) async {
    final tmp = Directory.systemTemp.createTempSync('quill-etapa4-');
    addTearDown(() => tmp.deleteSync(recursive: true));

    final profile = LoProfile(Directory('${tmp.path}/perfil'))
      ..ensureSettings(paperSchemes(builtInThemes));
    final kit = LokQuillKit(profile: profile);
    final doc = DocumentController(
      kit,
      clipboard: EngineMemoryClipboard(kit),
      deferOpenWork: true,
    );
    final settings = Settings(null)..useTheme('claro');
    final workspace = Workspace(
      doc: doc,
      recents: RecentFiles(File('${tmp.path}/recentes.json')),
      dialogs: FakeFileDialogs(),
      locks: LockInspector(profileUrl: profile.url),
    );
    final scroll = ScrollController();
    addTearDown(scroll.dispose);

    Future<void> until(
      bool Function() test,
      String what, {
      int seconds = 60,
      String Function()? detail,
    }) async {
      final end = DateTime.now().add(Duration(seconds: seconds));
      while (!test()) {
        if (DateTime.now().isAfter(end)) {
          fail('esperou demais: $what ${detail?.call() ?? ''}');
        }
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    var step = '';
    void trace(String s) => step = s;
    Future<void> settle([int ms = 800]) =>
        tester.pump(Duration(milliseconds: ms));

    Future<void> waitScreen(String what) async {
      trace(what);
      await until(
        () =>
            doc.docStatus == DocStatus.open &&
            doc.currentTab?.engineId != null &&
            doc.tiles.isNotEmpty &&
            scroll.hasClients,
        what,
      );
      await settle();
    }

    /// Rola até a metade e põe o cursor (um clique da pessoa) no meio da
    /// área visível. Devolve a rolagem e o cursor que o motor confirmou.
    Future<(double, Rect)> scrollAndClick() async {
      trace('rolar até a metade');
      scroll.jumpTo(scroll.position.maxScrollExtent / 2);
      await settle();
      final offset = scroll.offset;
      // Zoom 100 % e a interface em 1: 15 twips por pixel, 24 px de margem.
      final y = ((offset + scroll.position.viewportDimension / 2 - 24) * 15)
          .roundToDouble();
      final before = doc.cursor;
      trace('o clique no meio da tela');
      doc.postMouse(MouseEventType.down, Offset(4000, y));
      doc.postMouse(MouseEventType.up, Offset(4000, y));
      await until(() => doc.cursor != before, 'o cursor do clique');
      await settle();
      expect(scroll.offset, closeTo(offset, 2), reason: 'o clique não rola');
      return (offset, doc.cursor);
    }

    final failures = <String>[];
    Future<void> scenario(String name, Future<void> Function() body) async {
      final watch = Stopwatch()..start();
      step = '';
      try {
        await body().timeout(
          const Duration(minutes: 3),
          onTimeout: () => fail('travou em: $step'),
        );
        debugPrint('E4 ✅ $name (${watch.elapsedMilliseconds} ms)');
      } on TestFailure catch (e) {
        failures.add('$name:\n${e.message}');
        debugPrint(
          'E4 ❌ $name (${watch.elapsedMilliseconds} ms)\n${e.message}',
        );
      }
    }

    Future<void> closeAll() async {
      workspace.onUnsaved = () async => UnsavedChoice.discard;
      while (doc.tabs.isNotEmpty) {
        await until(
          () => doc.docStatus != DocStatus.opening,
          'a aba da tela abrir',
        );
        final n = doc.tabs.length;
        trace('fechar a aba da tela (de $n)');
        await workspace.closeTab();
        await until(() => doc.tabs.length < n, 'fechar uma aba');
      }
      await settle(300);
    }

    doc.start();
    await tester.pumpWidget(
      QuillApp(
        workspace: workspace,
        settings: settings,
        window: FakeAppWindow(),
        showMemory: false,
        scrollController: scroll,
      ),
    );
    await until(() => doc.kitStatus != KitStatus.starting, 'o motor ligar');
    expect(doc.kitStatus, KitStatus.ready, reason: '${doc.message}');

    // O capítulo de 30 páginas em ODT, pelo motor: as cópias saem dele.
    final odt = '${tmp.path}/capitulo-30p.odt';
    expect(
      await KitConverter(kit).convert(
        File('test/fixtures/capitulo-30p.docx').absolute.path,
        odt,
        'odt',
      ),
      isTrue,
    );
    String copy(String path) {
      File(path).parent.createSync(recursive: true);
      return File(odt).copySync(path).path;
    }

    await scenario(
      'Dadas nove abas, com a primeira rolada até a metade, quando volto à '
      'primeira (reaberta pelo limite), então a rolagem e o cursor voltam, e '
      'a tela mostra o motor',
      () async {
        await workspace.openPath(copy('${tmp.path}/abas/0.odt'));
        await waitScreen('a primeira aba');
        final (offset, cursor) = await scrollAndClick();
        final first = doc.currentTab!;
        for (var i = 1; i <= DocumentController.maxLoadedTabs; i++) {
          await workspace.openPath(copy('${tmp.path}/abas/$i.odt'));
          await waitScreen('a aba $i');
        }
        expect(first.engineId, isNull, reason: 'o limite a descarregou');

        trace('voltar à primeira');
        doc.activateTab(first);
        await waitScreen('a primeira reaberta');
        await until(
          () => (doc.cursor.top - cursor.top).abs() < 30,
          'o cursor de volta',
          seconds: 5,
          detail: () => '(cursor ${doc.cursor}, guardado $cursor)',
        );
        await settle();
        expect(scroll.offset, closeTo(offset, 2));
        expect(doc.cursorQuiet, isTrue, reason: 'ninguém mexeu ainda');
        expectScreenShowsEngine(doc, kit, paper: papelClaro);
        await closeAll();
      },
    );

    await scenario(
      'Dada a aba rolada, quando entro e saio do zen, então a rolagem é a '
      'mesma',
      () async {
        await workspace.openPath(copy('${tmp.path}/zen.odt'));
        await waitScreen('o documento');
        final (offset, _) = await scrollAndClick();
        trace('o zen');
        settings.zen = true;
        await settle();
        expect(scroll.offset, closeTo(offset, 2), reason: 'no zen');
        settings.zen = false;
        await settle();
        expect(scroll.offset, closeTo(offset, 2));
        expectScreenShowsEngine(doc, kit, paper: papelClaro);
        await closeAll();
      },
    );

    /// Um livro numa pasta temporária, com os capítulos [titles] (cópias do
    /// capítulo de teste) nos arquivos [files].
    String makeBook(String name, List<(String title, String file)> chapters) {
      final dir = '${tmp.path}/$name.psitobook';
      createBookDir(dir);
      var n = 0;
      writeBook(
        dir,
        Book(
          title: name,
          nodes: [
            for (final (title, file) in chapters)
              BookNode(
                id: 'c${n++}',
                kind: BookNodeKind.chapter,
                title: title,
                file: () {
                  copy('$dir/$file');
                  return file;
                }(),
              ),
          ],
        ),
      );
      return dir;
    }

    bool lockOf(String path) => LoLock.fileFor(path).existsSync();

    await scenario(
      'Dado um livro com um capítulo aberto e rolado, quando renomeio o '
      'capítulo, então o arquivo tem o nome novo, a trava velha não sobra, a '
      'aba está no mesmo lugar, e a rolagem voltou',
      () async {
        final dir = makeBook('Renomear', [
          ('Um', 'capitulos/001-um.odt'),
          ('Dois', 'capitulos/002-dois.odt'),
        ]);
        await workspace.openBook(dir);
        await waitScreen('o primeiro capítulo');
        workspace.openChapter(workspace.book.book!.find('c1')!.$1);
        await waitScreen('o segundo capítulo');
        workspace.openChapter(workspace.book.book!.find('c0')!.$1);
        await waitScreen('de volta ao primeiro');
        final (offset, _) = await scrollAndClick();
        final tab = doc.currentTab!, index = doc.tabs.indexOf(tab);
        final old = '$dir/capitulos/001-um.odt';
        expect(lockOf(old), isTrue, reason: 'o LibreOffice está com ele');

        trace('renomear');
        await workspace.renameChapter('c0', 'O Poço');
        await waitScreen('a aba reaberta');

        final now = '$dir/capitulos/001-o-poco.odt';
        expect(File(now).existsSync(), isTrue);
        expect(File(old).existsSync(), isFalse);
        expect(lockOf(old), isFalse, reason: 'a trava velha não sobra');
        expect(readBook(dir).find('c0')!.$1.file, 'capitulos/001-o-poco.odt');
        expect(doc.tabs.indexOf(tab), index);
        expect(doc.path, now);
        expect(scroll.offset, closeTo(offset, 2));
        expectScreenShowsEngine(doc, kit, paper: papelClaro);
      },
    );

    await scenario(
      'Dado o mesmo, com o capítulo modificado e "Salvar", então o arquivo '
      'novo tem o texto digitado',
      () async {
        final dir = workspace.book.dir!;
        workspace.onRenameUnsaved = (_) async => RenameUnsavedChoice.save;
        trace('digitar');
        for (final c in 'Digitadissimo '.split('')) {
          doc.insertText(c);
        }
        await until(() => doc.modified, 'o modificado');

        trace('renomear');
        await workspace.renameChapter('c0', 'A Poeira');
        await waitScreen('a aba reaberta');

        final now = '$dir/capitulos/001-a-poeira.odt';
        expect(doc.path, now);
        expect(readOdtContent(now), contains('Digitadissimo'));
        expect(File('$dir/capitulos/001-o-poco.odt').existsSync(), isFalse);
        await closeAll();
        await workspace.closeBook();
      },
    );

    await scenario(
      'Dada uma cópia de livro com os nomes velhos, quando abro, então os '
      'arquivos são acertados, e o compilar, a busca no livro e as metas '
      'continuam achando os capítulos',
      () async {
        final dir = makeBook('Velho', [
          ('Abertura', 'capitulos/001-capitulo-novo.odt'),
          ('O Poço', 'capitulos/002-capitulo-novo.odt'),
        ]);
        await workspace.openBook(dir);
        await waitScreen('o primeiro capítulo');
        expect(
          [for (final c in workspace.book.book!.chapters) c.file],
          ['capitulos/001-abertura.odt', 'capitulos/002-o-poco.odt'],
        );
        await until(
          () => workspace.book.writtenToday() != null,
          'a primeira contagem (as metas)',
        );

        trace('a busca no livro');
        final hits = await workspace.searchBook(const SearchQuery('capítulo'));
        expect(hits.chapters.length, 2, reason: 'os dois capítulos');

        trace('compilar');
        final out = '${tmp.path}/velho.odt';
        final r = await workspace.compileBook(
          CompileJob(kit),
          const CompileSettings(title: 'Velho', format: CompileFormat.odt),
          out,
        );
        expect(r.outcome, CompileOutcome.done);
        expect(File(out).lengthSync(), greaterThan(1000));
        await closeAll();
        await workspace.closeBook();
      },
    );

    await scenario(
      'Dado um capítulo aberto, quando o apago, então não sobra arquivo dele '
      'em capitulos/ depois de salvar outra aba',
      () async {
        final dir = makeBook('Apagar', [
          ('Um', 'capitulos/001-um.odt'),
          ('Dois', 'capitulos/002-dois.odt'),
        ]);
        await workspace.openBook(dir);
        await waitScreen('o primeiro capítulo');
        workspace.openChapter(workspace.book.book!.find('c1')!.$1);
        await waitScreen('o segundo');
        workspace.openChapter(workspace.book.book!.find('c0')!.$1);
        await waitScreen('o primeiro de novo');

        trace('apagar');
        expect(await workspace.removeChapter('c0'), isTrue);
        await waitScreen('a outra aba');
        doc.insertText('x');
        await until(() => doc.modified, 'o modificado');
        trace('salvar a outra');
        expect(await workspace.save(), isTrue);

        expect(File('$dir/capitulos/001-um.odt').existsSync(), isFalse);
        expect(File('$dir/lixeira/001-um.odt').existsSync(), isTrue);
        expect(
          Directory('$dir/capitulos')
              .listSync()
              .map((f) => f.uri.pathSegments.last)
              .where((n) => n.endsWith('.odt')),
          ['002-dois.odt'],
        );
        await closeAll();
        await workspace.closeBook();
      },
    );

    await closeAll();
    expect(failures, isEmpty, reason: failures.join('\n\n'));
  });
}
