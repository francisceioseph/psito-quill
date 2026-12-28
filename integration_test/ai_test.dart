// A integração com IA (D-155) de ponta a ponta: o LibreOffice de verdade, o
// livro aberto no Quill e o psito-quill-mcp do bundle, chamado como uma IA o
// chamaria.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psito_quill/src/ai/ai_service.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/docx_import.dart' show KitConverter;
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/files/lo_lock.dart';
import 'package:psito_quill/src/files/recent_files.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/kit/lok/lok_quill_kit.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/organisms/ai_section.dart'
    show mcpExecutable;
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import '../test/support/harness.dart' show FakeFileDialogs, FakeAppWindow;
import 'support/engine_memory_clipboard.dart';

String _fodt(List<String> paragraphs) =>
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" '
    'xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0" '
    'xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0" '
    'xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" '
    'office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.text">'
    '<office:automatic-styles><style:style style:name="I" style:family="text">'
    '<style:text-properties fo:font-style="italic"/></style:style></office:automatic-styles>'
    '<office:body><office:text>${paragraphs.map((p) => '<text:p>$p</text:p>').join()}'
    '</office:text></office:body></office:document>\n';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Uma IA lê o livro aberto', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('quill-ia-');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final session = Directory('${tmp.path}/s')..createSync();
    Process.runSync('chmod', ['700', session.path]);
    final profile = LoProfile(Directory('${tmp.path}/perfil'))
      ..ensureSettings(paperSchemes(builtInThemes));
    final kit = LokQuillKit(profile: profile);
    final doc = DocumentController(
      kit,
      clipboard: EngineMemoryClipboard(kit),
      deferOpenWork: true,
    );
    final workspace = Workspace(
      doc: doc,
      recents: RecentFiles(File('${tmp.path}/recentes.json')),
      dialogs: FakeFileDialogs(),
      locks: LockInspector(profileUrl: profile.url),
    );
    final ai = workspace.ai = AiService(
      File('${tmp.path}/ia.json'),
      workspace,
      session: session,
    );
    Future<void> until(bool Function() test, String what) async {
      final end = DateTime.now().add(const Duration(seconds: 15));
      while (!test()) {
        if (DateTime.now().isAfter(end)) fail('esperou demais: $what');
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    Future<T> wait<T>(Future<T> f, String what) async {
      var done = false;
      unawaited(f.whenComplete(() => done = true));
      await until(() => done, what);
      return f;
    }

    doc.start();
    await tester.pumpWidget(
      QuillApp(
        workspace: workspace,
        settings: Settings(null),
        window: FakeAppWindow(),
        showMemory: false,
      ),
    );
    await until(() => doc.kitStatus == KitStatus.ready, 'o motor');

    final dir = '${tmp.path}/Livro.psitobook';
    createBookDir(dir);
    Future<BookNode> chapter(String id, String title, List<String> text) async {
      final src = File('${tmp.path}/$id.fodt')..writeAsStringSync(_fodt(text));
      final file = 'capitulos/$id.odt';
      expect(
        await wait(
          KitConverter(kit).convert(src.path, '$dir/$file', 'odt'),
          'converter',
        ),
        isTrue,
      );
      return BookNode(
        id: id,
        kind: BookNodeKind.chapter,
        title: title,
        file: file,
      );
    }

    final open = await chapter('um', 'A poeira', [
      'Ela viu o <text:span text:style-name="I">poço</text:span> seco.',
      'Segundo parágrafo.',
    ]);
    final closed = await chapter('dois', 'O sal', ['Um poço fechado.']);
    workspace.book.adopt(dir, Book(title: 'Dustland', nodes: [open, closed]));
    await workspace.openPath('$dir/capitulos/um.odt');
    await until(() => doc.isOpen && doc.busy == null, 'o capítulo');

    final program = await Process.start(
      mcpExecutable(),
      const [],
      environment: {'XDG_RUNTIME_DIR': session.path},
      includeParentEnvironment: false,
    );
    addTearDown(program.kill);
    final lines = <Map<String, Object?>>[];
    program.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((l) => lines.add(jsonDecode(l) as Map<String, Object?>));
    var id = 0;
    Future<(String, bool)> call(
      String tool, [
      Map<String, Object?> args = const {},
    ]) async {
      final n = ++id;
      program.stdin.writeln(
        jsonEncode({
          'jsonrpc': '2.0',
          'id': n,
          'method': 'tools/call',
          'params': {'name': tool, 'arguments': args},
        }),
      );
      await until(() => lines.any((l) => l['id'] == n), tool);
      final r = lines.firstWhere((l) => l['id'] == n)['result']! as Map;
      return (
        ((r['content'] as List).first as Map)['text'] as String,
        r['isError'] as bool,
      );
    }

    void check((String, bool) r, Matcher text, {required bool failed}) {
      expect(r.$1, text);
      expect(r.$2, failed);
    }

    // Desligada: o programa abre e diz o que fazer.
    check(await call('livro'), contains('abra o Psito Quill'), failed: true);

    await wait(ai.setEnabled(true, understood: true), 'ligar');
    expect(ai.state, AiState.on);
    check(await call('livro'), contains('não liberou'), failed: true);
    ai.setCanRead(dir, true);
    check(await call('livro'), contains('1. [um] A poeira'), failed: false);

    // O capítulo da tela, com o que acabou de ser digitado e não foi salvo.
    doc.insertText('Agora ');
    final (text, failed) = await call('ler_capitulo', {'capitulo': 'um'});
    expect(failed, isFalse);
    expect(text, contains('[1] Agora Ela viu o *poço* seco.\n[2] Segundo'));
    expect(text, contains('Parágrafos 1 a 2, de 2.'));
    expect(text, isNot(contains(tmp.path)));

    // O fechado, pelo arquivo, sem abrir no motor.
    check(
      await call('ler_capitulo', {'capitulo': 'dois'}),
      contains('[1] Um poço fechado.'),
      failed: false,
    );
    expect(doc.tabs, hasLength(1));

    final (found, _) = await call('procurar', {'texto': 'poço'});
    expect(found, contains('Ocorrências: 2, em 2 capítulos'));

    check(
      await call('selecao'),
      contains('Nada está selecionado'),
      failed: true,
    );
    doc.uno('.uno:SelectAll');
    await until(() => doc.hasSelection, 'a seleção');
    final (selected, no) = await call('selecao');
    expect(no, isFalse);
    expect(selected, contains('Agora Ela viu o poço seco.'));

    // Ler não mexe no texto, nem no arquivo, nem nas abas.
    // O motor avisa a mudança uns 600 ms depois da letra.
    await until(() => doc.modified, 'modificado');
    expect(doc.path, '$dir/capitulos/um.odt');

    // Desligar no meio: a próxima chamada já não passa.
    await wait(ai.setEnabled(false), 'desligar');
    check(await call('livro'), contains('ligue a integração'), failed: true);

    // A IA fechou: o programa sai sozinho.
    unawaited(program.stdin.close());
    expect(await wait(program.exitCode, 'sair'), 0);
    ai.dispose();
  });
}
