// A Etapa 8 dos ajustes (B1 e B2, D-104) com o LibreOffice de verdade: a
// largura do painel arrastada (a página encolhe, e a tela mostra o motor; a
// largura volta ao reabrir), o Formatar largo com a interface em 150 % (a
// régua acompanha a página) e o tamanho do nome da cena no fichário.
//
// O arrastar é o do próprio Flutter (o tester): nada mexe no mouse nem no
// teclado da sessão. A tela confere pelo invariante (o que o motor pintou é o
// que o Dart mostra), sem capturar a tela.
//
// Os cenários rodam em sequência no mesmo motor (o LOK liga uma vez por
// processo). Um cenário que falha é anotado, e os outros seguem.
//
// Roda com `./test.sh --integracao` (abre uma janela). O perfil, o livro e as
// preferências são temporários: cópias, nunca um livro de verdade.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/docx_import.dart' show KitConverter;
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/style_patch.dart' show sceneStyleXml;
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/files/lo_lock.dart';
import 'package:psito_quill/src/files/recent_files.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/kit/lok/lok_quill_kit.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/organisms/binder_panel.dart';
import 'package:psito_quill/src/ui/organisms/document_view.dart';
import 'package:psito_quill/src/ui/organisms/inspector.dart';
import 'package:psito_quill/src/ui/organisms/ruler.dart';
import 'package:psito_quill/src/ui/panel_widths.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';
import 'package:psito_quill/src/ui/tokens/tokens.dart';

import '../test/support/harness.dart' show FakeFileDialogs, FakeAppWindow;
import 'support/engine_memory_clipboard.dart';
import 'support/screen_invariant.dart';

const papelClaro = 0xFFFFFF;

const scenesFodt =
    '''<?xml version="1.0" encoding="UTF-8"?>
<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0" office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.text">
 <office:styles>$sceneStyleXml</office:styles>
 <office:body><office:text>
  <text:p>A estrada vazia.</text:p>
  <text:p text:style-name="Cena">* * *</text:p>
  <text:p>O vento parou.</text:p>
 </office:text></office:body>
</office:document>
''';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Etapa 8: a largura dos painéis e o texto deles', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('quill-etapa8-');
    addTearDown(() => tmp.deleteSync(recursive: true));

    // Um livro de teste, com cópias do capítulo curto.
    final dir = '${tmp.path}/Teste.psitobook';
    createBookDir(dir);
    for (final base in ['001-abertura', '002-a-poeira']) {
      File('test/fixtures/capitulo-curto.odt')
          .copySync('$dir/capitulos/$base.odt');
    }
    writeBook(
      dir,
      Book(
        title: 'Livro de teste',
        nodes: [
          BookNode(
            id: 'a',
            kind: BookNodeKind.chapter,
            title: 'Abertura',
            file: 'capitulos/001-abertura.odt',
          ),
          BookNode(
            id: 'b',
            kind: BookNodeKind.chapter,
            title: 'A poeira',
            file: 'capitulos/002-a-poeira.odt',
            scenes: ['A estrada vazia', 'O vento parou'],
          ),
        ],
      ),
    );

    final profile = LoProfile(Directory('${tmp.path}/perfil'))
      ..ensureSettings(paperSchemes(builtInThemes));
    final kit = LokQuillKit(profile: profile);
    final doc = DocumentController(
      kit,
      clipboard: EngineMemoryClipboard(kit),
      deferOpenWork: true,
    );
    final preferences = File('${tmp.path}/preferencias.json');
    var settings = Settings(preferences)..useTheme('claro');
    final workspace = Workspace(
      doc: doc,
      recents: RecentFiles(File('${tmp.path}/recentes.json')),
      dialogs: FakeFileDialogs(),
      locks: LockInspector(profileUrl: profile.url),
    );
    final scroll = ScrollController();
    addTearDown(scroll.dispose);

    var step = '';
    Future<void> until(
      bool Function() test,
      String what, {
      int seconds = 60,
    }) async {
      step = what;
      final end = DateTime.now().add(Duration(seconds: seconds));
      while (!test()) {
        if (DateTime.now().isAfter(end)) fail('esperou demais: $what');
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    Future<void> settle([int ms = 800]) async {
      final end = DateTime.now().add(Duration(milliseconds: ms));
      while (DateTime.now().isBefore(end)) {
        await tester.pump(const Duration(milliseconds: 50));
      }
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

    final failures = <String>[];
    Future<void> scenario(String name, Future<void> Function() body) async {
      final watch = Stopwatch()..start();
      step = '';
      try {
        await body().timeout(
          const Duration(minutes: 2),
          onTimeout: () => fail('travou em: $step'),
        );
        debugPrint('E8 ✅ $name (${watch.elapsedMilliseconds} ms)');
      } on TestFailure catch (e) {
        failures.add('$name:\n${e.message}');
        debugPrint(
          'E8 ❌ $name (${watch.elapsedMilliseconds} ms)\n${e.message}',
        );
      }
    }

    Future<void> pumpApp() => tester.pumpWidget(
      QuillApp(
        workspace: workspace,
        settings: settings,
        window: FakeAppWindow(),
        showMemory: false,
        scrollController: scroll,
      ),
    );

    double widthOf(Type panel) => tester.getSize(find.byType(panel)).width;
    Finder handle(String panel) =>
        find.bySemanticsLabel('Largura do painel $panel');

    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    doc.start();
    await pumpApp();
    await until(() => doc.kitStatus != KitStatus.starting, 'o motor ligar');
    expect(doc.kitStatus, KitStatus.ready, reason: '${doc.message}');
    // O capítulo "A poeira" com duas cenas de verdade (o separador no estilo
    // "Cena"): o fichário lê as cenas do arquivo.
    File('${tmp.path}/cenas.fodt').writeAsStringSync(scenesFodt);
    var converted = false;
    unawaited(
      KitConverter(kit)
          .convert(
            '${tmp.path}/cenas.fodt',
            '$dir/capitulos/002-a-poeira.odt',
            'odt',
          )
          .then((ok) => converted = ok),
    );
    await until(() => converted, 'converter o capítulo das cenas');
    await workspace.openPath(dir);
    await settle(300);
    workspace.openChapter(workspace.book.book!.chapters.first);
    await waitScreen('o capítulo abrir');

    await scenario(
      'Dado um livro com um capítulo aberto e o fichário, quando arrasto a '
      'alça 120 px, então o fichário tem a largura nova, e a tela mostra o '
      'motor',
      () async {
        expect(widthOf(BinderPanel), 280);
        final page = widthOf(DocumentView);
        await tester.drag(handle('Fichário'), const Offset(120, 0));
        await settle(1200);
        expect(widthOf(BinderPanel), 400);
        expect(widthOf(DocumentView), closeTo(page - 120, 0.5));
        expect(preferences.readAsStringSync(), contains('"fichario": 400'));
        expectScreenShowsEngine(doc, kit, paper: papelClaro);
      },
    );

    await scenario(
      'Dado o mesmo, quando fecho o app e o abro de novo, então o fichário '
      'volta na largura arrastada',
      () async {
        await tester.pumpWidget(const SizedBox());
        await settle(300);
        settings.dispose();
        settings = Settings(preferences);
        await pumpApp();
        await waitScreen('o app de novo');
        // O app novo abre com o painel fechado: o livro já estava aberto.
        if (find.byType(BinderPanel).evaluate().isEmpty) {
          await tester.tap(find.text('Fichário').first);
          await settle(600);
        }
        expect(widthOf(BinderPanel), 400);
        expectScreenShowsEngine(doc, kit, paper: papelClaro);
      },
    );

    await scenario(
      'Dado o fichário com as cenas, então o nome da cena tem 14 px',
      () async {
        Focus.of(
          tester.element(
            find.descendant(
              of: find.byType(BinderPanel),
              matching: find.text('A poeira'),
            ),
          ),
        ).requestFocus();
        await settle(200);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await settle(400);
        final scene = find.descendant(
          of: find.byType(BinderPanel),
          matching: find.textContaining('A estrada vazia'),
        );
        expect(scene, findsOneWidget);
        final t = QuillTokens.of(tester.element(scene));
        expect(t.font.body.fontSize, 14);
        expect(tester.widget<Text>(scene).style!.fontSize, 14);
      },
    );

    await scenario(
      'Dado o Formatar arrastado para 480 e a interface em 150 %, então a '
      'tela mostra o motor, e a régua acompanha a página',
      () async {
        // Uma janela larga o bastante para caber 480 + a página a 150 %.
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1920, 1080);
        addTearDown(tester.view.reset);
        // Sem o painel da esquerda.
        await tester.tap(find.text('Fichário').first);
        settings
          ..uiScale = 1.5
          ..inspector = true
          ..ruler = true;
        await settle(1500);
        expect(widthOf(Inspector), 300);
        await tester.drag(handle('Formatar'), const Offset(-600, 0));
        await settle(2000);
        expect(widthOf(Inspector), panelMax);
        final ruler = tester.widget<HorizontalRuler>(
          find.byType(HorizontalRuler),
        );
        expect(
          ruler.viewport.value!.viewSize.width,
          closeTo(widthOf(DocumentView), 1),
          reason: 'a régua mede a área da página de agora',
        );
        expect(widthOf(HorizontalRuler), closeTo(widthOf(DocumentView), 25));
        final g = HRulerGeometry(ruler.viewport.value!, ruler.data!);
        expect(g.pageLeft, greaterThanOrEqualTo(-1));
        expectScreenShowsEngine(doc, kit, paper: papelClaro);
      },
    );

    workspace.onUnsaved = () async => UnsavedChoice.discard;
    while (doc.tabs.isNotEmpty) {
      await until(
        () => doc.docStatus != DocStatus.opening,
        'a aba da tela abrir',
      );
      final n = doc.tabs.length;
      await workspace.closeTab();
      await until(() => doc.tabs.length < n, 'fechar uma aba');
    }
    await settle(300);
    settings.dispose();
    expect(failures, isEmpty, reason: failures.join('\n\n'));
  });
}
