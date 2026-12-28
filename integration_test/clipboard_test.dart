// O colar pela área do sistema (C3, M1, M2, D-099), com o motor e o GTK de
// verdade. Este teste USA A ÁREA DE TRANSFERÊNCIA DE QUEM O RODA: copia e
// cola de verdade, e o "outro programa" é o pqk_debug_clipboard_offer (o
// plugin põe o conteúdo com outro dono) ou o support/ler_area.py (um
// processo à parte que lê a área). Nada mexe no mouse nem no teclado.
//
// Os cenários rodam em sequência no mesmo motor (o LOK liga uma vez por
// processo). Um cenário que falha é anotado, e os outros seguem.
//
// Roda com `./test.sh --integracao` (abre uma janela). O perfil, os
// documentos e as preferências são temporários.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/system_clipboard.dart';
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/files/lo_lock.dart';
import 'package:psito_quill/src/files/recent_files.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/kit/lok/lok_quill_kit.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import '../test/support/harness.dart' show FakeFileDialogs, FakeAppWindow;
import 'support/fodt_body.dart';
import 'support/screen_invariant.dart';

const papelClaro = 0xFFFFFF;

/// A origem: três parágrafos, o do meio com uma palavra em negrito.
const origemFodt = '''<?xml version="1.0" encoding="UTF-8"?>
<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0" office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.text">
 <office:automatic-styles>
  <style:style style:name="T1" style:family="text"><style:text-properties fo:font-weight="bold"/></style:style>
 </office:automatic-styles>
 <office:body><office:text>
  <text:p>Primeiro parágrafo da origem.</text:p>
  <text:p>Segundo com <text:span text:style-name="T1">negrito</text:span> aqui.</text:p>
  <text:p>Terceiro parágrafo da origem.</text:p>
 </office:text></office:body>
</office:document>
''';

/// O HTML de "outro programa": um título, três parágrafos e um negrito.
const htmlDeFora =
    '<html><head><meta charset="utf-8"></head><body>'
    '<h1>Título de fora</h1>'
    '<p>Um parágrafo de fora.</p>'
    '<p>Outro com <b>força</b> no meio.</p>'
    '<p>O último de fora.</p>'
    '</body></html>';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('C3, M1, M2: copiar e colar pela área do sistema', (
    tester,
  ) async {
    final tmp = Directory.systemTemp.createTempSync('quill-c3-');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final profile = LoProfile(Directory('${tmp.path}/perfil'))
      ..ensureSettings(paperSchemes(builtInThemes));
    final kit = LokQuillKit(profile: profile);
    // A área de verdade: o KitSystemClipboard sobre o plugin.
    final doc = DocumentController(kit, deferOpenWork: true);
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

    /// Espera um futuro bombeando os quadros (o motor responde pelo laço).
    Future<T> pumpUntilDone<T>(Future<T> future, String what) async {
      var done = false;
      late T value;
      unawaited(
        future.then((v) {
          value = v;
          done = true;
        }),
      );
      await until(() => done, what);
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

    /// Os parágrafos do documento da tela, por uma cópia FODT nova.
    Future<List<FodtParagraph>> paragraphs() async {
      trace('a cópia do documento');
      doc.endTextSearch();
      final path = await pumpUntilDone(doc.searchCopy(), 'a cópia FODT');
      expect(path, isNotNull, reason: 'a cópia FODT');
      return fodtParagraphs(File(path!).readAsStringSync());
    }

    List<String> filled(List<FodtParagraph> ps) => [
      for (final p in ps)
        if (p.text.trim().isNotEmpty) p.text,
    ];

    /// Uma aba nova, vazia, na tela.
    Future<void> newTab(String what) async {
      await workspace.newDocument();
      await waitScreen(what);
    }

    /// O documento de origem (uma cópia nova a cada cenário).
    var origens = 0;
    Future<String> origem() async {
      final fodt = File('${tmp.path}/origem.fodt');
      if (!fodt.existsSync()) fodt.writeAsStringSync(origemFodt);
      final odt = '${tmp.path}/origem-${origens++}.odt';
      final convertido = kit.events
          .where((e) => e is FileConverted && e.id == 900 + origens)
          .first;
      kit.convert(900 + origens, fodt.path, odt, 'odt');
      final r = await pumpUntilDone(convertido, 'converter a origem');
      expect((r as FileConverted).ok, isTrue, reason: r.error);
      return odt;
    }

    Future<void> openSourceAndSelectAll() async {
      await workspace.openPath(await origem());
      await waitScreen('a origem');
      doc.selectAll();
      await until(() => doc.hasSelection, 'selecionar tudo');
    }

    /// Lê a área como o colar leria, até [ok] (o plugin a toma na thread
    /// principal, depois da fila do kit).
    Future<ClipboardContent> clipboardUntil(
      bool Function(ClipboardContent) ok,
      String what,
    ) async {
      final end = DateTime.now().add(const Duration(seconds: 10));
      while (true) {
        final c = await pumpUntilDone(doc.clipboard.read(rich: true), what);
        if (ok(c)) return c;
        if (DateTime.now().isAfter(end)) fail('$what: veio $c');
        await settle(100);
      }
    }

    Future<void> offer(String mime, String data) async {
      kit.debugOfferClipboard(mime, data);
      await clipboardUntil((c) => c is! QuillCopy, 'outro programa copiar');
    }

    Future<void> pasteAndWait(Future<void> Function() paste) async {
      final words = doc.wordCount?.words ?? 0;
      await pumpUntilDone(paste(), 'colar');
      await until(
        () => (doc.wordCount?.words ?? 0) > words,
        'o texto colado na contagem',
        seconds: 10,
      );
      await settle(500);
    }

    final failures = <String>[];
    final notes = <String>[];
    Future<void> scenario(String name, Future<void> Function() body) async {
      final watch = Stopwatch()..start();
      step = '';
      try {
        await body().timeout(
          const Duration(minutes: 2),
          onTimeout: () => fail('travou em: $step'),
        );
        debugPrint('C3 ✅ $name (${watch.elapsedMilliseconds} ms)');
      } on TestFailure catch (e) {
        failures.add('$name:\n${e.message}');
        debugPrint(
          'C3 ❌ $name (${watch.elapsedMilliseconds} ms)\n${e.message}',
        );
      }
    }

    doc.start();
    await tester.pumpWidget(
      QuillApp(
        workspace: workspace,
        settings: Settings(null)..useTheme('claro'),
        window: FakeAppWindow(),
        showMemory: false,
      ),
    );
    await until(() => doc.kitStatus != KitStatus.starting, 'o motor ligar');
    expect(doc.kitStatus, KitStatus.ready, reason: '${doc.message}');

    await scenario(
      'Dado um capítulo com três parágrafos, um deles com negrito, quando '
      'copio os três e colo em outro capítulo, então o destino tem os três '
      'parágrafos e o negrito (C3)',
      () async {
        await openSourceAndSelectAll();
        doc.copy();
        await clipboardUntil((c) => c is QuillCopy, 'o Quill dono da área');
        await newTab('o destino');
        final before = inkOnScreen(doc, kit, paper: papelClaro);
        await pasteAndWait(doc.paste);
        final ps = await paragraphs();
        expect(filled(ps), [
          'Primeiro parágrafo da origem.',
          'Segundo com negrito aqui.',
          'Terceiro parágrafo da origem.',
        ], reason: '$ps');
        expect(ps.expand((p) => p.bold), ['negrito'], reason: '$ps');
        expectScreenShowsEngine(doc, kit, paper: papelClaro);
        expect(inkOnScreen(doc, kit, paper: papelClaro), greaterThan(before));
        await closeAll();
      },
    );

    await scenario(
      'Dado um HTML de fora com três parágrafos, um título e um negrito, '
      'quando colo, então o destino tem os três parágrafos, o título e o '
      'negrito (M1)',
      () async {
        await newTab('o destino');
        await offer('text/html', htmlDeFora);
        await pasteAndWait(doc.paste);
        final ps = await paragraphs();
        expect(filled(ps), [
          'Título de fora',
          'Um parágrafo de fora.',
          'Outro com força no meio.',
          'O último de fora.',
        ], reason: '$ps');
        expect(
          ps.firstWhere((p) => p.text == 'Título de fora').heading,
          isTrue,
        );
        expect(ps.expand((p) => p.bold), contains('força'), reason: '$ps');
        expectScreenShowsEngine(doc, kit, paper: papelClaro);
        await closeAll();
      },
    );

    await scenario(
      r'Dado um texto de fora com \r\n entre três parágrafos, quando colo, '
      'então são três parágrafos, sem vazios e sem o \\r (o defeito 7)',
      () async {
        await newTab('o destino');
        await offer(
          'text/plain;charset=utf-8',
          'Linha um.\r\nLinha dois.\r\nLinha três.',
        );
        await pasteAndWait(doc.paste);
        final ps = await paragraphs();
        expect(filled(ps), [
          'Linha um.',
          'Linha dois.',
          'Linha três.',
        ], reason: '$ps');
        final firstEmpty = ps.indexWhere((p) => p.text.isEmpty);
        expect(
          firstEmpty < 0 || ps.skip(firstEmpty).every((p) => p.text.isEmpty),
          isTrue,
          reason: 'nenhum vazio entre eles: $ps',
        );
        await closeAll();
      },
    );

    await scenario(
      'Dado que copiei no Quill, quando outro programa lê a área, então vem '
      'o texto, e no text/html vem o HTML com o negrito (M1, a volta)',
      () async {
        await openSourceAndSelectAll();
        doc.copy();
        await clipboardUntil((c) => c is QuillCopy, 'o Quill dono da área');
        trace('o Clipboard do Flutter');
        final flutter = await pumpUntilDone(
          Clipboard.getData(Clipboard.kTextPlain),
          'o Clipboard do Flutter',
        );
        expect(flutter?.text, contains('Segundo com negrito aqui.'));
        trace('outro programa (ler_area.py)');
        Future<String> read(String target) async {
          final r = await pumpUntilDone(
            Process.run('python3', [
              'integration_test/support/ler_area.py',
              target,
            ], stdoutEncoding: utf8),
            'ler a área ($target)',
          );
          expect(r.exitCode, 0, reason: '${r.stderr}');
          return r.stdout as String;
        }

        expect(await read('texto'), contains('Primeiro parágrafo da origem.'));
        final html = await read('text/html');
        expect(html, contains('negrito'));
        expect(
          RegExp(r'<b>negrito</b>|font-weight:\s*bold').hasMatch(html),
          isTrue,
          reason: html,
        );
        await closeAll();
      },
    );

    await scenario(
      'Dado que copiei no Quill e depois o mesmo texto chegou de fora, '
      'quando colo, então entra o de fora (o defeito 1)',
      () async {
        await openSourceAndSelectAll();
        doc.copy();
        await clipboardUntil((c) => c is QuillCopy, 'o Quill dono da área');
        // O mesmo texto da cópia, com o primeiro parágrafo em negrito.
        await offer(
          'text/html',
          '<p><b>Primeiro parágrafo da origem.</b></p>'
              '<p>Segundo com negrito aqui.</p>'
              '<p>Terceiro parágrafo da origem.</p>',
        );
        await newTab('o destino');
        await pasteAndWait(doc.paste);
        final ps = await paragraphs();
        expect(
          ps.expand((p) => p.bold),
          contains('Primeiro parágrafo da origem.'),
          reason: 'o de fora, não a cópia do Quill: $ps',
        );
        await closeAll();
      },
    );

    await scenario(
      'Dado que outro programa tinha copiado, quando copio e colo sem '
      'esperar, então cola a cópia nova, pela ordem das duas filas (o '
      'defeito 2)',
      () async {
        await offer('text/plain;charset=utf-8', 'cópia velha');
        await openSourceAndSelectAll();
        // Sem esperar nada entre os dois: o colar vai à fila do kit atrás
        // do copiar, e o g_idle dele atrás do da cópia.
        doc.copy();
        await pumpUntilDone(doc.paste(), 'colar');
        await settle(1500);
        final ps = await paragraphs();
        expect(
          ps.any((p) => p.text.contains('cópia velha')),
          isFalse,
          reason: '$ps',
        );
        expect(filled(ps), contains('Segundo com negrito aqui.'));
        await closeAll();
      },
    );

    await scenario(
      'Dado um texto selecionado, quando recorto e colo em outra aba, então '
      'o texto vai junto (a seleção lida antes do corte)',
      () async {
        await openSourceAndSelectAll();
        doc.cut();
        await clipboardUntil((c) => c is QuillCopy, 'o Quill dono da área');
        await until(() => (doc.wordCount?.words ?? 1) == 0, 'o corte');
        await newTab('o destino');
        await pasteAndWait(doc.paste);
        final ps = await paragraphs();
        expect(filled(ps), hasLength(3), reason: '$ps');
        expect(ps.expand((p) => p.bold), ['negrito']);
        await closeAll();
      },
    );

    await scenario(
      'Dada a cópia de uma imagem, quando colo em outra aba, então a imagem '
      'entra (o defeito 4)',
      () async {
        final png = File('${tmp.path}/imagem.png')
          ..writeAsBytesSync(base64Decode(_png40));
        await newTab('a origem da imagem');
        doc.insertImage(png.path);
        await until(() => doc.graphic != null, 'a imagem selecionada');
        expect(doc.hasSelection, isFalse, reason: 'só a imagem');
        doc.copy();
        await clipboardUntil((c) => c is QuillCopy, 'o Quill dono da área');
        await newTab('o destino');
        await pumpUntilDone(doc.paste(), 'colar');
        await settle(1500);
        trace('a cópia do destino');
        doc.endTextSearch();
        final path = await pumpUntilDone(doc.searchCopy(), 'a cópia FODT');
        expect(File(path!).readAsStringSync(), contains('<draw:image'));
        await closeAll();
      },
    );

    await scenario(
      'Dado o HTML de fora com a imagem remota, quando colo, então o servidor '
      'recebe zero pedidos, e o colar termina em menos de 2 s (o defeito 6)',
      () async {
        // Só no 127.0.0.1, numa porta livre.
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        var requests = 0;
        server.listen((r) {
          requests++;
          r.response
            ..statusCode = 404
            ..close();
        });
        try {
          await newTab('o destino');
          await offer(
            'text/html',
            '<p>Antes <b>da</b> imagem '
                '<img src="http://127.0.0.1:${server.port}/x.png"> e '
                '<img srcset="//127.0.0.1:${server.port}/y.png 2x"> '
                'depois.</p>',
          );
          final watch = Stopwatch()..start();
          await pasteAndWait(doc.paste);
          final ms = watch.elapsedMilliseconds;
          await settle(2000); // um pedido atrasado ainda contaria
          expect(requests, 0, reason: 'nenhum acesso à rede ao colar');
          expect(ms, lessThan(2000));
          notes.add('defeito 6: $requests pedidos; colar em $ms ms');
          final ps = await paragraphs();
          expect(ps.expand((p) => p.bold), contains('da'));
        } finally {
          await server.close(force: true);
        }
        await closeAll();
      },
    );

    await scenario(
      'Dado que copiei com negrito no Quill, quando colo sem formatação, '
      'então o texto entra no estilo do parágrafo do cursor, sem o negrito '
      '(M2)',
      () async {
        await openSourceAndSelectAll();
        doc.copy();
        await clipboardUntil((c) => c is QuillCopy, 'o Quill dono da área');
        await newTab('o destino');
        await pasteAndWait(doc.pastePlain);
        final ps = await paragraphs();
        expect(
          filled(ps),
          contains('Segundo com negrito aqui.'),
          reason: '$ps',
        );
        expect(ps.expand((p) => p.bold), isEmpty, reason: '$ps');
        expect(
          ps.where((p) => p.text.isNotEmpty).map((p) => p.style).toSet(),
          hasLength(1),
          reason: 'o estilo do parágrafo do cursor: $ps',
        );
        await closeAll();
      },
    );

    await scenario(
      'Dado que copiei com negrito no Quill, quando colo mesclando por cima de '
      'uma seleção, então ela sai, e o negrito vem (D-151)',
      () async {
        await openSourceAndSelectAll();
        doc.copy();
        await clipboardUntil((c) => c is QuillCopy, 'o Quill dono da área');
        await newTab('o destino');
        doc.insertText('velho');
        await settle(500);
        doc.selectAll();
        await until(() => doc.hasSelection, 'selecionar o velho');
        await pasteAndWait(doc.pasteMerged);
        final ps = await paragraphs();
        expect(filled(ps), [
          'Primeiro parágrafo da origem.',
          'Segundo com negrito aqui.',
          'Terceiro parágrafo da origem.',
        ]);
        expect(ps.expand((p) => p.bold), ['negrito'], reason: '$ps');
        await closeAll();
      },
    );

    await scenario(
      'A memória ao copiar um capítulo inteiro: antes, com o Quill dono e '
      'depois de outro programa tomar a área',
      () async {
        final cap = File('test/fixtures/capitulo-30p.docx').absolute
            .copySync('${tmp.path}/capitulo-30p.docx')
            .path;
        await workspace.openPath(cap);
        await waitScreen('o capítulo');
        doc.selectAll();
        await until(() => doc.hasSelection, 'selecionar tudo');
        await settle(1500);
        int mb() => kit.residentBytes ~/ (1 << 20);
        final antes = mb();
        doc.copy();
        await clipboardUntil((c) => c is QuillCopy, 'o Quill dono da área');
        await settle(1500);
        final dono = mb();
        await offer('text/plain;charset=utf-8', 'outro programa');
        await settle(1500);
        final depois = mb();
        notes.add(
          'RSS ao copiar o capitulo-30p: antes $antes MB, dono $dono MB, '
          'depois de perder a área $depois MB',
        );
        expect(
          dono - antes,
          lessThan(20),
          reason: 'o ponto de parada (~20 MB)',
        );
        await closeAll();
      },
    );

    for (final n in notes) {
      debugPrint('C3 📝 $n');
    }
    expect(failures, isEmpty, reason: failures.join('\n\n'));
  });
}

/// Um PNG de 40×40, vermelho.
const _png40 =
    'iVBORw0KGgoAAAANSUhEUgAAACgAAAAoCAIAAAADnC86AAAAMUlEQVRYhe3NQREAAAQAMCTS/yWaGO7cVmA53XGhTlaxWCwWi8VisVgsFovFYvHTeAFL4AFwLFwhawAAAABJRU5ErkJggg==';
