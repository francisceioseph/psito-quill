// A Etapa 6 dos ajustes do uso (AJUSTES-ETAPA6): as cores da Revisão (M7),
// a capitular (M6) e as opções de colar (M3), com o motor de verdade. Os
// pixels vêm do pqk_debug_tiles (o invariante da tela, D-097, e a contagem de
// uma cor, support/color_pixels.dart), nunca de uma captura de tela.
//
// Os cenários rodam em sequência no mesmo motor (o LOK liga uma vez por
// processo). Um cenário que falha é anotado, e os outros seguem.
//
// Roda com `./test.sh --integracao` (abre uma janela). O perfil, os
// documentos e as preferências são temporários; a área de transferência é
// simulada (não toca a de quem roda os testes).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psito_quill/src/document/paste_plan.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/system_clipboard.dart';
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/files/lo_lock.dart';
import 'package:psito_quill/src/files/recent_files.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/kit/lok/lok_quill_kit.dart';
import 'package:psito_quill/src/kit/lok/vcl_keys.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import '../test/support/harness.dart' show FakeFileDialogs, FakeAppWindow;
import 'support/color_pixels.dart';
import 'support/fodt_body.dart';
import 'support/screen_invariant.dart';

const papelClaro = 0xFFFFFF;
const papelEscuro = 0x1E2025;

/// Outro programa copiou um HTML (o navegador): como o plugin, o pedido
/// rico dá o HTML, e o de texto, o texto.
class _ForeignHtmlClipboard implements SystemClipboard {
  _ForeignHtmlClipboard(this.html, this.text);
  String html, text;

  @override
  void copySelection() {}

  @override
  void copyText(String text) {}

  @override
  Future<ClipboardContent> read({
    required bool rich,
    bool html = false,
  }) async => rich ? ForeignRich('text/html', this.html) : ForeignText(text);

  @override
  void dispose() {}
}

/// Dois parágrafos longos no Corpo de texto (o m6-capitular.fodt das
/// sondas), para a capitular ter as linhas de baixo.
String _longDocument() {
  final longo = List.filled(
    3,
    'Era uma vez uma estrada longa que seguia pelo vale, entre as pedras e '
    'o pó, e ninguém dizia nada; os cavalos bebiam onde havia água, e a '
    'noite chegava cedo, fria e sem lua, enquanto o fogo estalava baixo e '
    'as vozes se perdiam no vento.',
  ).join(' ');
  return '<?xml version="1.0" encoding="UTF-8"?>\n'
      '<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" '
      'xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0" '
      'xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" '
      'xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0" '
      'office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.text">'
      '<office:styles><style:style style:name="Text_20_body" style:display-name="Text body" '
      'style:family="paragraph" style:parent-style-name="Standard" style:class="text">'
      '<style:paragraph-properties fo:margin-bottom="0.25cm"/></style:style></office:styles>'
      '<office:body><office:text>'
      '<text:p text:style-name="Text_20_body">$longo</text:p>'
      '<text:p text:style-name="Text_20_body">$longo</text:p>'
      '<text:p text:style-name="Text_20_body">Fim.</text:p>'
      '</office:text></office:body></office:document>\n';
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Etapa 6: a Revisão, a capitular e as opções de colar', (
    tester,
  ) async {
    final tmp = Directory.systemTemp.createTempSync('quill-etapa6-');
    addTearDown(() => tmp.deleteSync(recursive: true));

    // O perfil como o main.dart escreve: o par da Revisão é o do esquema
    // que o motor desenha (o claro, também para o tema escuro).
    final profile = LoProfile(Directory('${tmp.path}/perfil'))
      ..ensureSettings(
        paperSchemes(builtInThemes),
        current: enginePaper(claro).scheme,
      );
    final kit = LokQuillKit(profile: profile);
    const html =
        '<html><body><p>Poeira na estrada de <b>Dustland</b>.</p></body></html>';
    const text = 'Poeira na estrada de Dustland.';
    final area = _ForeignHtmlClipboard(html, text);
    final doc = DocumentController(kit, clipboard: area, deferOpenWork: true)
      ..author = 'Sonda';
    final settings = Settings(null)..useTheme('claro');
    final workspace = Workspace(
      doc: doc,
      recents: RecentFiles(File('${tmp.path}/recentes.json')),
      dialogs: FakeFileDialogs(),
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

    Future<void> closeAll() async {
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
    }

    /// A tinta de cada ladrilho logo depois, e depois de um repaintAll
    /// forçado pelo teste: iguais, se nada ficou velho (M6).
    Future<void> expectNoStaleTiles(String what) async {
      trace('os ladrilhos depois de $what');
      await settle(1500);
      expectScreenShowsEngine(doc, kit, paper: papelClaro);
      final before = inkByTile(doc, kit, paper: papelClaro);
      final lumaBefore = kit.debugTilesLuma();
      kit.repaintAll();
      await settle(1500);
      final after = inkByTile(doc, kit, paper: papelClaro);
      expect(
        before,
        after,
        reason: 'os ladrilhos mudaram com o repaintAll depois de $what',
      );
      expect(kit.debugTilesLuma(), closeTo(lumaBefore, 0.01));
    }

    Future<String> fodtCopy(String name) async {
      final path = '${tmp.path}/$name.fodt';
      expect(await doc.exportTo(path, 'fodt'), isTrue);
      return File(path).readAsStringSync();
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
        debugPrint('E6 ✅ $name (${watch.elapsedMilliseconds} ms)');
      } on TestFailure catch (e) {
        failures.add('$name:\n${e.message}');
        debugPrint(
          'E6 ❌ $name (${watch.elapsedMilliseconds} ms)\n${e.message}',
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

    /// Espera a cópia FODT ter [pattern]: o motor já aplicou as teclas.
    Future<void> waitInCopy(RegExp pattern, String what) async {
      trace(what);
      final end = DateTime.now().add(const Duration(seconds: 30));
      while (true) {
        final copy = await fodtCopy('revisao');
        if (pattern.hasMatch(copy)) return;
        if (DateTime.now().isAfter(end)) {
          final at = copy.indexOf('<office:text');
          fail('esperou demais: $what\n${at < 0 ? copy : copy.substring(at)}');
        }
        await settle(100);
      }
    }

    /// Na Revisão: escreve, liga a Revisão, apaga a última palavra com o
    /// Backspace e escreve outra. Devolve a contagem das duas cores.
    ///
    /// Cada passo espera o anterior valer no documento, e o texto é conferido
    /// antes das cores (a ordem das teclas mandadas de uma vez tem o cenário
    /// dela, D-103).
    Future<({int insert, int delete})> reviseAndCount(
      int insertRgb,
      int deleteRgb,
    ) async {
      await workspace.newDocument();
      await waitScreen('o documento novo');
      for (final c in 'Uma palavra apagada'.split('')) {
        doc.insertText(c);
      }
      await waitInCopy(RegExp('Uma palavra apagada</text:p>'), 'o texto');
      doc.setTracking(true);
      await until(() => doc.tracking, 'a Revisão ligar');
      for (var i = 0; i < 'apagada'.length; i++) {
        doc.postKey(8, VclKey.backspace);
      }
      await waitInCopy(
        RegExp('<text:change-start [^>]*/>apagada<text:change-end '),
        'a palavra apagada na Revisão',
      );
      for (final c in 'Inserida'.split('')) {
        doc.insertText(c);
      }
      await waitInCopy(
        RegExp('<text:change-start [^>]*/>Inserida<text:change-end '),
        'a palavra inserida na Revisão',
      );
      await settle(1500);
      expectScreenShowsEngine(doc, kit, paper: papelClaro);
      return (
        insert: colorOnScreen(doc, kit, insertRgb),
        delete: colorOnScreen(doc, kit, deleteRgb),
      );
    }

    await scenario(
      'Dadas as teclas mandadas de uma vez, com o motor ocupado numa cópia, '
      'quando há Backspaces, setas e Deletes antes das letras, então o texto '
      'sai na ordem em que foi digitado (D-103)',
      () async {
        void type(String s) => s.split('').forEach(doc.insertText);
        void keys(int n, int char, int code) {
          for (var i = 0; i < n; i++) {
            doc.postKey(char, code);
          }
        }

        await workspace.newDocument();
        await waitScreen('o documento novo');
        for (var i = 0; i < 5; i++) {
          trace('a rajada $i');
          type('Alfa$i apagada');
          await waitInCopy(RegExp('Alfa$i apagada<'), 'a palavra $i');
          // A cópia ocupa a thread do kit: as teclas se acumulam atrás dela.
          final copying = doc.exportTo('${tmp.path}/rajada.odt', 'odt');
          keys(7, 8, VclKey.backspace);
          type('Inserida');
          keys(2, 0, VclKey.left);
          type('XY');
          keys(1, 127, VclKey.delete);
          type('z');
          keys(1, 0, VclKey.end);
          keys(1, 13, VclKey.enter);
          expect(await copying, isTrue);
          await waitInCopy(
            RegExp('Alfa$i (<text:span [^>]*>)?InseriXYza<'),
            'a rajada $i na ordem',
          );
        }
        await closeAll();
      },
    );

    int rgb(Color c) => c.toARGB32() & 0xFFFFFF;

    await scenario(
      'Dada a Revisão ligada, quando insiro uma palavra e apago outra, então '
      'os ladrilhos têm pixels da cor do changeInsert e da changeDelete',
      () async {
        final c = claro.colors;
        final n = await reviseAndCount(
          rgb(c.changeInsert),
          rgb(c.changeDelete),
        );
        expect(n.insert, greaterThan(50), reason: 'a inserção: $n');
        expect(n.delete, greaterThan(50), reason: 'a deleção: $n');
        await closeAll();
      },
    );

    await scenario(
      'O mesmo no papel escuro, contra as cores depois do PaperInvert.apply',
      () async {
        settings.useTheme('escuro');
        await tester.pump();
        final invert = enginePaper(escuro).invert!;
        final c = claro.colors;
        final n = await reviseAndCount(
          invert.apply(rgb(c.changeInsert)),
          invert.apply(rgb(c.changeDelete)),
        );
        expect(n.insert, greaterThan(50), reason: 'a inserção: $n');
        expect(n.delete, greaterThan(50), reason: 'a deleção: $n');
        settings.useTheme('claro');
        await tester.pump();
        await closeAll();
      },
    );

    final longDoc = File('${tmp.path}/longo.fodt')
      ..writeAsStringSync(_longDocument());

    Future<void> openLong() async {
      final copy =
          '${tmp.path}/longo-${DateTime.now().microsecondsSinceEpoch}.fodt';
      longDoc.copySync(copy);
      await workspace.openPath(copy);
      await waitScreen('o documento longo');
      await until(() => doc.paragraphStyle != null, 'o estilo do parágrafo');
    }

    for (final lines in [3, 2]) {
      await scenario(
        'Dado um parágrafo longo, quando aplico a capitular de $lines linhas, '
        'então os ladrilhos são iguais aos de depois de um repaintAll forçado '
        'pelo teste',
        () async {
          await openLong();
          trace('a capitular');
          expect(await doc.setDropCap(lines), isTrue);
          await until(
            () => doc.paragraphStyle?.contains('capitular $lines') ?? false,
            'o estilo da capitular',
          );
          await expectNoStaleTiles('a capitular de $lines');
          await closeAll();
        },
      );
    }

    await scenario(
      'Dado o mesmo, então o retângulo do cursor no começo da linha 2 fica à '
      'direita da letra grande',
      () async {
        await openLong();
        final start = doc.cursor;
        expect(await doc.setDropCap(3), isTrue);
        await settle(1500);
        // Do começo do parágrafo, a seta para baixo não sai da letra (a
        // sonda m6-cursor, do LibreOffice): primeiro para a direita.
        doc.postKey(0, VclKey.right);
        await settle(300);
        doc.postKey(0, VclKey.down);
        await settle(500);
        final line2 = doc.cursor;
        expect(line2.top, greaterThan(start.top), reason: 'a linha 2: $line2');
        expect(
          line2.left,
          greaterThan(start.left + 400),
          reason: 'à direita da letra: início $start, linha 2 $line2',
        );
        await closeAll();
      },
    );

    for (final (name, change) in <(String, Future<bool> Function())>[
      ('o tiro', () => doc.removeHeaderFooter(footer: false)),
      (
        'ligo a primeira página diferente',
        () => doc.setFirstPageDifferent(true),
      ),
      (
        'ligo a hifenização do documento',
        () => doc.setDocumentHyphenation(true),
      ),
    ]) {
      await scenario(
        'Dado o cabeçalho ligado, quando $name, então os ladrilhos são iguais '
        'aos de depois de um repaintAll',
        () async {
          await openLong();
          doc.insertHeaderFooter(footer: false);
          for (final c in 'Cabeçalho'.split('')) {
            doc.insertText(c);
          }
          await settle(1000);
          expect(await change(), isTrue);
          await expectNoStaleTiles(name);
          await closeAll();
        },
      );
    }

    await scenario(
      'Dado um HTML com negrito colado, quando escolho "Só o texto", então a '
      'cópia FODT não tem o negrito e tem o texto uma vez só',
      () async {
        await workspace.newDocument();
        await waitScreen('o documento novo');
        trace('colar o HTML');
        await doc.paste();
        await until(() => doc.lastPaste != null, 'a escolha depois de colar');
        final rich = await fodtCopy('colado');
        expect(
          rich,
          contains('font-weight="bold"'),
          reason: 'o negrito entrou',
        );
        trace('só o texto');
        expect(await doc.repasteAs(PasteForm.text), isTrue);
        await settle(1500);
        final plain = await fodtCopy('so-o-texto');
        final body = plain.substring(plain.indexOf('<office:body>'));
        expect(plain, isNot(contains('font-weight="bold"')));
        expect('Dustland'.allMatches(body).length, 1, reason: body);
        expectScreenShowsEngine(doc, kit, paper: papelClaro);
        await closeAll();
      },
    );

    await scenario(
      'Dado um parágrafo em Citação com letra de 20 pt, quando colo mesclando, '
      'então tudo entra nele, com o negrito, e um Ctrl+Z desfaz (D-151)',
      () async {
        await workspace.newDocument();
        await waitScreen('o documento novo');
        kit
          ..uno(
            '.uno:StyleApply',
            '{"Style":{"type":"string","value":"Quotations"},'
                '"FamilyName":{"type":"string","value":"ParagraphStyles"}}',
          )
          ..uno(
            '.uno:FontHeight',
            '{"FontHeight.Height":{"type":"float","value":"20"}}',
          );
        doc.insertText('Antes. ');
        await settle(1000);
        final before = await fodtCopy('antes-de-mesclar');
        area.html =
            '<h1>Título</h1><p style="font-family:Arial;font-size:8pt">O '
            '<b>forte</b> e o <i>leve</i>.</p><p>Fim.</p>';
        trace('mesclar');
        await doc.pasteMerged();
        await until(() => doc.lastPaste != null, 'a escolha depois de colar');
        final xml = await fodtCopy('mesclado');
        final ps = fodtParagraphs(xml).where((p) => p.text.isNotEmpty).toList();
        expect(ps.map((p) => p.text), [
          'Antes. Título',
          'O forte e o leve.',
          'Fim.',
        ]);
        expect(ps.expand((p) => p.bold), ['forte'], reason: '$ps');
        expect(ps.any((p) => p.heading), isFalse);
        expect(xml, isNot(contains('font-size="8pt"')));
        expect(xml, isNot(contains('Arial')));
        doc.undo();
        await settle(1000);
        final undone = await fodtCopy('desfeito');
        expect(
          fodtParagraphs(undone).map((p) => p.text),
          fodtParagraphs(before).map((p) => p.text),
        );
        trace('digitar depois de mesclar');
        await doc.pasteMerged();
        doc.insertText('Depois.');
        await settle(1000);
        expect(await fodtCopy('digitado'), contains('Fim.Depois.'));
        await closeAll();
      },
    );

    await closeAll();
    expect(failures, isEmpty, reason: failures.join('\n\n'));
  });
}
