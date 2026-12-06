// A Etapa 7 dos ajustes (M5, B4, B5, D-102) com o LibreOffice de verdade: o
// Tab e o Backspace que recuam (e a fila: a, Tab, b sem pausa), as tabulações
// pela régua (os pontinhos ficam, a medida é a do recuo), o "Copiar o
// caminho" na área do sistema e as abas arrastadas. A tela confere pelo
// invariante (o que o motor pintou é o que o Dart mostra), sem capturar a
// tela.
//
// Este teste USA A ÁREA DE TRANSFERÊNCIA DE QUEM O RODA, só no "Copiar o
// caminho" (como o clipboard_test). Nada mexe no mouse nem no teclado da
// sessão: as teclas são do próprio Flutter (o tester).
//
// Os cenários rodam em sequência no mesmo motor (o LOK liga uma vez por
// processo). Um cenário que falha é anotado, e os outros seguem.
//
// Roda com `./test.sh --integracao` (abre uma janela). O perfil, os
// documentos e as preferências são temporários: cópias, nunca um livro de
// verdade.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/docx_import.dart' show KitConverter;
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/files/lo_lock.dart';
import 'package:psito_quill/src/files/recent_files.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/kit/lok/lok_quill_kit.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/organisms/doc_tabs.dart';
import 'package:psito_quill/src/ui/organisms/ruler.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import '../test/support/harness.dart' show FakeFileDialogs, FakeAppWindow;
import 'support/fodt_body.dart';
import 'support/screen_invariant.dart';

const papelClaro = 0xFFFFFF;

/// O documento da sonda m5 (os três recuos e as duas tabulações).
const fixture =
    'packages/psito_quill_kit/linux/tools/roteiros/dados/m5-recuos.fodt';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Etapa 7: o Tab que recua, a régua das tabulações e as abas', (
    tester,
  ) async {
    final tmp = Directory.systemTemp.createTempSync('quill-etapa7-');
    addTearDown(() => tmp.deleteSync(recursive: true));

    final profile = LoProfile(Directory('${tmp.path}/perfil'))
      ..ensureSettings(paperSchemes(builtInThemes));
    final kit = LokQuillKit(profile: profile);
    // A área de verdade (o "Copiar o caminho" a escreve).
    final doc = DocumentController(kit, deferOpenWork: true);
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

    Future<T> done<T>(Future<T> future, String what) async {
      var finished = false;
      late T value;
      unawaited(
        future.then((v) {
          value = v;
          finished = true;
        }),
      );
      await until(() => finished, what);
      return value;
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

    final failures = <String>[];
    Future<void> scenario(String name, Future<void> Function() body) async {
      final watch = Stopwatch()..start();
      step = '';
      try {
        await body().timeout(
          const Duration(minutes: 3),
          onTimeout: () => fail('travou em: $step'),
        );
        debugPrint('E7 ✅ $name (${watch.elapsedMilliseconds} ms)');
      } on TestFailure catch (e) {
        failures.add('$name:\n${e.message}');
        debugPrint(
          'E7 ❌ $name (${watch.elapsedMilliseconds} ms)\n${e.message}',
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

    // O documento da sonda em ODT, pelo motor; uma cópia nova por cenário.
    final odt = '${tmp.path}/m5-recuos.odt';
    expect(
      await done(
        KitConverter(kit).convert(File(fixture).absolute.path, odt, 'odt'),
        'converter o documento',
      ),
      isTrue,
    );
    var copies = 0;
    String copy() => File(odt).copySync('${tmp.path}/doc-${copies++}.odt').path;

    /// A cópia FODT nova do documento da tela (o recuo é o do motor, não o
    /// de uma contagem velha).
    Future<String> fodt() async {
      trace('a cópia do documento');
      doc.endTextSearch();
      final path = await done(doc.searchCopy(), 'a cópia FODT');
      expect(path, isNotNull, reason: 'a cópia FODT');
      return File(path!).readAsStringSync();
    }

    /// O bloco do estilo do parágrafo que começa por [text].
    String styleOf(String xml, String text) {
      final p = RegExp(
        '<text:p text:style-name="([^"]+)">(?:<[^>]+>)*${RegExp.escape(text)}',
      ).firstMatch(xml);
      expect(p, isNotNull, reason: 'o parágrafo "$text"');
      final name = p![1]!;
      final s = RegExp(
        '<style:style style:name="${RegExp.escape(name)}"[^>]*>([\\s\\S]*?)</style:style>',
      ).firstMatch(xml);
      return s?[0] ?? '';
    }

    FodtParagraph para(String xml, String starts) => fodtParagraphs(xml)
        .firstWhere(
          (p) => p.text.startsWith(starts),
          orElse: () => fail('sem "$starts"'),
        );

    /// Leva o cursor ao começo da linha do parágrafo [i] (Alfa é o 0) e
    /// espera o motor dizer onde ele está.
    Future<void> lineStart(int i) async {
      trace('o cursor no parágrafo $i');
      doc.uno('.uno:GoToStartOfDoc');
      await settle(300);
      final top = doc.cursor.top;
      for (var k = 0; k < i; k++) {
        doc.uno('.uno:GoDown');
      }
      doc.uno('.uno:GoToStartOfLine');
      await until(
        () => (doc.cursor.top - (top + i * doc.cursor.height)).abs() < 120,
        'o cursor no parágrafo $i',
        detail: () => '(${doc.cursor}, topo $top)',
      );
      await settle();
    }

    Future<void> key(LogicalKeyboardKey k, {bool shift = false}) async {
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(k);
      if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    }

    Future<void> open() async {
      await workspace.openPath(copy());
      await waitScreen('o documento');
    }

    await scenario(
      'Dado um parágrafo com texto, quando ponho o cursor no começo e aperto '
      'Tab, então a cópia tem a primeira linha recuada à mão, e não um '
      'caractere de tabulação; o Ctrl+Z desfaz num passo',
      () async {
        await open();
        await lineStart(0);
        await key(LogicalKeyboardKey.tab);
        await settle();
        var xml = await fodt();
        expect(para(xml, 'Alfa').text, isNot(contains('\t')));
        expect(styleOf(xml, 'Alfa'), contains('fo:text-indent="1.25'));
        expectScreenShowsEngine(doc, kit, paper: papelClaro);

        trace('desfazer');
        doc.undo();
        await settle();
        xml = await fodt();
        expect(styleOf(xml, 'Alfa'), isNot(contains('fo:text-indent')));
        await closeAll();
      },
    );

    await scenario(
      'Dado o mesmo, quando aperto Backspace, então o recuo sai; num '
      'parágrafo do estilo com recuo, o Backspace junta com o de cima',
      () async {
        await open();
        await lineStart(1); // Beta: o recuo esquerdo de 2 cm à mão
        await key(LogicalKeyboardKey.backspace);
        await settle();
        var xml = await fodt();
        expect(
          styleOf(xml, 'Beta'),
          isNot(contains('fo:margin-left="2cm"')),
          reason: 'um Backspace tira um passo do recuo',
        );
        expect(
          fodtParagraphs(xml).where((p) => p.text.startsWith('Alfa')),
          hasLength(1),
          reason: 'e não juntou com o Alfa',
        );
        // O Gama tem a primeira linha do estilo (Romance): o Backspace junta.
        await lineStart(2);
        await key(LogicalKeyboardKey.backspace);
        await settle();
        xml = await fodt();
        expect(
          fodtParagraphs(xml).map((p) => p.text),
          anyElement(contains('Beta com o recuo esquerdo de 2 cm a mao.Gama')),
          reason: 'o recuo do estilo não é "à mão": junta, como a tecla',
        );
        await closeAll();
      },
    );

    await scenario(
      'Quando digito "a", Tab e "b" sem pausa no começo de um parágrafo, '
      'então o texto é "a\\tb" (a fila: a macro espera o que veio antes)',
      () async {
        await open();
        await lineStart(0);
        doc.insertText('a');
        await key(LogicalKeyboardKey.tab);
        doc.insertText('b');
        await settle(1200);
        final xml = await fodt();
        expect(para(xml, 'a').text, startsWith('a\tb'));
        expect(styleOf(xml, 'a'), isNot(contains('fo:text-indent')));
        await closeAll();
      },
    );

    Future<HRulerGeometry> geometry() async {
      final ruler = tester.widget<HorizontalRuler>(
        find.byType(HorizontalRuler),
      );
      return HRulerGeometry(ruler.viewport.value!, ruler.data!);
    }

    /// Clica na régua a [cm] da margem esquerda.
    Future<void> clickRuler(double cm) async {
      final g = await geometry();
      final box = tester.getTopLeft(find.byType(HorizontalRuler));
      await tester.tapAt(box + Offset(g.marginLeft + cm * g.pxPerCm, 12));
      await tester.pump(const Duration(milliseconds: 400));
    }

    await scenario(
      'Dado um parágrafo com uma tabulação com pontinhos, quando ponho outra '
      'pela régua, então os pontinhos continuam',
      () async {
        await open();
        await lineStart(3); // Delta: 6 cm, com pontinhos
        await until(
          () =>
              doc.ruler?.tabs.any((t) => (t.position - 6000).abs() < 30) ??
              false,
          'a régua do Delta',
        );
        await clickRuler(9);
        await settle();
        final xml = await fodt();
        final style = styleOf(xml, 'Delta');
        // 9 cm, com a folga do arredondamento do motor (8,999).
        expect(
          style,
          matches(RegExp(r'style:position="(8\.99\d*|9)(\.0+)?cm"')),
        );
        expect(style, contains('style:leader-text="."'));
        expect(style, contains('style:position="6'));
        await closeAll();
      },
    );

    await scenario(
      'Dado um parágrafo com recuo de 2 cm, quando clico na régua em 5 cm, '
      'então a tabulação fica em 5 cm na página (3 cm do recuo), e a régua '
      'a desenha ali',
      () async {
        await open();
        await lineStart(1); // Beta: recuo de 2 cm
        await until(
          () => (doc.paragraphIndents['left'] ?? 0) > 1.9,
          'o recuo na régua',
        );
        await clickRuler(5);
        await settle();
        final xml = await fodt();
        // 3 cm do recuo, a folga de 0,1 mm de o motor dar o recuo em polegadas.
        expect(
          styleOf(xml, 'Beta'),
          matches(RegExp(r'style:position="(2\.9[5-9]\d*|3)(\.0+)?cm"')),
        );
        await until(
          () =>
              doc.ruler?.tabs.any(
                (t) => t.style == 0 && (t.position - 5000).abs() < 30,
              ) ??
              false,
          'o motor dizer a tabulação a 5 cm da margem',
          detail: () => '${doc.ruler?.tabs}',
        );
        await closeAll();
      },
    );

    await scenario(
      'Dada uma aba com arquivo, quando escolho "Copiar o caminho" e colo '
      'noutro documento, então o caminho entra como texto',
      () async {
        final path = copy();
        await workspace.openPath(path);
        await waitScreen('o documento com arquivo');
        await workspace.copyTabPath(doc.currentTab!);
        await settle(500);
        await workspace.newDocument();
        await waitScreen('o documento novo');
        trace('colar');
        await done(doc.paste(), 'colar');
        await settle(1000);
        final xml = await fodt();
        expect(
          fodtParagraphs(xml).map((p) => p.text).join('\n'),
          contains(path),
          reason: 'cola o caminho, e não a última cópia do Quill',
        );
        await closeAll();
      },
    );

    await scenario('Dadas três abas, quando arrasto a terceira para o começo e troco com '
        'Ctrl+Tab, então a ordem é a nova, e a tela mostra o motor', () async {
      final paths = [for (var i = 0; i < 3; i++) copy()];
      for (final p in paths) {
        await workspace.openPath(p);
        await waitScreen('a aba ${paths.indexOf(p)}');
      }
      String name(String p) => p.substring(p.lastIndexOf('/') + 1);
      trace('arrastar a terceira');
      await tester.drag(
        find
            .descendant(
              of: find.byType(DocTabStrip),
              matching: find.text(name(paths[2])),
            )
            .first,
        const Offset(-700, 0),
      );
      await tester.pumpAndSettle();
      expect(
        [for (final t in doc.tabs) doc.tabPath(t)],
        [paths[2], paths[0], paths[1]],
      );
      trace('trocar com o Ctrl+Tab');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await waitScreen('a aba depois do Ctrl+Tab');
      // A da tela era a arrastada (agora a primeira): a seguinte é a antiga 0.
      expect(doc.path, paths[0]);
      expectScreenShowsEngine(doc, kit, paper: papelClaro);
      await closeAll();
    });

    await closeAll();
    expect(failures, isEmpty, reason: failures.join('\n\n'));
  });
}
