// A janela "Importar um projeto" (Etapa 13, D-115): os três passos e a
// importação pelo Workspace. Numa cópia da pasta de exemplo.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/commands/commands_plan.dart';

import '../support/harness.dart';
import '../support/odt_stub.dart';
import 'beats_panel_test.dart' show commandsOf, pumpBookApp;

void main() {
  Harness? current;
  tearDown(() {
    current?.dispose();
    current = null;
  });

  testWidgets('Dada a pasta de exemplo, quando importo pelos três passos, '
      'então o livro ganha a referência, as notas, as batidas e o '
      'instantâneo, e o aviso lista os capítulos novos', (tester) async {
    final h = current = await pumpBookApp(tester);
    h.kit.onConvert = fakeConvertToOdt;
    final dir = '${h.dir.path}/Dustland.psitobook';
    createBookDir(dir);
    final titles = ['A Poeira', 'O Poço', 'A Torre'];
    final nodes = <BookNode>[];
    for (var i = 0; i < titles.length; i++) {
      final file = chapterFileName('00${i + 1}', titles[i]);
      writeOdtStub('$dir/$file', ['x']);
      nodes.add(
        BookNode(
          id: 'c${i + 1}',
          kind: BookNodeKind.chapter,
          title: titles[i],
          file: file,
        ),
      );
    }
    writeBook(dir, Book(title: 'Dustland', nodes: nodes));
    final project = '${h.dir.path}/projeto';
    Directory(project).createSync();
    for (final f in Directory(
      'test/fixtures/projeto',
    ).listSync().whereType<File>()) {
      f.copySync('$project/${f.uri.pathSegments.last}');
    }
    await tester.runAsync(() => h.workspace.openPath(dir));
    await tester.pumpAndSettle();

    h.dialogs.directoryAnswer = project;
    commandsOf(tester).run(PlanCommandIds.importProject);
    await tester.pumpAndSettle();
    // Passo 1: as sugestões.
    expect(find.text('Importar um projeto · passo 1 de 3'), findsOneWidget);
    expect(find.text('Versão antiga de…'), findsOneWidget);
    expect(find.text('Notas, uma por título'), findsOneWidget);
    expect(find.text('Não importar'), findsOneWidget);
    await tester.tap(find.text('Próximo'));
    await tester.pumpAndSettle();
    // Passo 2: os títulos dos personagens.
    expect(find.text('Importar um projeto · passo 2 de 3'), findsOneWidget);
    expect(find.text('Ana Ruiz'), findsOneWidget);
    await tester.tap(find.text('Próximo'));
    await tester.pumpAndSettle();
    // Passo 3: conferir.
    expect(find.text('Biblia.md → Referência'), findsOneWidget);
    await tester.tap(find.text('Importar'));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    final book = readBook(dir);
    expect(book.references.single.title, 'A Bíblia do mundo');
    expect(book.notes, hasLength(12));
    expect(book.findAny('c2')!.beats, hasLength(3));
    expect(book.drafts.single.title, 'Outro final');
    // O cap-03.docx vira um capítulo; o cap-03-v1, um instantâneo do 3.
    expect(book.chapters.map((c) => c.title), [
      'A Poeira',
      'O Poço',
      'A Torre',
      'O Deserto',
      'Epílogo',
      'cap-03',
    ]);
    expect(
      Directory('$dir/versoes/c3')
          .listSync()
          .where((f) => f.path.endsWith('.odt')),
      hasLength(2), // o "antes de importar" das batidas e o cap-03-v1
    );
    expect(find.textContaining('O Deserto, Epílogo'), findsOneWidget);
  });
}
