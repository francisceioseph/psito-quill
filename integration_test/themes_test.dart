// A Etapa 9 dos ajustes (C9.1, C9.4, C9.5, D-105) com o LibreOffice de
// verdade: o botão escuro troca o papel do motor, o Clássico 97 escuro mostra
// o texto, o modo sistema troca o papel uma vez, e o tamanho da imagem e a cor
// da página funcionam no Clássico.
//
// Nada mexe no mouse, no teclado ou no tema do sistema da sessão: o brilho do
// sistema é o `platformBrightnessTestValue` do Flutter. Os cenários rodam em
// sequência no mesmo motor; um que falha é anotado, e os outros seguem.
//
// Roda com `./test.sh --integracao` (abre uma janela). O perfil, as
// preferências e o documento são cópias temporárias.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/files/lo_lock.dart';
import 'package:psito_quill/src/files/recent_files.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/kit/lok/lok_quill_kit.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/atoms/w_button.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';
import 'package:psito_quill/src/ui/tokens/tokens.dart';

import '../test/support/harness.dart' show FakeFileDialogs, FakeAppWindow;
import 'support/engine_memory_clipboard.dart';
import 'support/screen_invariant.dart';

/// Uma imagem PNG de 8×8 px, cinza.
const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAAAAADhZOFXAAAADklEQVR4nGNogAIGyhgAgIQgAQ2AJGEAAAAASUVORK5CYII=';

int _paperOf(String themeId) =>
    themeById(themeId).colors.paper.toARGB32() & 0xFFFFFF;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Etapa 9: os temas, o papel e o Clássico 97', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('quill-etapa9-');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final file = File('${tmp.path}/capitulo.odt')
      ..writeAsBytesSync(
        File('test/fixtures/capitulo-curto.odt').readAsBytesSync(),
      );

    final profile = LoProfile(Directory('${tmp.path}/perfil'))
      ..ensureSettings(paperSchemes(builtInThemes));
    final kit = LokQuillKit(profile: profile);
    final doc = DocumentController(
      kit,
      clipboard: EngineMemoryClipboard(kit),
      deferOpenWork: true,
    );
    final settings = Settings(File('${tmp.path}/preferencias.json'))
      ..useTheme('sepia');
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

    Future<void> settle([int ms = 1500]) async {
      final end = DateTime.now().add(Duration(milliseconds: ms));
      while (DateTime.now().isBefore(end)) {
        await tester.pump(const Duration(milliseconds: 50));
      }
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
        debugPrint('E9 ✅ $name (${watch.elapsedMilliseconds} ms)');
      } on TestFailure catch (e) {
        failures.add('$name:\n${e.message}');
        debugPrint(
          'E9 ❌ $name (${watch.elapsedMilliseconds} ms)\n${e.message}',
        );
      }
    }

    String themeOnScreen() =>
        QuillTokens.of(tester.element(find.byType(Scaffold).first)).id;

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1500, 1000);
    addTearDown(tester.view.reset);
    tester.platformDispatcher
      ..localesTestValue = [const Locale('pt', 'BR')]
      ..platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    final changes = <String>[];
    final sub = kit.events.listen((e) {
      if (e is OtherKitEvent && e.payload.contains('ChangeTheme')) {
        changes.add(e.payload);
      }
    });
    addTearDown(sub.cancel);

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
    await workspace.openPath(file.path);
    await until(
      () =>
          doc.docStatus == DocStatus.open &&
          doc.currentTab?.engineId != null &&
          doc.tiles.isNotEmpty &&
          scroll.hasClients,
      'o capítulo abrir',
    );
    await settle();

    await scenario(
      'Dado o Sépia claro com um capítulo aberto, quando aperto o botão '
      'escuro, então o tema é o Sépia escuro e o papel do motor escurece',
      () async {
        expect(themeOnScreen(), 'sepia');
        final light = kit.debugTilesLuma();
        await tester.tap(
          find.widgetWithIcon(WToggle, Symbols.dark_mode_rounded),
        );
        await settle(2500);
        expect(themeOnScreen(), 'sepiaEscuro');
        expect(kit.debugTilesLuma(), lessThan(light - 40));
        expectScreenShowsEngine(doc, kit, paper: _paperOf('sepiaEscuro'));
      },
    );

    await scenario(
      'Dado o Clássico 97 escuro, então o papel é o do escuro e um texto '
      'digitado aparece',
      () async {
        settings.useTheme('classico97Escuro');
        await settle(2500);
        expect(themeOnScreen(), 'classico97Escuro');
        final before = inkOnScreen(
          doc,
          kit,
          paper: _paperOf('classico97Escuro'),
        );
        doc.insertText(' Mais um texto digitado no escuro.');
        await settle(2000);
        expect(
          inkOnScreen(doc, kit, paper: _paperOf('classico97Escuro')),
          greaterThan(before),
        );
        expectScreenShowsEngine(doc, kit, paper: _paperOf('classico97Escuro'));
      },
    );

    await scenario(
      'Dado o modo sistema, quando o sistema escurece, então o papel troca '
      'uma vez e a tela mostra o motor',
      () async {
        settings
          ..useTheme('claro')
          ..themeMode = QuillThemeMode.sistema;
        await settle(2500);
        expect(themeOnScreen(), 'claro');
        changes.clear();
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        await settle(2500);
        expect(themeOnScreen(), 'escuro');
        expect(changes, hasLength(1), reason: '$changes');
        expectScreenShowsEngine(doc, kit, paper: _paperOf('escuro'));
        tester.platformDispatcher.platformBrightnessTestValue =
            Brightness.light;
        await settle(1500);
      },
    );

    settings.useTheme('classico97');
    await settle(2500);

    await scenario(
      'Dado o Clássico 97 e uma imagem escolhida, quando mudo a largura, '
      'então o motor muda a imagem',
      () async {
        final png = File('${tmp.path}/ponto.png')
          ..writeAsBytesSync(base64Decode(_png));
        doc.insertImage(png.path);
        await until(() => doc.graphic != null, 'a imagem selecionada');
        await until(() => doc.graphicSizeCm != null, 'o tamanho da imagem');
        final before = doc.graphicSizeCm!.width;
        doc.setGraphicSizeCm(width: before + 1, keepRatio: true);
        await until(
          () => (doc.graphicSizeCm!.width - (before + 1)).abs() < 0.1,
          'a largura nova',
        );
      },
    );

    await scenario(
      'Dado o Clássico 97, quando escolho a cor da página, então a cópia diz '
      'a cor nova',
      () async {
        doc.setPageColor(0xFFF5E0);
        await until(
          () => doc.snapshot.page.pageColor == 0xFFF5E0,
          'a cópia dizer a cor da página',
        );
      },
    );

    workspace.onUnsaved = () async => UnsavedChoice.discard;
    while (doc.tabs.isNotEmpty) {
      await until(() => doc.docStatus != DocStatus.opening, 'a aba abrir');
      final n = doc.tabs.length;
      await workspace.closeTab();
      await until(() => doc.tabs.length < n, 'fechar uma aba');
    }
    await settle(300);
    settings.dispose();
    expect(failures, isEmpty, reason: failures.join('\n\n'));
  });
}
