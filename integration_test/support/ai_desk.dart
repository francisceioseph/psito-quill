// O que um teste da IA com o LibreOffice de verdade precisa: o app, um livro de
// teste com um capítulo por caso, e o psito-quill-mcp do outro lado.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ai/ai_service.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/docx_import.dart' show KitConverter;
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/suggestions.dart'
    show PendingDoc, aiMarkup;
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/files/lo_lock.dart';
import 'package:psito_quill/src/files/recent_files.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/kit/lok/lok_quill_kit.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/organisms/ai_section.dart'
    show mcpExecutable;
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';
import 'package:psito_quill_book/odt_zip.dart';

import '../../test/support/harness.dart' show FakeFileDialogs, FakeAppWindow;
import 'engine_memory_clipboard.dart';

/// Um documento com os [paragraphs] já em XML; os estilos I, B e Centro existem.
String aiFodt(List<String> paragraphs) =>
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" '
    'xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0" '
    'xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0" '
    'xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" '
    'office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.text">'
    '<office:styles><style:style style:name="Centro" style:family="paragraph"><style:paragraph-properties fo:text-align="center"/></style:style></office:styles><office:automatic-styles>'
    '<style:style style:name="I" style:family="text"><style:text-properties fo:font-style="italic"/></style:style>'
    '<style:style style:name="B" style:family="text"><style:text-properties fo:font-weight="bold"/></style:style>'
    '</office:automatic-styles><office:body><office:text>'
    '${paragraphs.join()}'
    '</office:text></office:body></office:document>\n';

String para(String xml) => '<text:p>$xml</text:p>';
String italic(String s) => '<text:span text:style-name="I">$s</text:span>';

class AiDesk {
  AiDesk._(
    this.tester,
    this.tmp,
    this.kit,
    this.doc,
    this.workspace,
    this.ai,
    this.dir,
  );
  final WidgetTester tester;
  final Directory tmp;
  final LokQuillKit kit;
  final DocumentController doc;
  final Workspace workspace;
  final AiService ai;
  final String dir;
  late final Process _program;
  final _lines = <Map<String, Object?>>[];
  var _n = 0;

  /// Um capítulo por item de [chapters], cada um com os parágrafos dele.
  static Future<AiDesk> open(
    WidgetTester tester,
    Map<String, List<String>> chapters,
  ) async {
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
      quiet: Duration.zero,
    );
    final dir = '${tmp.path}/Livro.psitobook';
    final d = AiDesk._(tester, tmp, kit, doc, workspace, ai, dir);
    doc
      ..author = 'Ana'
      ..start();
    await tester.pumpWidget(
      QuillApp(
        workspace: workspace,
        settings: Settings(null),
        window: FakeAppWindow(),
        showMemory: false,
      ),
    );
    await d.until(() => doc.kitStatus == KitStatus.ready, 'o motor');
    createBookDir(dir);
    for (final MapEntry(key: id, value: paras) in chapters.entries) {
      final source = File('${tmp.path}/$id.fodt')
        ..writeAsStringSync(aiFodt(paras));
      expect(
        await d.wait(
          KitConverter(kit)
              .convert(source.path, '$dir/capitulos/$id.odt', 'odt'),
          'criar $id',
        ),
        isTrue,
      );
    }
    workspace.book.adopt(
      dir,
      Book(
        title: 'Teste',
        nodes: [
          for (final id in chapters.keys)
            BookNode(
              id: id,
              kind: BookNodeKind.chapter,
              title: id,
              file: 'capitulos/$id.odt',
            ),
        ],
      ),
    );
    // A página dá os textos à integração.
    await d.show(chapters.keys.first);
    await d.wait(ai.setEnabled(true, understood: true), 'ligar');
    ai
      ..setCanRead(dir, true)
      ..setCanSuggest(dir, true);
    d._program = await Process.start(
      mcpExecutable(),
      const [],
      environment: {'XDG_RUNTIME_DIR': session.path},
      includeParentEnvironment: false,
    );
    addTearDown(d._program.kill);
    d._program.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((l) => d._lines.add(jsonDecode(l) as Map<String, Object?>));
    return d;
  }

  Future<void> close() async {
    await wait(ai.setEnabled(false), 'desligar');
    unawaited(_program.stdin.close());
    expect(await wait(_program.exitCode, 'sair'), 0);
    ai.dispose();
  }

  Future<void> until(bool Function() test, String what) async {
    final end = DateTime.now().add(const Duration(seconds: 20));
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

  /// O arquivo segue o título quando a aba fecha: quem sabe dele é o livro.
  String fileOf(String id) => workspace.book.pathOf(
    workspace.book.book!.chapters.firstWhere((c) => c.id == id),
  )!;

  Future<void> show(String id) async {
    await workspace.openPath(fileOf(id));
    await until(
      () => doc.path == fileOf(id) && doc.isOpen && doc.busy == null,
      'abrir $id',
    );
  }

  Future<void> hide() => wait(workspace.closeTab(doc.currentTab!), 'fechar');

  Future<({String text, bool failed})> call(
    String tool, [
    Map<String, Object?> args = const {},
  ]) async {
    final id = ++_n;
    _program.stdin.writeln(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': id,
        'method': 'tools/call',
        'params': {'name': tool, 'arguments': args},
      }),
    );
    await until(() => _lines.any((l) => l['id'] == id), tool);
    final r = _lines.firstWhere((l) => l['id'] == id)['result']! as Map;
    return (
      text: ((r['content'] as List).first as Map)['text'] as String,
      failed: r['isError'] as bool,
    );
  }

  Future<({String text, bool failed})> suggest(
    String id,
    List<Map<String, Object?>> changes, {
    bool replace = false,
  }) => call('sugerir', {
    'capitulo': id,
    'mudancas': changes,
    if (replace) 'substituir': true,
  });

  String xmlOf(String path) => readOdtContent(path)!;

  /// Os parágrafos, com o estilo na frente dos que não são comuns.
  List<String> read(String path) => [
    for (final p in PendingDoc.parse(xmlOf(path)).doc.paras)
      '${p.style == 'Standard' ? '' : '${p.style}|'}${aiMarkup(p.runs)}',
  ];

  /// O capítulo com tudo aceito ou tudo recusado, pelo motor.
  Future<List<String>> decided(String id, {required bool accept}) async {
    final to = '${tmp.path}/ver.odt';
    final command = '.uno:${accept ? 'Accept' : 'Reject'}AllTrackedChanges';
    expect(
      await wait(
        KitConverter(kit)
            .convertWith(fileOf(id), to, 'odt', command: command, args: ''),
        command,
      ),
      isTrue,
    );
    return read(to);
  }
}
