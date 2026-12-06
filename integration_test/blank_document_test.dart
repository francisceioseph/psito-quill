// O C1 (AJUSTES-ETAPA2): o texto digitado num documento novo tem de aparecer
// na tela. Cada cenário confere duas coisas pelos pixels do motor (sem
// capturar a tela): o invariante (o que o motor pintou numa vaga é o que o
// Dart mostra nela) e a tinta mostrada, que cresce depois de digitar.
//
// Os cenários rodam em sequência no mesmo motor (o LOK liga uma vez por
// processo). Um cenário que falha é anotado, e os outros seguem: o fim do
// teste lista todos os que falharam.
//
// Roda com `./test.sh --integracao` (abre uma janela). O perfil, os
// documentos e as preferências são temporários.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/files/lo_lock.dart';
import 'package:psito_quill/src/files/recent_files.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/kit/lok/lok_quill_kit.dart';
import 'package:psito_quill/src/kit/lok/vcl_keys.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import '../test/support/harness.dart' show FakeFileDialogs, FakeAppWindow;
import 'support/engine_memory_clipboard.dart';
import 'support/screen_invariant.dart';

/// O papel na tela, em 0xRRGGBB: o do tema claro e o do escuro (D-074).
const papelClaro = 0xFFFFFF;
const papelEscuro = 0x1E2025;
const papelSepia = 0xF4ECD8;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('C1: o texto digitado aparece no documento novo', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('quill-c1-');
    addTearDown(() => tmp.deleteSync(recursive: true));

    final profile = LoProfile(Directory('${tmp.path}/perfil'))
      ..ensureSettings(paperSchemes(builtInThemes));
    final kit = LokQuillKit(profile: profile);
    // A área de transferência na memória: o teste não toca na do sistema.
    final clipboard = EngineMemoryClipboard(kit);
    final doc = DocumentController(
      kit,
      clipboard: clipboard,
      deferOpenWork: true,
    );
    final dialogs = FakeFileDialogs();
    final settings = Settings(null)..useTheme('claro');
    final workspace = Workspace(
      doc: doc,
      recents: RecentFiles(File('${tmp.path}/recentes.json')),
      dialogs: dialogs,
      locks: LockInspector(profileUrl: profile.url),
    );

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

    // O passo em que o cenário está, para a falha dizer onde parou.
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
            doc.tiles.isNotEmpty,
        what,
      );
      await settle();
    }

    /// Os passos 2 a 6 do plano: a tinta antes, digitar como o app (um
    /// caractere de cada vez é uma tecla, D-076), a contagem de palavras,
    /// até 2 s pela tinta, e as duas conferências. A área visível é a mesma
    /// antes e depois (o texto entra no começo da página).
    Future<void> typeAndCheck({required int paper}) async {
      expectScreenShowsEngine(doc, kit, paper: paper);
      final before = inkOnScreen(doc, kit, paper: paper);
      final scroll = doc.scrollPosition;
      final words = doc.wordCount?.words ?? 0;
      trace('digitar');
      for (final c in 'Texto que precisa aparecer '.split('')) {
        doc.insertText(c);
      }
      await until(
        () => (doc.wordCount?.words ?? 0) >= words + 4,
        'a contagem de palavras',
        detail: () =>
            '(palavras ${doc.wordCount?.words}, antes $words; '
            'modificado ${doc.modified}; aba '
            '${doc.tabs.indexOf(doc.currentTab!)} de ${doc.tabs.length}; '
            'tinta ${inkOnScreen(doc, kit, paper: paper)}, antes $before)',
      );
      final end = DateTime.now().add(const Duration(seconds: 2));
      while (inkOnScreen(doc, kit, paper: paper) <= before &&
          DateTime.now().isBefore(end)) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await settle(300);
      expect(doc.scrollPosition, scroll, reason: 'a mesma área visível');
      expectScreenShowsEngine(doc, kit, paper: paper);
      final after = inkOnScreen(doc, kit, paper: paper);
      expect(
        after,
        greaterThan(before),
        reason:
            'a tinta na tela não cresceu: antes $before, depois $after '
            '(o motor tem ${kit.debugTiles(paper).fold(0, (s, t) => s + t.ink)})',
      );
    }

    Future<void> closeAll() async {
      // A EditorPage, ao montar, põe a janela de pergunta no onUnsaved: sem
      // ninguém para clicar, ela esperaria para sempre.
      workspace.onUnsaved = () async => UnsavedChoice.discard;
      while (doc.tabs.isNotEmpty) {
        // Uma aba que o limite fechou reabre ao voltar à tela, e o
        // closeTab ignora uma aba ainda abrindo.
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

    final failures = <String>[];
    Future<void> scenario(String name, Future<void> Function() body) async {
      final watch = Stopwatch()..start();
      step = '';
      try {
        // Um passo que espera para sempre vira uma falha com o lugar.
        await body().timeout(
          const Duration(minutes: 2),
          onTimeout: () => fail('travou em: $step'),
        );
        debugPrint('C1 ✅ $name (${watch.elapsedMilliseconds} ms)');
      } on TestFailure catch (e) {
        failures.add('$name:\n${e.message}');
        debugPrint(
          'C1 ❌ $name (${watch.elapsedMilliseconds} ms)\n${e.message}',
        );
      }
    }

    doc.start();
    await tester.pumpWidget(
      QuillApp(
        workspace: workspace,
        settings: settings,
        window: FakeAppWindow(),
        showMemory: false,
      ),
    );
    await until(() => doc.kitStatus != KitStatus.starting, 'o motor ligar');
    expect(doc.kitStatus, KitStatus.ready, reason: '${doc.message}');

    await scenario(
      'Dada a tela inicial com o dicionário pré-carregado, quando "Novo" e '
      'digito, então o texto aparece',
      () async {
        final dir = Directory(DocumentController.copyDir);
        bool left() => dir.listSync().any(
          (f) => f.path.endsWith(
            '${DocumentController.copyPrefixOfThisProcess}ortografia.fodt',
          ),
        );
        doc.preloadSpelling();
        await until(() => !left(), 'o motor carregar o dicionário');
        await workspace.newDocument();
        await waitScreen('o documento novo');
        await typeAndCheck(paper: papelClaro);
      },
    );

    await scenario(
      'Dado um documento novo intocado na tela, quando "Novo" de novo e '
      'digito, então o texto aparece',
      () async {
        await workspace.newDocument();
        await waitScreen('o documento intocado');
        final tabs = doc.tabs.length;
        await workspace.newDocument();
        await waitScreen('o documento que substitui');
        await until(() => doc.tabs.length == tabs, 'o intocado sair');
        await settle();
        await typeAndCheck(paper: papelClaro);
      },
    );

    await scenario(
      'Dado um documento aberto e modificado, quando "Novo" e digito, então o '
      'texto aparece',
      () async {
        expect(doc.modified, isTrue, reason: 'o do cenário anterior');
        await workspace.newDocument();
        await waitScreen('o documento novo');
        await typeAndCheck(paper: papelClaro);
      },
    );

    // Um arquivo salvo e intocado: fechá-lo de fundo não pergunta nem o traz
    // para a tela (um modificado viria para a tela antes de perguntar).
    final curto = File('test/fixtures/capitulo-curto.odt').absolute;
    String copia(String nome) => curto.copySync('${tmp.path}/$nome.odt').path;

    await scenario(
      'Dadas duas abas, quando fecho a de fundo e digito na da tela, então o '
      'texto aparece',
      () async {
        await closeAll();
        final a = copia('fundo');
        await workspace.openPath(a);
        await waitScreen('o arquivo A');
        await workspace.newDocument();
        await waitScreen('o documento novo B');
        final fundo = doc.tabs.firstWhere((t) => doc.tabPath(t) == a);
        trace('fechar a de fundo');
        expect(await workspace.closeTab(fundo), isTrue);
        await until(() => doc.tabs.length == 1, 'fechar a de fundo');
        await settle();
        expect(doc.path, isNull, reason: 'o B continua na tela');
        await typeAndCheck(paper: papelClaro);
      },
    );

    await scenario(
      'Dadas duas abas, quando vou e volto (A → B → A, sem esperar) e digito, '
      'então o texto aparece',
      () async {
        await workspace.newDocument();
        await waitScreen('a segunda aba');
        final a = doc.tabs.first, b = doc.tabs.last;
        doc.activateTab(a);
        doc.activateTab(b);
        doc.activateTab(a);
        await until(() => doc.currentTab == a, 'voltar à A');
        await waitScreen('a A na tela');
        await typeAndCheck(paper: papelClaro);
      },
    );

    await scenario(
      'Dadas nove abas, quando volto à primeira (reaberta) e digito, então o '
      'texto aparece',
      () async {
        await closeAll();
        for (var i = 1; i <= 9; i++) {
          await workspace.openPath(copia('aba-$i'));
          await waitScreen('a aba $i');
        }
        final primeira = doc.tabs.first;
        expect(primeira.engineId, isNull, reason: 'o limite a fechou no motor');
        doc.activateTab(primeira);
        await waitScreen('a primeira reaberta');
        await typeAndCheck(paper: papelClaro);
      },
    );

    await scenario(
      'Dado o tema escuro, quando "Novo" e digito, então o texto aparece',
      () async {
        await closeAll();
        settings.useTheme('escuro');
        await tester.pump();
        await workspace.newDocument();
        await waitScreen('o documento novo no escuro');
        await typeAndCheck(paper: papelEscuro);
      },
    );

    await scenario(
      'Dadas duas abas no tema claro, quando troco para o escuro e volto à de '
      'fundo, então o papel dela é o escuro, e o texto digitado aparece',
      () async {
        await closeAll();
        settings.useTheme('claro');
        await tester.pump();
        await workspace.newDocument();
        await waitScreen('a aba A');
        // Modificada, para o "Novo" seguinte não a substituir.
        // Com o espaço: sem ele, o "A" gruda na primeira palavra digitada
        // depois, e a contagem não sobe quanto o cenário espera.
        doc.insertText('A ');
        await until(
          () => doc.modified && doc.wordCount?.words == 1,
          'modificar a A',
        );
        await workspace.newDocument();
        await waitScreen('a aba B');
        settings.useTheme('escuro');
        await tester.pump();
        await settle();
        doc.activateTab(doc.tabs.first);
        await waitScreen('voltar à A');
        // Papel escuro: contada contra ele, a página quase não tem tinta;
        // contada contra o claro, a página inteira seria tinta.
        final contraEscuro = inkOnScreen(doc, kit, paper: papelEscuro);
        final contraClaro = inkOnScreen(doc, kit, paper: papelClaro);
        expect(
          contraEscuro,
          lessThan(contraClaro),
          reason:
              'o papel da A não é o escuro: tinta contra o escuro '
              '$contraEscuro, contra o claro $contraClaro',
        );
        await typeAndCheck(paper: papelEscuro);
      },
    );

    // A pendência do C1: o .uno:ChangeTheme vale por documento, e o claro e
    // o sépia são esquemas diferentes (o escuro usa o claro invertido).
    await scenario(
      'Dadas duas abas no tema claro, quando troco para o sépia e volto à de '
      'fundo, então o papel dela é o sépia',
      () async {
        await closeAll();
        settings.useTheme('claro');
        await tester.pump();
        await workspace.openPath(copia('papel-a'));
        await waitScreen('a aba A');
        await workspace.openPath(copia('papel-b'));
        await waitScreen('a aba B');
        settings.useTheme('sepia');
        await tester.pump();
        await settle();
        doc.activateTab(doc.tabs.first);
        await waitScreen('voltar à A');
        // O sépia fica perto do branco: só uma tolerância pequena separa.
        final contraSepia = inkOnScreen(
          doc,
          kit,
          paper: papelSepia,
          tolerance: 6,
        );
        final contraClaro = inkOnScreen(
          doc,
          kit,
          paper: papelClaro,
          tolerance: 6,
        );
        expect(
          contraSepia,
          lessThan(contraClaro),
          reason:
              'o papel da A não é o sépia: tinta contra o sépia '
              '$contraSepia, contra o claro $contraClaro',
        );
        settings.useTheme('claro');
        await tester.pump();
      },
    );

    // O passo que faltava (o relato do Francisco): o C1 não era a tela. O
    // colar do Quill usava o .uno:Paste quando o texto veio dele mesmo, e a
    // área de transferência do LOK é de cada documento: na aba nova, nada
    // entrava, e o documento ficava marcado como modificado. E o getClipboard
    // das vistas que existiam num fechamento volta vazio: aqui o capítulo
    // substitui o documento novo intocado (fecha um), como no app.
    await scenario(
      'Dado um capítulo aberto no lugar do documento novo, quando copio os '
      'parágrafos, abro uma aba nova e colo, então o texto aparece e fica no '
      'arquivo salvo',
      () async {
        await closeAll();
        settings.useTheme('claro');
        await tester.pump();
        await workspace.newDocument();
        await waitScreen('o documento novo intocado');
        final capitulo = copia('capitulo');
        await workspace.openPath(capitulo);
        await waitScreen('o capítulo');
        await until(() => doc.tabs.length == 1, 'o intocado sair');
        final words = doc.wordCount?.words ?? 0;
        expect(words, greaterThan(100), reason: 'o capítulo de teste');
        trace('copiar');
        doc.selectAll();
        await until(() => doc.hasSelection, 'selecionar tudo');
        doc.copy();
        await until(() => clipboard.text?.isNotEmpty ?? false, 'copiar');
        await workspace.newDocument();
        await waitScreen('a aba nova');
        expectScreenShowsEngine(doc, kit, paper: papelClaro);
        final before = inkOnScreen(doc, kit, paper: papelClaro);
        final scroll = doc.scrollPosition;
        trace('colar');
        await doc.paste();
        await until(
          () => (doc.wordCount?.words ?? 0) >= words,
          'o texto colado na contagem',
          seconds: 10,
          detail: () =>
              '(palavras ${doc.wordCount?.words} de $words; '
              'modificado ${doc.modified})',
        );
        // O cursor fica no fim do texto colado, e a vista o segue. A tinta se
        // compara na mesma área de antes: o cursor volta ao começo (Ctrl+Home).
        trace('voltar ao começo');
        doc.postKey(0, VclKey.home | VclKey.mod1);
        await until(() => doc.scrollPosition == scroll, 'a vista voltar');
        await settle();
        expectScreenShowsEngine(doc, kit, paper: papelClaro);
        expect(inkOnScreen(doc, kit, paper: papelClaro), greaterThan(before));
        trace('salvar');
        final salvo = '${tmp.path}/colado.odt';
        dialogs.saveAnswer = salvo;
        expect(await workspace.saveAs(), isTrue);
        // A mesma conta nos dois arquivos (não é a do LibreOffice).
        int wordsIn(String odt) =>
            (Process.runSync('unzip', ['-p', odt, 'content.xml']).stdout
                    as String)
                .replaceAll(RegExp(r'<[^>]+>'), ' ')
                .split(RegExp(r'\s+'))
                .where((w) => w.isNotEmpty)
                .length;
        // A prova forte é a contagem do motor, acima. Aqui, que o arquivo não
        // sai em branco (o relato): quase todas as palavras do capítulo. Os
        // dois XML são gravados de jeitos diferentes, então não exatas.
        expect(
          wordsIn(salvo),
          greaterThanOrEqualTo(wordsIn(capitulo) * 0.95),
          reason: 'o arquivo salvo tem o texto do capítulo',
        );
      },
    );

    await scenario(
      'Dado um trecho copiado de um capítulo, quando fecho o capítulo e colo '
      'na outra aba, então o texto aparece',
      () async {
        await closeAll();
        final capitulo = copia('capitulo-fechado');
        await workspace.openPath(capitulo);
        await waitScreen('o capítulo');
        final words = doc.wordCount?.words ?? 0;
        trace('copiar');
        doc.selectAll();
        await until(() => doc.hasSelection, 'selecionar tudo');
        doc.copy();
        await until(() => clipboard.text?.isNotEmpty ?? false, 'copiar');
        await workspace.newDocument();
        await waitScreen('a aba nova');
        final fonte = doc.tabs.firstWhere((t) => doc.tabPath(t) == capitulo);
        trace('fechar o capítulo');
        expect(await workspace.closeTab(fonte), isTrue);
        await until(() => doc.tabs.length == 1, 'fechar o capítulo');
        await settle();
        final before = inkOnScreen(doc, kit, paper: papelClaro);
        final scroll = doc.scrollPosition;
        trace('colar');
        await doc.paste();
        await until(
          () => (doc.wordCount?.words ?? 0) >= words,
          'o texto colado na contagem',
          seconds: 10,
          detail: () => '(palavras ${doc.wordCount?.words} de $words)',
        );
        doc.postKey(0, VclKey.home | VclKey.mod1);
        await until(() => doc.scrollPosition == scroll, 'a vista voltar');
        await settle();
        expectScreenShowsEngine(doc, kit, paper: papelClaro);
        expect(inkOnScreen(doc, kit, paper: papelClaro), greaterThan(before));
      },
    );

    // O relato inteiro, com um livro de verdade: abrir o .psitobook, o
    // capítulo no lugar do documento novo, copiar, colar numa aba nova,
    // salvar, fechar e abrir de novo.
    await scenario(
      'Dado um livro aberto, quando copio os parágrafos de um capítulo, colo '
      'numa aba nova, salvo, fecho e abro de novo, então o texto está lá',
      () async {
        await closeAll();
        final dir = '${tmp.path}/Livro.psitobook';
        createBookDir(dir);
        curto.copySync('$dir/capitulos/001-um.odt');
        writeBook(
          dir,
          Book(
            title: 'Livro',
            nodes: [
              BookNode(
                id: 'um',
                kind: BookNodeKind.chapter,
                title: 'Um',
                file: 'capitulos/001-um.odt',
              ),
            ],
          ),
        );
        await workspace.newDocument();
        await waitScreen('o documento novo intocado');
        trace('abrir o livro');
        expect(await workspace.openBook(dir), isNull);
        workspace.openChapter(workspace.book.book!.chapters.first);
        await until(
          () => doc.path == '$dir/capitulos/001-um.odt' && doc.tabs.length == 1,
          'o capítulo no lugar do novo',
        );
        await waitScreen('o capítulo');
        final words = doc.wordCount?.words ?? 0;
        trace('copiar');
        doc.selectAll();
        await until(() => doc.hasSelection, 'selecionar tudo');
        doc.copy();
        await until(() => clipboard.text?.isNotEmpty ?? false, 'copiar');
        await workspace.newDocument();
        await waitScreen('a aba nova');
        trace('colar');
        await doc.paste();
        await until(
          () => (doc.wordCount?.words ?? 0) >= words,
          'o texto colado na contagem',
          seconds: 10,
          detail: () => '(palavras ${doc.wordCount?.words} de $words)',
        );
        trace('salvar');
        final salvo = '${tmp.path}/do-livro.odt';
        dialogs.saveAnswer = salvo;
        expect(await workspace.saveAs(), isTrue);
        trace('fechar e abrir de novo');
        final n = doc.tabs.length;
        await workspace.closeTab();
        await until(() => doc.tabs.length < n, 'fechar a aba');
        await workspace.openPath(salvo);
        await until(() => doc.path == salvo, 'abrir de novo');
        await waitScreen('o arquivo salvo');
        await until(
          () => (doc.wordCount?.words ?? 0) >= words,
          'as palavras no arquivo reaberto',
          seconds: 10,
          detail: () => '(palavras ${doc.wordCount?.words} de $words)',
        );
        expectScreenShowsEngine(doc, kit, paper: papelClaro);
        await closeAll();
        await workspace.closeBook();
      },
    );

    await closeAll();
    expect(failures, isEmpty, reason: failures.join('\n\n'));
  });
}
