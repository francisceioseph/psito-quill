// Um arquivo aberto no Quill que outro programa muda (D-152), com o motor de
// verdade: o que o LibreOffice faz ao salvar por cima, e o que o Quill faz.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/docx_import.dart' show KitConverter;
import 'package:psito_quill/src/book/snapshots.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/outside_change.dart';
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/files/lo_lock.dart';
import 'package:psito_quill/src/files/recent_files.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/kit/lok/lok_quill_kit.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import '../test/support/harness.dart' show FakeFileDialogs, FakeAppWindow;
import 'support/engine_memory_clipboard.dart';

String _fodt(String text) =>
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" '
    'xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" '
    'office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.text">'
    '<office:body><office:text><text:p>$text</text:p></office:text></office:body>'
    '</office:document>\n';

String _content(String odt) =>
    Process.runSync('unzip', ['-p', odt, 'content.xml']).stdout as String;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Um arquivo mudado por fora', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('quill-por-fora-');
    addTearDown(() => tmp.deleteSync(recursive: true));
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
    Future<void> until(bool Function() test, String what) async {
      final end = DateTime.now().add(const Duration(seconds: 15));
      while (!test()) {
        if (DateTime.now().isAfter(end)) {
          fail('esperou demais: $what ');
        }
        await tester.pump(const Duration(milliseconds: 20));
      }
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

    Future<String> odt(String name, String text) async {
      final src = File('${tmp.path}/$name.fodt')
        ..writeAsStringSync(_fodt(text));
      final out = '${tmp.path}/$name.odt';
      expect(await KitConverter(kit).convert(src.path, out, 'odt'), isTrue);
      return out;
    }

    final dir = '${tmp.path}/Livro.psitobook';
    createBookDir(dir);
    final cap = '$dir/capitulos/001-um.odt';
    File(await odt('cap', 'Texto de antes.')).copySync(cap);
    final fora = await odt('fora', 'Texto que veio de fora.');
    final fora2 = await odt('fora2', 'Outra vez, de fora.');
    writeBook(
      dir,
      Book(
        title: 'Livro',
        nodes: [
          BookNode(
            id: 'c1',
            kind: BookNodeKind.chapter,
            title: 'Um',
            file: 'capitulos/001-um.odt',
          ),
        ],
      ),
    );
    // Como o outro programa grava: ao lado, e troca.
    void outside(String from) {
      File(from).copySync('$cap.tmp');
      File('$cap.tmp').renameSync(cap);
    }

    List<String> versions() => [
      for (final s in listSnapshots(dir, 'c1'))
        '${s.name}: ${_content(snapshotPath(dir, 'c1', s))}',
    ];
    var copies = 0;
    Future<String> onScreen() async {
      final p = '${tmp.path}/tela-${copies++}.fodt';
      expect(await doc.exportTo(p, 'fodt'), isTrue);
      return File(p).readAsStringSync();
    }

    Future<void> ready() => until(
      () => doc.isOpen && doc.busy == null && doc.tiles.isNotEmpty,
      'o capítulo na tela',
    );
    workspace
      ..autoSnapshots = false
      ..outside.ask = ({required inBook}) async => fail('não devia perguntar');

    await workspace.openBook(dir);
    await workspace.openPath(cap);
    await ready();

    // 1. Sem nada por salvar: a volta do foco lê o arquivo novo.
    outside(fora);
    await tester.runAsync(workspace.outside.check);
    await ready();
    expect(await onScreen(), contains('veio de fora'));
    expect(versions().single, contains('Texto de antes.'));

    // 2. Dois salvamentos seguidos do próprio Quill não perguntam. E o que se
    //    escreve logo depois de salvar conta como por salvar (D-154).
    for (final t in ['UM ', 'DOIS ']) {
      doc.insertText(t);
      await until(() => doc.modified, 'modificar');
      expect(await workspace.save(), isTrue);
    }

    // 3. Ficar com o meu: o de fora vira um instantâneo.
    doc.insertText('MEU ');
    await until(() => doc.modified, 'modificar');
    outside(fora2);
    workspace.outside.ask = ({required inBook}) async => OutsideChoice.mine;
    expect(await workspace.save(), isTrue);
    expect(_content(cap), allOf(contains('MEU '), contains('veio de fora')));
    expect(versions(), hasLength(2));
    expect(versions().join(), contains('Outra vez, de fora.'));

    // 4. Usar o do arquivo: o meu vira um instantâneo, com o que não foi
    //    salvo.
    doc.insertText('PERDIDO ');
    await until(() => doc.modified, 'modificar');
    outside(fora);
    workspace.outside.ask = ({required inBook}) async => OutsideChoice.theirs;
    expect(await workspace.save(), isFalse);
    await ready();
    expect(await onScreen(), isNot(contains('PERDIDO')));
    expect(doc.modified, isFalse);
    expect(versions(), hasLength(3));
    expect(versions().join(), contains('PERDIDO'));
    expect(_content(cap), isNot(contains('PERDIDO')));

    // 5. E dali se continua a escrever e a salvar.
    doc.insertText('SEGUE ');
    await until(() => doc.modified, 'modificar');
    expect(await workspace.save(), isTrue);
    expect(_content(cap), contains('SEGUE '));

    await workspace.closeAll();
    await until(() => doc.tabs.isEmpty, 'fechar');
    expect(LoLock.fileFor(cap).existsSync(), isFalse);
  });
}
