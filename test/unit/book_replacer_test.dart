// Substituir no livro inteiro (D-120), com o motor falso: o falso troca o
// texto do ODT de mentira como o de verdade faz (sondado com o lok_script).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/odt_zip.dart';
import 'package:psito_quill/src/book/snapshots.dart';
import 'package:psito_quill/src/document/book_replacer.dart';
import 'package:psito_quill/src/document/search.dart';

import '../support/harness.dart';
import '../support/odt_stub.dart';

void main() {
  late Harness h;
  late String dir;

  /// O falso faz a troca de verdade no arquivo; [breaks]: o ODT sai ruim.
  void engine({bool breaks = false}) {
    h.kit.onConvert = (source, target, format) {
      final args =
          jsonDecode(h.kit.convertCommands.last.$3) as Map<String, dynamic>;
      String v(String k) =>
          (args['SearchItem.$k'] as Map<String, dynamic>)['value'] as String;
      if (breaks) {
        File(target).writeAsStringSync('quebrado');
        return;
      }
      writeOdtWithContent(
        target,
        readOdtContent(source)!
            .replaceAll(v('SearchString'), v('ReplaceString')),
      );
    };
  }

  setUp(() async {
    h = Harness();
    h.kit.start();
    dir = '${h.dir.path}/Livro.psitobook';
    createBookDir(dir);
    writeOdtStub('$dir/capitulos/001-um.odt', ['Ana viu Ana.', 'Fim.']);
    writeOdtStub('$dir/capitulos/002-dois.odt', ['Ninguém aqui.']);
    writeOdtStub('$dir/capitulos/003-tres.odt', ['A volta de Ana.']);
    writeBook(
      dir,
      Book(
        title: 'Livro',
        nodes: [
          for (final (i, f) in ['001-um', '002-dois', '003-tres'].indexed)
            BookNode(
              id: 'c$i',
              kind: BookNodeKind.chapter,
              title: ['Um', 'Dois', 'Três'][i],
              file: 'capitulos/$f.odt',
            ),
        ],
      ),
    );
    await h.workspace.book.open(dir);
    engine();
  });
  tearDown(() => h.dispose());

  String text(String f) => readOdtContent('$dir/capitulos/$f.odt')!;
  Future<BookReplaceResult?> run(String find, String by) =>
      BookReplacer(h.workspace)
          .run(SearchQuery(find, matchCase: true), by, snapshotName: 'Antes');

  test('Dado um nome em dois capítulos, quando troco no livro, então só os '
      'dois mudam, e cada um guarda o instantâneo de antes', () async {
    final untouched = File('$dir/capitulos/002-dois.odt').readAsBytesSync();
    final r = await run('Ana', 'Clara');
    expect(r, isNotNull);
    expect((r!.count, r.chapters), (3, 2));
    expect(r.failed, isEmpty);
    expect(text('001-um'), contains('Clara viu Clara.'));
    expect(text('003-tres'), contains('A volta de Clara.'));
    expect(File('$dir/capitulos/002-dois.odt').readAsBytesSync(), untouched);
    expect(listSnapshots(dir, 'c1'), isEmpty);
    final snap = listSnapshots(dir, 'c0').single;
    expect(snap.name, 'Antes');
    expect(
      readOdtContent(snapshotPath(dir, 'c0', snap)),
      contains('Ana viu Ana.'),
    );
    expect(
      Directory('$dir/capitulos')
          .listSync()
          .where((f) => f.path.contains('.troca-')),
      isEmpty,
      reason: 'nada sobra ao lado',
    );
  });

  test('Dado um texto novo que contém o procurado, então todas contam', () {
    return expectLater(
      run('Ana', 'Ana Ruiz').then((r) => (r!.count, r.failed.length)),
      completion((3, 0)),
    );
  });

  test('Dado um arquivo que sai estragado do motor, então o capítulo fica '
      'como estava, e o resultado diz qual', () async {
    engine(breaks: true);
    final r = await run('Ana', 'Clara');
    expect((r!.count, r.chapters), (0, 0));
    expect(r.failed, ['Um', 'Três']);
    expect(text('001-um'), contains('Ana viu Ana.'));
  });

  test('Dado o motor que falha, então nada muda', () async {
    h.kit.failConversions = true;
    final r = await run('Ana', 'Clara');
    expect(r!.failed, hasLength(2));
    expect(text('003-tres'), contains('A volta de Ana.'));
  });

  test(
    'Dado um capítulo aberto em outro programa, então ele fica de fora',
    () async {
      h.lock('$dir/capitulos/003-tres.odt', host: 'outra-maquina');
      final r = await run('Ana', 'Clara');
      expect(r!.count, 2);
      expect(r.failed, ['Três']);
      expect(text('003-tres'), contains('A volta de Ana.'));
    },
  );

  test(
    'Dado um capítulo numa aba, então ela reabre com o texto novo',
    () async {
      h.kit.bodyParagraphs = ['Ana viu Ana.'];
      h.workspace.openChapter(h.workspace.book.book!.findAny('c0')!);
      await pumpEventQueue();
      final r = await run('Ana', 'Clara');
      await pumpEventQueue();
      expect((r!.count, r.failed.length), (3, 0));
      expect(h.doc.path, '$dir/capitulos/001-um.odt');
      expect(h.doc.isOpen, isTrue);
      expect(h.doc.busy, isNull);
    },
  );
}
