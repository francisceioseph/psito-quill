// A Etapa 5 dos ajustes (A4 e M4, emendas ao D-080 e ao D-050) com o
// LibreOffice de verdade: a busca única procura no livro, e a seleção do
// motor semeia o Localizar.
//
// Os cenários rodam em sequência no mesmo motor (o LOK liga uma vez por
// processo). Um cenário que falha é anotado, e os outros seguem.
//
// Roda com `./test.sh --integracao` (abre uma janela). O perfil, o livro e
// as preferências são temporários: um livro feito pelo teste, nunca um de
// verdade. As teclas são eventos sintéticos do Flutter, não da sessão.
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
import 'package:psito_quill/src/document/search.dart';
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/files/lo_lock.dart';
import 'package:psito_quill/src/files/recent_files.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/kit/lok/lok_quill_kit.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/organisms/command_palette.dart';
import 'package:psito_quill/src/ui/organisms/find_panel.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import '../test/support/harness.dart' show FakeFileDialogs, FakeAppWindow;
import 'support/engine_memory_clipboard.dart';

String chapterFodt(String text) =>
    '''<?xml version="1.0" encoding="UTF-8"?>
<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.text">
 <office:body><office:text>
  <text:p>$text</text:p>
  <text:p>A estrada seguia pelo vale.</text:p>
 </office:text></office:body>
</office:document>
''';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Etapa 5: a busca única no livro e a seleção na busca', (
    tester,
  ) async {
    final tmp = Directory.systemTemp.createTempSync('quill-etapa5-busca-');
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
        debugPrint('E5b ✅ $name (${watch.elapsedMilliseconds} ms)');
      } on TestFailure catch (e) {
        failures.add('$name:\n${e.message}');
        debugPrint(
          'E5b ❌ $name (${watch.elapsedMilliseconds} ms)\n${e.message}',
        );
      }
    }

    Future<void> pressCtrl(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(300);
    }

    Finder inPalette(Finder f) =>
        find.descendant(of: find.byType(CommandPalette), matching: f);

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

    // O livro: três capítulos em ODT, pelo motor.
    final dir = '${tmp.path}/Livro.psitobook';
    createBookDir(dir);
    const titles = ['Um', 'Dois', 'Três'];
    const files = ['001-um', '002-dois', '003-tres'];
    for (var i = 0; i < 3; i++) {
      final src = File('${tmp.path}/$i.fodt')
        ..writeAsStringSync(chapterFodt('${titles[i]} abre aqui.'));
      expect(
        await KitConverter(kit)
            .convert(src.path, '$dir/capitulos/${files[i]}.odt', 'odt'),
        isTrue,
      );
    }
    writeBook(
      dir,
      Book(
        title: 'Livro',
        nodes: [
          for (var i = 0; i < 3; i++)
            BookNode(
              id: 'c$i',
              kind: BookNodeKind.chapter,
              title: titles[i],
              file: 'capitulos/${files[i]}.odt',
            ),
        ],
      ),
    );
    String chapter(int i) => '$dir/capitulos/${files[i]}.odt';

    Future<void> screen(String path) async {
      await until(
        () =>
            doc.docStatus == DocStatus.open &&
            doc.path == path &&
            doc.currentTab?.engineId != null,
        'o capítulo $path na tela',
      );
      await settle();
    }

    trace('abrir o livro');
    await workspace.openPath(dir);
    await until(() => workspace.book.isOpen, 'o livro abrir');
    workspace.openChapter(workspace.book.book!.find('c0')!.$1);
    await screen(chapter(0));

    await scenario(
      'Dada uma cópia de um livro, e um termo que só existe no terceiro '
      'capítulo (escrito pelo teste num capítulo fechado, pelo motor, e '
      'salvo), quando busco pela busca única com o primeiro capítulo na '
      'tela, então o "No livro" acha o terceiro, e escolher o resultado abre '
      'o capítulo e seleciona o termo',
      () async {
        trace('escrever o termo no terceiro e salvar');
        workspace.openChapter(workspace.book.book!.find('c2')!.$1);
        await screen(chapter(2));
        doc.uno('.uno:GoToEndOfDoc');
        doc.uno(
          '.uno:InsertText',
          '{"Text":{"type":"string","value":" Zumbizal"}}',
        );
        await settle();
        await workspace.save();
        await until(() => !doc.modified, 'salvar o terceiro');
        trace('fechar o terceiro');
        await workspace.closeTab();
        await until(() => doc.tabs.length == 1, 'fechar a aba do terceiro');
        await screen(chapter(0));

        trace('a busca única');
        await pressCtrl(LogicalKeyboardKey.keyL);
        expect(find.byType(CommandPalette), findsOneWidget);
        await tester.enterText(
          inPalette(find.byType(EditableText)),
          'zumbizal',
        );
        // A paleta vazia já mostra os capítulos vizinhos (D-119): a lista da
        // pergunta vem no quadro seguinte.
        await settle(100);
        await until(
          () => inPalette(find.text('Três')).evaluate().isNotEmpty,
          'o terceiro no "No livro"',
        );
        expect(inPalette(find.text('No livro')), findsOneWidget);
        trace('escolher a ocorrência');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await screen(chapter(2));
        await until(() => doc.hasSelection, 'a ocorrência selecionada');
        expect(await doc.selectedText(), 'Zumbizal');
        await workspace.closeTab();
        await screen(chapter(0));
      },
    );

    await scenario(
      'Dado o capítulo da tela com uma palavra nova, não salva, quando busco, '
      'então "Neste capítulo" a acha, e o "No livro" não a repete',
      () async {
        doc.uno('.uno:GoToEndOfDoc');
        doc.uno(
          '.uno:InsertText',
          '{"Text":{"type":"string","value":" Xilofonema"}}',
        );
        await settle();
        await pressCtrl(LogicalKeyboardKey.keyL);
        await tester.enterText(
          inPalette(find.byType(EditableText)),
          'xilofonema',
        );
        await until(
          () =>
              inPalette(find.text('1 ocorrência')).evaluate().isNotEmpty &&
              inPalette(find.text('Buscando no livro…')).evaluate().isEmpty,
          'as duas seções',
        );
        expect(inPalette(find.text('Neste capítulo')), findsOneWidget);
        expect(inPalette(find.text('No livro')), findsOneWidget);
        expect(inPalette(find.text('Um')), findsNothing);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle();
      },
    );

    await scenario(
      'Dada uma palavra selecionada no motor (pela busca), quando abro o '
      'Substituir, então o campo vem com ela',
      () async {
        doc.find(const SearchQuery('Xilofonema'));
        await until(() => doc.hasSelection, 'a palavra selecionada');
        await pressCtrl(LogicalKeyboardKey.keyU);
        expect(find.byType(FindPanel), findsOneWidget);
        String field() => tester
            .widget<EditableText>(
              find
                  .descendant(
                    of: find.byType(FindPanel),
                    matching: find.byType(EditableText),
                  )
                  .first,
            )
            .controller
            .text;
        await until(
          () => field() == 'Xilofonema',
          'a seleção no campo',
          detail: field,
        );
      },
    );

    workspace.onUnsaved = () async => UnsavedChoice.discard;
    expect(failures, isEmpty, reason: failures.join('\n\n'));
  });
}
