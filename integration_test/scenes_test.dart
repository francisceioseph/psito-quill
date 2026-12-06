// A Etapa 5 dos ajustes (C4, D-079) com o LibreOffice de verdade: a cena nova
// entra no lugar do cursor. O lugar se confere pela cópia FODT (o texto do
// parágrafo de cima e de baixo de cada separador, e um "|" escrito onde o
// cursor ficou), não pela contagem das cenas.
//
// Os cenários rodam em sequência no mesmo motor (o LOK liga uma vez por
// processo). Um cenário que falha é anotado, e os outros seguem.
//
// Roda com `./test.sh --integracao` (abre uma janela). O perfil, os
// documentos e as preferências são temporários.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/docx_import.dart' show KitConverter;
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/fodt.dart' show sceneStyleName;
import 'package:psito_quill/src/document/search.dart';
import 'package:psito_quill/src/document/style_patch.dart' show sceneStyleXml;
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
import 'support/fodt_body.dart';

/// O capítulo: o segundo parágrafo curto, o terceiro longo (quebra em várias
/// linhas na tela), uma linha vazia, um parágrafo para o meio, uma nota e
/// uma tabela. [styles] entra em `office:styles` (o estilo "Cena", ou nada).
String chapterFodt({String styles = ''}) =>
    '''<?xml version="1.0" encoding="UTF-8"?>
<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0" xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0" office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.text">
 <office:styles>
  <style:style style:name="Text_20_body" style:display-name="Text body" style:family="paragraph" style:parent-style-name="Standard" style:class="text"/>
$styles </office:styles>
 <office:body><office:text>
  <text:p text:style-name="Text_20_body">Alfa abre o capítulo.</text:p>
  <text:p text:style-name="Text_20_body">Beta segue curto.</text:p>
  <text:p text:style-name="Text_20_body">Gama é um parágrafo longo, que quebra em várias linhas na tela: a estrada seguia pelo vale, entre as pedras e o pó, e ninguém dizia nada; os cavalos bebiam onde havia água, e a noite chegava cedo, fria e sem lua, enquanto o fogo estalava baixo e os homens dormiam.</text:p>
  <text:p text:style-name="Text_20_body"/>
  <text:p text:style-name="Text_20_body">Delta tem um meio aqui dentro.</text:p>
  <text:p text:style-name="Text_20_body">Epsilon fecha.<text:note text:id="n1" text:note-class="footnote"><text:note-citation>1</text:note-citation><text:note-body><text:p>Nota de rodapé.</text:p></text:note-body></text:note></text:p>
  <table:table table:name="T"><table:table-column/><table:table-row><table:table-cell office:value-type="string"><text:p>Celula</text:p></table:table-cell></table:table-row></table:table>
  <text:p text:style-name="Text_20_body">Zeta depois da tabela.</text:p>
 </office:text></office:body>
</office:document>
''';

/// O começo do parágrafo longo, para os cenários.
const gama = 'Gama é um parágrafo longo';

/// Os parágrafos do corpo como "cena:texto" (o estilo "Cena", ou um
/// automático filho dele) ou "p:texto". O texto da tabela vem junto, na
/// ordem; o da nota fica dentro do parágrafo dela.
List<String> bodyLines(String xml) {
  final parents = {
    for (final m in RegExp(
      r'<style:style style:name="([^"]+)"[^>]*?style:parent-style-name="([^"]+)"',
    ).allMatches(xml))
      m[1]!: m[2]!,
  };
  bool scene(String style) =>
      style == sceneStyleName || parents[style] == sceneStyleName;
  // A nota é um parágrafo dentro de outro: o leitor simples a mostraria
  // como um parágrafo à parte. Ela sai antes.
  final body = xml.replaceAll(
    RegExp(r'<text:note\b[\s\S]*?</text:note>'),
    '[nota]',
  );
  return [
    for (final p in fodtParagraphs(body))
      '${scene(p.style) ? 'cena' : 'p'}:${p.text.startsWith(gama) ? gama : p.text}',
  ];
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Etapa 5: a cena entra no lugar do cursor', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('quill-etapa5-');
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

    final failures = <String>[];
    Future<void> scenario(String name, Future<void> Function() body) async {
      final watch = Stopwatch()..start();
      step = '';
      try {
        await body().timeout(
          const Duration(minutes: 3),
          onTimeout: () => fail('travou em: $step'),
        );
        debugPrint('E5 ✅ $name (${watch.elapsedMilliseconds} ms)');
      } on TestFailure catch (e) {
        failures.add('$name:\n${e.message}');
        debugPrint(
          'E5 ❌ $name (${watch.elapsedMilliseconds} ms)\n${e.message}',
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
      ),
    );
    await until(() => doc.kitStatus != KitStatus.starting, 'o motor ligar');
    expect(doc.kitStatus, KitStatus.ready, reason: '${doc.message}');

    // Os dois capítulos em ODT, pelo motor: sem e com o estilo "Cena".
    Future<String> toOdt(String name, String fodt) async {
      final src = File('${tmp.path}/$name.fodt')..writeAsStringSync(fodt);
      final odt = '${tmp.path}/$name.odt';
      expect(await KitConverter(kit).convert(src.path, odt, 'odt'), isTrue);
      return odt;
    }

    final plain = await toOdt('sem-cena', chapterFodt());
    final withStyle = await toOdt(
      'com-cena',
      chapterFodt(styles: sceneStyleXml),
    );
    var copies = 0;

    /// Abre uma cópia de [odt] e espera a cópia do documento (o estilo).
    Future<void> openCopy(String odt) async {
      final path = File(odt).copySync('${tmp.path}/c${copies++}.odt').path;
      trace('abrir $path');
      await workspace.openPath(path);
      await until(
        () =>
            doc.docStatus == DocStatus.open &&
            doc.currentTab?.engineId != null &&
            doc.snapshot.styles.isNotEmpty,
        'o capítulo abrir',
      );
      await settle();
    }

    /// Leva o cursor ao fim do parágrafo que começa por [text].
    Future<void> endOf(String text) async {
      trace('o cursor no fim de "$text"');
      doc.find(SearchQuery(text));
      await settle(400);
      doc.uno('.uno:GoToEndOfPara');
      await settle(400);
    }

    /// Os parágrafos do documento agora (pela cópia).
    Future<List<String>> lines() async {
      final out = '${tmp.path}/saida-${copies++}.fodt';
      expect(await doc.exportTo(out, 'fodt'), isTrue);
      return bodyLines(File(out).readAsStringSync());
    }

    /// Os parágrafos do documento agora, com um "|" onde está o cursor.
    Future<List<String>> linesWithCursor() async {
      trace('o "|" no cursor e a cópia');
      doc.uno('.uno:InsertText', '{"Text":{"type":"string","value":"|"}}');
      return lines();
    }

    await scenario(
      'Dado um capítulo sem o estilo "Cena" e o cursor no fim do segundo '
      'parágrafo, quando uso Nova cena, então o separador vem logo depois do '
      'segundo parágrafo, e o cursor fica num parágrafo vazio embaixo dele',
      () async {
        await openCopy(plain);
        expect(doc.hasSceneStyle, isFalse);
        await endOf('Beta');
        expect(await doc.insertScene(), isTrue);
        await settle(1500);
        expect(await linesWithCursor(), [
          'p:Alfa abre o capítulo.',
          'p:Beta segue curto.',
          'cena:* * *',
          'p:|',
          'p:$gama',
          'p:',
          'p:Delta tem um meio aqui dentro.',
          'p:Epsilon fecha.[nota]',
          'p:Celula',
          'p:Zeta depois da tabela.',
        ]);
        await closeAll();
      },
    );

    await scenario(
      'Dado um capítulo com o estilo "Cena" e o cursor no fim do segundo '
      'parágrafo, quando uso Nova cena, então o separador vem logo depois do '
      'segundo parágrafo, e o cursor fica num parágrafo vazio embaixo dele',
      () async {
        await openCopy(withStyle);
        expect(doc.hasSceneStyle, isTrue);
        await endOf('Beta');
        expect(await doc.insertScene(), isTrue);
        await settle(1500);
        expect((await linesWithCursor()).sublist(1, 5), [
          'p:Beta segue curto.',
          'cena:* * *',
          'p:|',
          'p:$gama',
        ]);
        await closeAll();
      },
    );

    await scenario(
      'Dado o cursor numa linha vazia depois de um parágrafo, quando uso Nova '
      'cena, então a linha vazia vira o separador, e um parágrafo vazio vem '
      'embaixo, com o cursor nele',
      () async {
        await openCopy(withStyle);
        await endOf('Gama');
        doc.uno('.uno:GoRight'); // o começo da linha vazia
        await settle(400);
        expect(await doc.insertScene(), isTrue);
        await settle(1500);
        expect((await linesWithCursor()).sublist(2, 6), [
          'p:$gama',
          'cena:* * *',
          'p:|',
          'p:Delta tem um meio aqui dentro.',
        ]);
        await closeAll();
      },
    );

    await scenario(
      'Dado o cursor no meio de um parágrafo, quando uso Nova cena, então o '
      'parágrafo não se divide, e o separador vem depois dele',
      () async {
        await openCopy(withStyle);
        trace('o cursor no meio de Delta');
        doc.find(const SearchQuery('meio'));
        await settle(400);
        doc.uno('.uno:GoLeft');
        await settle(400);
        expect(await doc.insertScene(), isTrue);
        await settle(1500);
        expect((await linesWithCursor()).sublist(4, 8), [
          'p:Delta tem um meio aqui dentro.',
          'cena:* * *',
          'p:|',
          'p:Epsilon fecha.[nota]',
        ]);
        await closeAll();
      },
    );

    await scenario(
      'Dado o parágrafo de cima quebrado em três linhas na tela, quando uso '
      'Nova cena no fim dele, então o separador vem depois dele',
      () async {
        await openCopy(withStyle);
        await endOf('Gama');
        expect(await doc.insertScene(), isTrue);
        await settle(1500);
        expect((await linesWithCursor()).sublist(2, 6), [
          'p:$gama',
          'cena:* * *',
          'p:|',
          'p:',
        ]);
        await closeAll();
      },
    );

    await scenario(
      'Dado que digito um Enter e uso Nova cena logo depois, sem esperar, '
      'então o separador fica na linha nova',
      () async {
        await openCopy(withStyle);
        await endOf('Beta');
        trace('o Enter e a cena, sem esperar');
        doc.postKey(13, VclKey.enter);
        expect(await doc.insertScene(), isTrue);
        await settle(1500);
        expect((await linesWithCursor()).sublist(1, 5), [
          'p:Beta segue curto.',
          'cena:* * *',
          'p:|',
          'p:$gama',
        ]);
        await closeAll();
      },
    );

    await scenario(
      'Dada uma cena nova, quando aperto Ctrl+Z uma vez, então o documento '
      'volta ao que era',
      () async {
        await openCopy(withStyle);
        await endOf('Beta');
        final before = await lines();
        expect(await doc.insertScene(), isTrue);
        await settle(1500);
        expect(await lines(), contains('cena:* * *'));
        trace('um Ctrl+Z');
        doc.undo();
        await settle(1000);
        expect(await lines(), before);
        await closeAll();
      },
    );

    await scenario(
      'Dado o cursor numa célula de tabela, quando uso Nova cena, então nada '
      'muda, e o aviso aparece',
      () async {
        await openCopy(withStyle);
        trace('o cursor na célula');
        doc.uno('.uno:GoToEndOfDoc');
        doc.uno('.uno:GoUp');
        await settle(400);
        final before = await lines();
        expect(await doc.insertScene(), isFalse);
        await settle(1500);
        expect(await lines(), before);
        await closeAll();
      },
    );

    expect(failures, isEmpty, reason: failures.join('\n\n'));
  });
}
