// O dia de quem escreve um livro longo (Etapa 14, D-119 e D-120), com o
// LibreOffice de verdade: 42 capítulos de umas 3 mil palavras, reabrir onde
// parou, andar pelos capítulos e trocar um nome no livro inteiro.
//
// Roda com `./test.sh --integracao` (abre uma janela). O perfil, o livro e as
// preferências são temporários. As teclas são do Flutter, não da sessão.
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/book_places.dart';
import 'package:psito_quill/src/book/docx_import.dart' show KitConverter;
import 'package:psito_quill/src/book/odt_zip.dart';
import 'package:psito_quill/src/book/snapshots.dart';
import 'package:psito_quill/src/document/book_replacer.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/search.dart';
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/files/lo_lock.dart';
import 'package:psito_quill/src/files/recent_files.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/kit/lok/lok_quill_kit.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import '../test/support/harness.dart' show FakeFileDialogs, FakeAppWindow;
import 'support/engine_memory_clipboard.dart';

String _chapter(int n) {
  final body = [
    for (var i = 0; i < 60; i++)
      '<text:p>${'O capítulo $n seguia devagar, como quem não quer chegar. ' * 5}</text:p>',
  ].join();
  return '''<?xml version="1.0" encoding="UTF-8"?>
<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.text">
 <office:body><office:text><text:h text:outline-level="1">Capítulo $n</text:h>
  ${n.isEven ? '<text:p>Teodoro chegou, e a anágua secava.</text:p>' : ''}$body
 </office:text></office:body></office:document>''';
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Etapa 14: o dia num livro de 42 capítulos', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('quill-etapa14-');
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
    )..places = BookPlaces(File('${tmp.path}/lugares.json'));

    Future<void> until(bool Function() test, String what) async {
      final end = DateTime.now().add(const Duration(seconds: 40));
      while (!test()) {
        if (DateTime.now().isAfter(end)) fail('esperou demais: $what');
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    // O Future de um trabalho do motor, com a tela viva enquanto ele roda.
    Future<T> alive<T>(Future<T> work) async {
      var done = false;
      final f = work.whenComplete(() => done = true);
      final end = DateTime.now().add(const Duration(seconds: 90));
      while (!done) {
        if (DateTime.now().isAfter(end)) fail('o trabalho travou');
        await tester.pump(const Duration(milliseconds: 20));
      }
      return f;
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

    final dir = '${tmp.path}/Livro.psitobook';
    createBookDir(dir);
    String file(int n) => 'capitulos/${'$n'.padLeft(3, '0')}-capitulo-$n.odt';
    for (var n = 1; n <= 42; n++) {
      final src = File('${tmp.path}/$n.fodt')..writeAsStringSync(_chapter(n));
      expect(
        await KitConverter(kit).convert(src.path, '$dir/${file(n)}', 'odt'),
        isTrue,
      );
    }
    writeBook(
      dir,
      Book(
        title: 'Livro',
        nodes: [
          for (var n = 1; n <= 42; n++)
            BookNode(
              id: 'c$n',
              kind: BookNodeKind.chapter,
              title: 'Capítulo $n',
              file: file(n),
            ),
        ],
      ),
    );

    Future<void> screen(int n) async {
      await until(
        () =>
            doc.docStatus == DocStatus.open &&
            doc.path == '$dir/${file(n)}' &&
            doc.currentTab?.engineId != null &&
            doc.busy == null,
        'o capítulo $n na tela',
      );
      await tester.pump(const Duration(milliseconds: 700));
    }

    // Sem lugar guardado: o primeiro.
    await alive(workspace.openPath(dir));
    await screen(1);

    // O 18, com uma frase no fim, salvo.
    workspace.openChapter(workspace.book.book!.findAny('c18')!);
    await screen(18);
    doc.uno('.uno:GoToEndOfDoc');
    doc.uno(
      '.uno:InsertText',
      '{"Text":{"type":"string","value":" Teodoro fechou a porta."}}',
    );
    await until(() => doc.modified, 'a frase no documento');
    expect(await alive(workspace.save()), isTrue);
    await tester.pump(const Duration(milliseconds: 500));
    final left = doc.cursor;
    expect(left.top, greaterThan(20000), reason: 'o fim, páginas abaixo');

    // Fechar e reabrir: o 18, no ponto, com o cursor à vista.
    expect(await alive(workspace.closeBook()), isTrue);
    await until(() => doc.tabs.isEmpty, 'fechar as abas');
    await alive(workspace.openPath(dir));
    await screen(18);
    await until(
      () => (doc.cursor.center.dy - left.center.dy).abs() < 300,
      'o cursor no ponto (${doc.cursor}, era $left)',
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(doc.scrollPosition.dy, greaterThan(500), reason: 'a vista seguiu');
    expect(doc.modified, isFalse, reason: 'voltar ao ponto não edita');
    debugPrint('E14 ✅ reabrir onde parou');

    // Alt+Page Down e Alt+Page Up.
    Future<void> alt(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    }

    await alt(LogicalKeyboardKey.pageDown);
    await screen(19);
    await alt(LogicalKeyboardKey.pageUp);
    await screen(18);
    debugPrint('E14 ✅ andar pelos capítulos');

    // Trocar um nome no livro, com o 18 aberto e uma frase não salva.
    doc.uno('.uno:GoToEndOfDoc');
    doc.uno(
      '.uno:InsertText',
      '{"Text":{"type":"string","value":" Teodoro voltou."}}',
    );
    await until(() => doc.modified, 'a segunda frase');
    final odd = File('$dir/${file(7)}').readAsBytesSync();
    final watch = Stopwatch()..start();
    final r = await alive(
      BookReplacer(workspace).run(
        const SearchQuery('Teodoro', matchCase: true, wholeWord: true),
        'Benedito',
        snapshotName: 'Antes de substituir',
      ),
    );
    debugPrint('E14 a troca em 21 capítulos: ${watch.elapsedMilliseconds} ms');
    expect(r, isNotNull);
    expect(r!.failed, isEmpty);
    // Os 21 pares, e as duas frases novas do 18.
    expect((r.count, r.chapters), (23, 21));
    for (var n = 1; n <= 42; n++) {
      final xml = readOdtContent('$dir/${file(n)}')!;
      expect(xml, isNot(contains('Teodoro')), reason: 'capítulo $n');
      if (n.isEven) {
        expect(xml, contains('Benedito chegou, e a anágua secava.'));
      }
    }
    expect(File('$dir/${file(7)}').readAsBytesSync(), odd);
    expect(readOdtContent('$dir/${file(18)}'), contains('Benedito voltou.'));
    final before = listSnapshots(
      dir,
      'c18',
    ).firstWhere((s) => s.name == 'Antes de substituir');
    expect(
      readOdtContent(snapshotPath(dir, 'c18', before)),
      contains('Teodoro voltou.'),
    );
    expect(
      Directory('$dir/capitulos')
          .listSync()
          .where((f) => f.path.contains('.troca-')),
      isEmpty,
    );
    // A aba reabriu, e se escreve nela.
    await screen(18);
    doc.uno('.uno:GoToEndOfDoc');
    doc.uno(
      '.uno:InsertText',
      '{"Text":{"type":"string","value":" Fim do dia."}}',
    );
    await until(() => doc.modified, 'escrever depois da troca');
    expect(await alive(workspace.save()), isTrue);
    expect(readOdtContent('$dir/${file(18)}'), contains('Fim do dia.'));
    debugPrint('E14 ✅ substituir no livro');

    await alive(workspace.requestExit());
  });
}
