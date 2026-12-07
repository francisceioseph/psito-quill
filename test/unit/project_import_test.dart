// O importador de projetos (Etapa 13, D-115): as sugestões (Strategy, uma
// regra por tipo), o plano e a importação como Unidade de Trabalho. A pasta
// de exemplo é test/fixtures/projeto/ (texto original curto), copiada para
// uma pasta temporária; o livro também (nunca os livros de verdade).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/odt_zip.dart';
import 'package:psito_quill/src/book/project_import.dart';
import 'package:psito_quill/src/book/snapshots.dart';
import 'package:psito_quill/src/document/fodt.dart';

import '../support/harness.dart';
import '../support/odt_stub.dart';

void main() {
  late Harness h;
  late String dir, project;
  setUp(() {
    h = Harness();
    h.kit.onConvert = fakeConvertToOdt;
  });
  tearDown(() => h.dispose());

  /// O livro (cópia): os capítulos 1 a 3; e a pasta do projeto (cópia).
  Future<void> setUpBook() async {
    dir = '${h.dir.path}/Dustland.psitobook';
    createBookDir(dir);
    final titles = ['A Poeira', 'O Poço', 'A Torre'];
    final nodes = <BookNode>[];
    for (var i = 0; i < titles.length; i++) {
      final file = chapterFileName('00${i + 1}', titles[i]);
      writeOdtStub('$dir/$file', ['Capítulo ${titles[i]}.']);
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
    project = '${h.dir.path}/projeto';
    Directory(project).createSync();
    for (final f in Directory(
      'test/fixtures/projeto',
    ).listSync().whereType<File>()) {
      f.copySync('$project/${f.uri.pathSegments.last}');
    }
    await h.workspace.openPath(dir);
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }

  test('Biblia.md → Referência; Personagens.md com ## → Notas; Batidas.md → '
      'Batidas; cap-03.docx → Capítulos; rascunho-final.md → Rascunho; '
      'cap-03-v1.docx → Versão antiga; notas-soltas.txt → Não importar', () {
    final fixture = 'test/fixtures/projeto';
    String text(String n) => File('$fixture/$n').readAsStringSync();
    expect(
      suggestImportKind('Biblia.md', text('Biblia.md')),
      ImportKind.reference,
    );
    expect(
      suggestImportKind('Personagens.md', text('Personagens.md')),
      ImportKind.notes,
    );
    expect(
      suggestImportKind('Batidas.md', text('Batidas.md')),
      ImportKind.beats,
    );
    expect(suggestImportKind('cap-03.docx', null), ImportKind.chapters);
    expect(
      suggestImportKind('rascunho-final.md', text('rascunho-final.md')),
      ImportKind.draft,
    );
    expect(suggestImportKind('cap-03-v1.docx', null), ImportKind.oldVersion);
    expect(
      suggestImportKind('notas-soltas.txt', text('notas-soltas.txt')),
      ImportKind.skip,
    );
    // Sem os títulos, "personagens" não vira notas.
    expect(suggestImportKind('personagens.md', 'só um texto'), ImportKind.skip);
    expect(suggestImportKind('Tom e voz.md', 'O tom.'), ImportKind.reference);
    expect(chapterNumberIn('cap-03-v1.docx'), 3);
    expect(chapterNumberIn('capitulo 12.odt'), 12);
    expect(chapterNumberIn('Biblia.md'), isNull);
  });

  test('Dado Personagens.md com 12 títulos, quando importo, então nascem 12 '
      'notas, do tipo escolhido no passo 2', () async {
    await setUpBook();
    final split = splitNotes(
      File('$project/Personagens.md').readAsStringSync(),
    );
    expect(split, hasLength(12));
    expect(split.first.name, 'Ana Ruiz');
    final item = ImportItem('$project/Personagens.md', ImportKind.notes)
      ..titleKinds['Mara'] = NoteKind.faction;
    final r = await h.workspace.importProject([item]);
    expect(r.ok, isTrue);
    final notes = readBook(dir).notes;
    expect(notes, hasLength(12));
    expect(notes.firstWhere((n) => n.name == 'Mara').kind, NoteKind.faction);
    expect(notes.firstWhere((n) => n.name == 'Teo').kind, NoteKind.character);
    final ana = notes.firstWhere((n) => n.name == 'Ana Ruiz');
    expect(odfBodyTexts(readOdtContent('$dir/${ana.file}')!).toList(), [
      'Ana Ruiz',
      'Ana Ruiz vive perto do poço e guarda um segredo.',
    ]);
  });

  test('Dado Batidas.md com 2 títulos sem capítulo, então eles viram '
      'capítulos novos e vazios, e o aviso os lista', () async {
    await setUpBook();
    final r = await h.workspace.importProject([
      ImportItem('$project/Batidas.md', ImportKind.beats),
    ]);
    expect(r.ok, isTrue);
    expect(r.newChapters, ['O Deserto', 'Epílogo']);
    final book = readBook(dir);
    expect(book.chapters.map((c) => c.title), [
      'A Poeira',
      'O Poço',
      'A Torre',
      'O Deserto',
      'Epílogo',
    ]);
    final poco = book.findAny('c2')!;
    expect(
      [for (final b in poco.beats) (b.text, b.done)],
      [
        ('A descida: 40 nós, sem Poeira', false),
        ('Ana acha o rádio', true),
        ('O cabo arrebenta', false),
      ],
    );
    expect(book.findAny('c3')!.beats.single.text, 'Teo sobe sozinho');
    expect(book.chapters.last.beats.single.text, 'A Poeira para de cair');
    // Vazios, pelo motor (o modelo do livro ou um documento novo).
    expect(File('$dir/${book.chapters.last.file}').existsSync(), isTrue);
  });

  test('Dado um capítulo existente que ganha batidas, então ele ganha antes um '
      'instantâneo "antes de importar"', () async {
    await setUpBook();
    await h.workspace.importProject([
      ImportItem('$project/Batidas.md', ImportKind.beats),
    ]);
    expect(listSnapshots(dir, 'c2').single.name, 'antes de importar');
    expect(listSnapshots(dir, 'c3').single.name, 'antes de importar');
    expect(listSnapshots(dir, 'c1'), isEmpty);
  });

  test('Dada uma versão antiga, então ela vira um instantâneo do capítulo '
      'escolhido, com o nome do arquivo', () async {
    await setUpBook();
    final r = await h.workspace.importProject([
      ImportItem('$project/cap-03-v1.docx', ImportKind.oldVersion)
        ..chapterId = 'c3',
    ]);
    expect(r.ok, isTrue);
    final s = listSnapshots(dir, 'c3').single;
    expect(s.name, 'cap-03-v1.docx');
    expect(h.kit.conversions.last.$1, '$project/cap-03-v1.docx');
  });

  test('a referência, o rascunho e o capítulo de cada arquivo', () async {
    await setUpBook();
    final r = await h.workspace.importProject([
      ImportItem('$project/Biblia.md', ImportKind.reference),
      ImportItem('$project/rascunho-final.md', ImportKind.draft),
      ImportItem('$project/cap-03.docx', ImportKind.chapters),
      ImportItem('$project/notas-soltas.txt', ImportKind.skip),
    ]);
    expect(r.ok, isTrue);
    final book = readBook(dir);
    expect(book.references.single.title, 'A Bíblia do mundo');
    expect(book.references.single.file, 'referencia/a-biblia-do-mundo.odt');
    expect(book.drafts.single.title, 'Outro final');
    expect(book.chapters.last.title, 'cap-03');
    expect(book.chapters.last.file, 'capitulos/004-cap-03.odt');
    expect(
      odfBodyTexts(readOdtContent('$dir/${book.references.single.file}')!)
          .first,
      'A Bíblia do mundo',
    );
  });

  test('Dado que o importar falha no meio, então o livro.json fica como antes, '
      'e os arquivos novos vão para a lixeira (Unidade de Trabalho)', () async {
    await setUpBook();
    final before = File('$dir/$bookFileName').readAsStringSync();
    // O motor falha no terceiro arquivo.
    var n = 0;
    h.kit.onConvert = (source, target, format) {
      if (++n == 3) return; // não grava: a conversão falhou
      fakeConvertToOdt(source, target, format);
    };
    final r = await h.workspace.importProject([
      ImportItem('$project/Biblia.md', ImportKind.reference),
      ImportItem('$project/rascunho-final.md', ImportKind.draft),
      ImportItem('$project/cap-03.docx', ImportKind.chapters),
    ]);
    expect(r.ok, isFalse);
    expect(File('$dir/$bookFileName').readAsStringSync(), before);
    final b = h.workspace.book.book!;
    expect(b.references, isEmpty);
    expect(b.drafts, isEmpty);
    expect(b.chapters, hasLength(3));
    expect(File('$dir/referencia/a-biblia-do-mundo.odt').existsSync(), isFalse);
    expect(File('$dir/lixeira/a-biblia-do-mundo.odt').existsSync(), isTrue);
    expect(File('$dir/lixeira/outro-final.odt').existsSync(), isTrue);
  });

  test('Os originais não mudam (a data e o tamanho)', () async {
    await setUpBook();
    final stat = {
      for (final f in Directory(project).listSync().whereType<File>())
        f.path: (f.lengthSync(), f.lastModifiedSync()),
    };
    await h.workspace.importProject([
      for (final f in stat.keys)
        ImportItem(
          f,
          suggestImportKind(
            f.split('/').last,
            f.endsWith('.docx') ? null : File(f).readAsStringSync(),
          ),
        )..chapterId = 'c3',
    ]);
    for (final MapEntry(:key, :value) in stat.entries) {
      final f = File(key);
      expect((f.lengthSync(), f.lastModifiedSync()), value, reason: key);
    }
    expect(Directory(project).listSync(), hasLength(stat.length));
  });
}
