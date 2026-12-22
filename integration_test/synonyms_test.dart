// Os sinônimos (Fase 5, Etapa 1, D-124) com o LibreOffice de verdade: a palavra
// do cursor, a troca com o negrito, e um Ctrl+Z. O dicionário é um de teste.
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
import 'package:psito_quill/src/document/search.dart';
import 'package:psito_quill/src/commands/commands_view.dart';
import 'package:psito_quill/src/document/thesaurus.dart';
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/ui/atoms/w_chip.dart';
import 'package:psito_quill/src/ui/molecules/w_dialog.dart';
import 'package:psito_quill/src/ui/pages/editor_page.dart';
import 'package:psito_quill/src/files/lo_lock.dart';
import 'package:psito_quill/src/files/recent_files.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/kit/lok/lok_quill_kit.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import '../test/support/harness.dart' show FakeFileDialogs, FakeAppWindow;
import '../test/support/thesaurus_stub.dart';
import 'support/engine_memory_clipboard.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Fase 5: trocar por um sinônimo', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('quill-sinonimos-');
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
        debugPrint('SIN ✅ $name (${watch.elapsedMilliseconds} ms)');
      } on TestFailure catch (e) {
        failures.add('$name:\n${e.message}');
        debugPrint(
          'SIN ❌ $name (${watch.elapsedMilliseconds} ms)\n${e.message}',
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

    writeThesaurus(tmp);
    final installed = thesaurusDir;
    thesaurusDir = tmp;
    addTearDown(() => thesaurusDir = installed);

    final src = File('${tmp.path}/texto.fodt')..writeAsStringSync(_text);
    final odt = '${tmp.path}/texto.odt';
    expect(await KitConverter(kit).convert(src.path, odt, 'odt'), isTrue);
    var copies = 0;

    Future<void> openCopy() async {
      final path = File(odt).copySync('${tmp.path}/c${copies++}.odt').path;
      trace('abrir $path');
      await workspace.openPath(path);
      await until(
        () =>
            doc.docStatus == DocStatus.open &&
            doc.currentTab?.engineId != null &&
            doc.snapshot.styles.isNotEmpty,
        'o documento abrir',
      );
      await settle();
    }

    /// O parágrafo que contém [word], com as marcas, pela cópia.
    Future<String> paragraph(String word) async {
      final out = '${tmp.path}/saida-${copies++}.fodt';
      expect(await doc.exportTo(out, 'fodt'), isTrue);
      final xml = File(out).readAsStringSync();
      final body = xml.substring(xml.indexOf('<office:body>'));
      return RegExp(r'<text:p\b[^>]*>(.*?)</text:p>', dotAll: true)
          .allMatches(body)
          .map((m) => m[1]!)
          .firstWhere((p) => p.contains(word), orElse: () => '(nenhum)');
    }

    /// O cursor no meio de [word], sem seleção: a busca e uma tecla.
    Future<void> cursorIn(String word) async {
      trace('o cursor em "$word"');
      doc.find(SearchQuery(word, matchCase: true));
      await until(() => doc.hasSelection, 'achar "$word"');
      doc.uno('.uno:GoLeft');
      await until(() => !doc.hasSelection, 'soltar a seleção');
      await settle(300);
    }

    /// Sinônimos…, o [synonym] e "Trocar", pela janela.
    Future<void> replaceWith(String synonym) async {
      trace('a janela');
      final editor = tester.state(find.byType(EditorPage)) as EditorViewActions;
      editor.openThesaurus();
      final chip = find.widgetWithText(WChip, synonym);
      await until(() => chip.evaluate().isNotEmpty, 'a janela responder');
      await tester.tap(chip);
      await settle(200);
      await tester.tap(
        find.descendant(
          of: find.byType(WDialog),
          matching: find.text('Trocar'),
        ),
      );
      await settle(800);
      expect(find.byType(WDialog), findsNothing);
    }

    // Várias vezes: na sonda, o comando do motor falhava em parte delas.
    for (var i = 1; i <= 5; i++) {
      await scenario('a palavra do cursor e um Ctrl+Z, vez $i', () async {
        await openCopy();
        await cursorIn('escuro');
        await replaceWith('tenebroso');
        expect(await paragraph('poço'), 'O poço era tenebroso e fundo.');
        expect(doc.canUndo, isTrue);
        doc.undo();
        await settle();
        expect(await paragraph('poço'), 'O poço era escuro e fundo.');
        await closeAll();
      });
    }

    await scenario('a maiúscula e o negrito ficam', () async {
      await openCopy();
      await cursorIn('Escuro');
      await replaceWith('tenebroso');
      expect(
        await paragraph('noite'),
        matches(RegExp(r'^<text:span [^>]*>Tenebroso</text:span> de noite\.$')),
      );
      await closeAll();
    });

    await scenario('desistir solta a palavra, e a letra não a apaga', () async {
      await openCopy();
      await cursorIn('escuro');
      final editor = tester.state(find.byType(EditorPage)) as EditorViewActions;
      editor.openThesaurus();
      await until(
        () => find.byType(WChip).evaluate().isNotEmpty,
        'a janela responder',
      );
      expect(doc.hasSelection, isTrue);
      Navigator.of(tester.element(find.byType(WDialog))).pop();
      await until(() => !doc.hasSelection, 'soltar a palavra');
      doc.insertText('s');
      await settle();
      // A letra nova vem numa marca do motor (o rsid da edição).
      expect(
        (await paragraph('poço')).replaceAll(RegExp('<[^>]*>'), ''),
        'O poço era escuros e fundo.',
      );
      await closeAll();
    });

    expect(failures, isEmpty, reason: failures.join('\n\n'));
  });
}

const _text = '''<?xml version="1.0" encoding="UTF-8"?>
<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0" office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.text">
 <office:automatic-styles><style:style style:name="N" style:family="text"><style:text-properties fo:font-weight="bold"/></style:style></office:automatic-styles>
 <office:body><office:text>
  <text:p>O poço era escuro e fundo.</text:p>
  <text:p><text:span text:style-name="N">Escuro</text:span> de noite.</text:p>
 </office:text></office:body>
</office:document>
''';
