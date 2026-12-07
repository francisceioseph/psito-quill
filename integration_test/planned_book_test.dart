// A Etapa 13 (o livro planejado) com o LibreOffice de verdade: as notas em
// .md migram para ODT e abrem numa aba; a ligação quill: abre a nota
// ligada; o rascunho promovido leva o texto para capitulos/ e entra no
// compilar; e o importador traz a referência, as notas, as batidas e o
// instantâneo. A tela confere pelo invariante (D-097), sem capturar a tela.
//
// Os cenários rodam em sequência no mesmo motor (o LOK liga uma vez por
// processo). Um cenário que falha é anotado, e os outros seguem.
//
// Roda com `./test.sh --integracao` (abre uma janela). O perfil, os livros
// e as preferências são temporários: livros montados aqui e a pasta de
// exemplo test/fixtures/projeto copiada, nunca um livro de verdade.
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
import 'package:psito_quill/src/book/project_import.dart';
import 'package:psito_quill/src/book/snapshots.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/fodt.dart';
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/files/lo_lock.dart';
import 'package:psito_quill/src/files/recent_files.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/kit/lok/lok_quill_kit.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import '../test/support/harness.dart' show FakeFileDialogs, FakeAppWindow;
import 'support/engine_memory_clipboard.dart';
import 'support/screen_invariant.dart';

const papelClaro = 0xFFFFFF;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Etapa 13: o livro planejado', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('quill-etapa13-');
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
    final total = Stopwatch()..start();

    var step = '';
    void trace(String s) => step = s;
    Future<void> until(
      bool Function() test,
      String what, {
      int seconds = 60,
    }) async {
      trace(what);
      final end = DateTime.now().add(Duration(seconds: seconds));
      while (!test()) {
        if (DateTime.now().isAfter(end)) fail('esperou demais: $what');
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    Future<void> settle([int ms = 800]) =>
        tester.pump(Duration(milliseconds: ms));

    /// Espera um Future de verdade (o motor, o isolate) com quadros.
    Future<T> wait<T>(Future<T> f, String what) async {
      trace(what);
      T? value;
      var done = false;
      f.then((v) {
        value = v;
        done = true;
      });
      await until(() => done, what);
      return value as T;
    }

    Future<void> waitScreen(String what) async {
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

    /// O texto do documento da tela, pelo motor (a cópia da busca).
    Future<List<String>> screenText() async {
      final copy = await wait(doc.searchCopy(fresh: true), 'a cópia da tela');
      return odfBodyTexts(File(copy!).readAsStringSync()).toList();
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
        debugPrint('E13 ✅ $name (${watch.elapsedMilliseconds} ms)');
      } on TestFailure catch (e) {
        failures.add('$name:\n${e.message}');
        debugPrint(
          'E13 ❌ $name (${watch.elapsedMilliseconds} ms)\n${e.message}',
        );
      }
    }

    Future<void> closeAll() async {
      workspace.onUnsaved = () async => UnsavedChoice.discard;
      while (doc.tabs.isNotEmpty) {
        await until(() => doc.docStatus != DocStatus.opening, 'a aba abrir');
        final n = doc.tabs.length;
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

    /// Um livro novo em [name], com um capítulo pelo motor.
    Future<String> newBook(String name, {String chapter = 'Um'}) async {
      final dir = '${tmp.path}/$name.psitobook';
      createBookDir(dir);
      final file = chapterFileName('001', chapter);
      expect(
        await wait(
          KitConverter(kit).convert('', '$dir/$file', 'odt'),
          'o capítulo',
        ),
        isTrue,
      );
      writeBook(
        dir,
        Book(
          title: name,
          nodes: [
            BookNode(
              id: 'c1',
              kind: BookNodeKind.chapter,
              title: chapter,
              file: file,
            ),
          ],
        ),
      );
      return dir;
    }

    await scenario(
      'Dada uma cópia de livro com notas .md, quando abro, então elas migram, '
      'e uma abre numa aba com o texto certo na tela',
      () async {
        final dir = await newBook('Notas');
        Directory('$dir/notas').createSync();
        File('$dir/notas/ana.md').writeAsStringSync(
          '---\nnome: Ana Ruiz\ntipo: personagem\napelidos: Ana\n---\n'
          '# Ana Ruiz\n\nMora com **[[Teo]]** perto do poço.\n\n- forte\n- calada\n',
        );
        File('$dir/notas/teo.md')
            .writeAsStringSync('---\nnome: Teo\n---\nIrmão de [[Ana]].');
        await wait(workspace.openBook(dir), 'abrir o livro');
        await waitScreen('o capítulo');
        final notes = readBook(dir).notes;
        expect(notes.map((n) => n.name).toSet(), {'Ana Ruiz', 'Teo'});
        expect(File('$dir/lixeira/ana.md').existsSync(), isTrue);
        final ana = notes.firstWhere((n) => n.name == 'Ana Ruiz');
        // O ODT do motor guarda o link (a sonda e13-link).
        expect(
          readOdtContent('$dir/${ana.file}'),
          contains('quill:nota/${notes.firstWhere((n) => n.name == 'Teo').id}'),
        );
        workspace.openNote(workspace.book.noteById(ana.id)!);
        await waitScreen('a nota da Ana');
        expect(await screenText(), [
          'Ana Ruiz',
          'Mora com Teo perto do poço.',
          'forte',
          'calada',
        ]);
        expectScreenShowsEngine(doc, kit, paper: papelClaro);
      },
    );

    await scenario(
      'Dada uma nota com uma ligação, quando dou Ctrl+clique nela, então a '
      'nota ligada abre',
      () async {
        // A nota da Ana está na tela: leva o cursor ao "Teo" (a busca) e o
        // motor diz o link do cursor (D-076).
        final hits = await wait(
          doc.searchText(const SearchQuery('Teo')),
          'achar o Teo',
        );
        expect(hits.hits, isNotEmpty);
        doc.goToHit(hits.hits.first);
        await until(
          () => doc.link?.url.startsWith('quill:nota/') ?? false,
          'o link no cursor',
        );
        final teo = workspace.book.book!.notes.firstWhere(
          (n) => n.name == 'Teo',
        );
        // O Ctrl+clique chama o onLinkClicked com o link do cursor.
        doc.onLinkClicked!(doc.link!);
        await waitScreen('a nota do Teo');
        expect(doc.path, '${workspace.book.dir}/${teo.file}');
        await closeAll();
        await wait(workspace.closeBook(), 'fechar o livro');
      },
    );

    await scenario(
      'Dado um rascunho com texto digitado, quando o promovo, então o arquivo '
      'em capitulos/ tem o texto, e o compilar o inclui',
      () async {
        final dir = await newBook('Rascunhos');
        await wait(workspace.openBook(dir), 'abrir o livro');
        await waitScreen('o capítulo');
        final draft = await wait(
          workspace.newDraft('O fim na torre'),
          'o rascunho',
        );
        expect(draft, isNotNull);
        await waitScreen('o rascunho');
        for (final c in 'Ela sobe sozinha.'.split('')) {
          doc.insertText(c);
        }
        await until(() => doc.modified, 'o rascunho modificado');
        workspace.onUnsaved = () async => UnsavedChoice.save;
        expect(
          await wait(
            workspace.promoteDraft(draft!.id, afterId: 'c1'),
            'promover',
          ),
          isTrue,
        );
        await waitScreen('a aba reaberta');
        const file = 'capitulos/002-o-fim-na-torre.odt';
        expect(doc.path, '$dir/$file');
        expect(
          odfBodyTexts(readOdtContent('$dir/$file')!).join(' '),
          contains('Ela sobe sozinha.'),
        );
        final out = '${tmp.path}/rascunhos.odt';
        final r = await wait(
          workspace.compileBook(
            CompileJob(kit),
            const CompileSettings(
              title: 'Rascunhos',
              format: CompileFormat.odt,
            ),
            out,
          ),
          'compilar',
        );
        expect(r.outcome, CompileOutcome.done);
        expect(
          odfBodyTexts(readOdtContent(out)!).join(' '),
          contains('Ela sobe sozinha.'),
        );
        await closeAll();
        await wait(workspace.closeBook(), 'fechar o livro');
      },
    );

    await scenario(
      'Dado o importador numa pasta de exemplo, então o livro ganha a '
      'referência, as notas, as batidas e o instantâneo',
      () async {
        final dir = await newBook('Importado', chapter: 'O Poço');
        final project = '${tmp.path}/projeto';
        Directory(project).createSync();
        for (final f in Directory(
          'test/fixtures/projeto',
        ).listSync().whereType<File>()) {
          f.copySync('$project/${f.uri.pathSegments.last}');
        }
        await wait(workspace.openBook(dir), 'abrir o livro');
        await waitScreen('o capítulo');
        final plan = projectPlanOf(project, workspace.book.book!);
        for (final i in plan.items) {
          if (i.kind == ImportKind.oldVersion) i.chapterId = 'c1';
        }
        final r = await wait(workspace.importProject(plan.items), 'importar');
        expect(r.ok, isTrue);
        final book = readBook(dir);
        expect(book.references.single.title, 'A Bíblia do mundo');
        expect(book.notes, hasLength(12));
        // "Cap 2 – O Poço" acha o capítulo pelo título.
        expect(book.findAny('c1')!.beats, hasLength(3));
        expect(
          listSnapshots(dir, 'c1').map((s) => s.name),
          containsAll(['antes de importar', 'cap-03-v1.docx']),
        );
        final bible = book.references.single;
        expect(
          odfBodyTexts(readOdtContent('$dir/${bible.file}')!).first,
          'A Bíblia do mundo',
        );
        await closeAll();
        await wait(workspace.closeBook(), 'fechar o livro');
      },
    );

    await closeAll();
    debugPrint('E13 tempo total: ${total.elapsedMilliseconds} ms');
    expect(failures, isEmpty, reason: failures.join('\n\n'));
  });
}
