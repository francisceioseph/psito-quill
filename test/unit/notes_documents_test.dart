// As notas como documentos (Etapa 13, D-114, revê o D-082): a ficha no
// livro.json, o corpo num ODT em notas/, a migração dos .md, as ligações
// quill:, "Aparece em", "Citada por", a linha do tempo e a busca. Pelo motor
// falso, num livro numa pasta temporária (nunca os livros de verdade).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/notes.dart';
import 'package:psito_quill/src/book/odt_zip.dart';
import 'package:psito_quill/src/book/snapshots.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/recovery.dart';

import '../support/harness.dart';
import '../support/odt_stub.dart';

void main() {
  late Harness h;
  late String dir;
  setUp(() {
    h = Harness();
    h.kit.onConvert = fakeConvertToOdt;
  });
  tearDown(() => h.dispose());

  Future<void> settle([int ms = 50]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  /// Um livro (cópia) com 3 notas em .md e um capítulo que cita a Ana.
  Future<List<String>> openBookWithMd() async {
    dir = '${h.dir.path}/Dustland.psitobook';
    createBookDir(dir);
    Directory('$dir/notas').createSync();
    File('$dir/notas/ana-ruiz.md').writeAsStringSync(
      '---\nnome: Ana Ruiz\ntipo: personagem\napelidos: Ana, a Ruiva\n---\n'
      '# Ana\n\nMora com **[[Teo]]**, perto de *[[Poço Fundo]]*.\n\n- forte\n- calada\n',
    );
    File('$dir/notas/teo.md').writeAsStringSync(
      '---\nnome: Teo\ntipo: personagem\n---\nIrmão de [[Ana]].',
    );
    File('$dir/notas/poco-fundo.md').writeAsStringSync(
      '---\nnome: Poço Fundo\ntipo: lugar\n---\nO poço. Ver [[A Torre]].',
    );
    File('$dir/capitulos/001-a-torre.odt').writeAsStringSync('x');
    writeBook(
      dir,
      Book(
        title: 'Dustland',
        nodes: [
          BookNode(
            id: 'c1',
            kind: BookNodeKind.chapter,
            title: 'A Torre',
            file: 'capitulos/001-a-torre.odt',
            words: 500,
          ),
        ],
      ),
    );
    final failed = <String>[];
    h.workspace.onNotesMigrated = failed.addAll;
    await h.workspace.openPath(dir);
    await settle(100);
    return failed;
  }

  BookNote note(String name) =>
      h.workspace.book.book!.notes.firstWhere((n) => n.name == name);

  group('a migração', () {
    test(
      'Dado um livro (cópia) com 3 notas em .md, quando abro, então há 3 '
      'ODT em notas/, as fichas no livro.json, e os .md na lixeira/',
      () async {
        final failed = await openBookWithMd();
        expect(failed, isEmpty);
        final saved = readBook(dir);
        expect(saved.notes.map((n) => n.name).toSet(), {
          'Ana Ruiz',
          'Teo',
          'Poço Fundo',
        });
        final ana = saved.notes.firstWhere((n) => n.name == 'Ana Ruiz');
        expect(ana.aliases, ['Ana', 'a Ruiva']);
        expect(ana.kind, NoteKind.character);
        expect(
          saved.notes.firstWhere((n) => n.name == 'Poço Fundo').kind,
          NoteKind.place,
        );
        for (final n in saved.notes) {
          expect(n.file, endsWith('.odt'));
          expect(File('$dir/${n.file}').existsSync(), isTrue, reason: n.file);
        }
        expect(
          Directory('$dir/notas')
              .listSync()
              .where((f) => f.path.endsWith('.md')),
          isEmpty,
        );
        expect(
          [
            for (final f in Directory('$dir/lixeira').listSync())
              f.uri.pathSegments.last,
          ]..sort(),
          ['ana-ruiz.md', 'poco-fundo.md', 'teo.md'],
        );
        // Pelo motor: a origem de cada conversão é um FODT.
        expect(
          h.kit.conversions.where(
            (c) => c.$2.endsWith('.odt') && c.$2.contains('/notas/'),
          ),
          hasLength(3),
        );
        for (final c in h.kit.conversions.where(
          (c) => c.$2.contains('/notas/'),
        )) {
          expect(c.$1, endsWith('.fodt'));
          expect(c.$3, 'odt');
        }
      },
    );

    test('Dada uma nota .md com título, lista, negrito, itálico e [[Teo]], '
        'quando migra, então o ODT tem os mesmos e a ligação pelo caminho da '
        'Fase 1', () async {
      await openBookWithMd();
      final ana = note('Ana Ruiz'),
          teo = note('Teo'),
          poco = note('Poço Fundo');
      // O falso copia o FODT para o ODT: o conteúdo é o que o motor recebeu.
      final xml = readOdtContent('$dir/${ana.file}')!;
      expect(
        xml,
        contains(
          '<text:h text:style-name="Heading_20_1" text:outline-level="1">Ana</text:h>',
        ),
      );
      expect(xml, contains('xlink:href="quill:nota/${teo.id}"'));
      expect(xml, contains('xlink:href="quill:nota/${poco.id}"'));
      expect(xml, contains('QuillNegrito'));
      expect('<text:list-item>'.allMatches(xml).length, 2);
      // Um capítulo também liga, pelo título.
      expect(
        readOdtContent('$dir/${poco.file}')!,
        contains('xlink:href="quill:capitulo/c1"'),
      );
      // O apelido acha a nota: [[Ana]] no Teo.
      expect(
        readOdtContent('$dir/${teo.file}')!,
        contains('xlink:href="quill:nota/${ana.id}"'),
      );
    });

    test('Dada uma nota que não converte, então ela fica em .md, e o aviso diz '
        'o nome', () async {
      h.kit.onConvert = (source, target, format) {
        // O motor não grava a do Teo.
        if (!target.endsWith('/teo.odt')) {
          fakeConvertToOdt(source, target, format);
        }
      };
      final failed = await openBookWithMd();
      expect(failed, ['Teo']);
      expect(File('$dir/notas/teo.md').existsSync(), isTrue);
      expect(readBook(dir).notes.map((n) => n.name).toSet(), {
        'Ana Ruiz',
        'Poço Fundo',
      });
      // Abrir de novo tenta de novo a que ficou.
      h.kit.onConvert = fakeConvertToOdt;
      await h.workspace.closeBook();
      await h.workspace.openPath(dir);
      await settle(100);
      expect(readBook(dir).notes, hasLength(3));
    });

    test('Dado que o livro.json não grava, então nenhum .md sai, e os ODT '
        'novos vão para a lixeira (Unidade de Trabalho)', () async {
      dir = '${h.dir.path}/L.psitobook';
      createBookDir(dir);
      Directory('$dir/notas').createSync();
      File('$dir/notas/teo.md').writeAsStringSync('---\nnome: Teo\n---\nx');
      writeBook(dir, Book(title: 'L'));
      Directory('$dir/lixeira').createSync();
      Process.runSync('chmod', ['a-w', dir]);
      addTearDown(() => Process.runSync('chmod', ['u+w', dir]));
      final migrated = await h.workspace.book
          .open(dir)
          .then((_) => h.workspace.book.migrateNotes());
      Process.runSync('chmod', ['u+w', dir]);
      expect(migrated, ['Teo']);
      expect(File('$dir/notas/teo.md').existsSync(), isTrue);
      expect(File('$dir/notas/teo.odt').existsSync(), isFalse);
      expect(File('$dir/lixeira/teo.odt').existsSync(), isTrue);
      expect(readBook(dir).notes, isEmpty);
    });
  });

  group('a nota numa aba', () {
    test('Quando mudo o nome na Ficha, então o título da aba e a lista mudam, '
        'e o arquivo não (D-082)', () async {
      await openBookWithMd();
      final teo = note('Teo');
      h.workspace.openNote(teo);
      await settle();
      final path = '$dir/${teo.file}';
      expect(h.doc.path, path);
      h.workspace.book.renameNote(teo.id, 'Teodoro');
      expect(h.workspace.book.docAt(path)?.title, 'Teodoro');
      expect(
        readBook(dir).notes.firstWhere((n) => n.id == teo.id).name,
        'Teodoro',
      );
      expect(note('Teodoro').file, teo.file);
      h.workspace.book.setNoteAliases(teo.id, ['Teo', 'o Irmão']);
      h.workspace.book.setNoteKind(teo.id, NoteKind.faction);
      final saved = readBook(dir).notes.firstWhere((n) => n.id == teo.id);
      expect(saved.aliases, ['Teo', 'o Irmão']);
      expect(saved.kind, NoteKind.faction);
    });

    test('Dado o cursor numa ligação, quando dou Ctrl+clique, então a nota (ou '
        'o capítulo) abre numa aba, sem pergunta; uma nota apagada não abre '
        'nada', () async {
      await openBookWithMd();
      final ana = note('Ana Ruiz');
      expect(parseQuillLink('quill:nota/${ana.id}'), (
        kind: 'nota',
        id: ana.id,
      ));
      expect(parseQuillLink('quill:capitulo/c1'), (kind: 'capitulo', id: 'c1'));
      expect(parseQuillLink('https://x'), isNull);
      expect(parseQuillLink('quill:outra/coisa'), isNull);
      expect(h.workspace.openQuillLink('quill:nota/${ana.id}'), isTrue);
      await settle();
      expect(h.doc.path, '$dir/${ana.file}');
      expect(h.workspace.openQuillLink('quill:capitulo/c1'), isTrue);
      await settle();
      expect(h.doc.path, '$dir/capitulos/001-a-torre.odt');
      expect(h.workspace.openQuillLink('quill:nota/sumiu'), isFalse);
    });

    test('Quando apago uma nota aberta, então a aba fecha antes, e o ODT vai '
        'para a lixeira', () async {
      await openBookWithMd();
      final teo = note('Teo');
      h.workspace.openNote(teo);
      await settle();
      expect(await h.workspace.removeNote(teo.id), isTrue);
      expect(
        h.doc.tabs.where((t) => h.doc.tabPath(t) == '$dir/${teo.file}'),
        isEmpty,
      );
      expect(File('$dir/lixeira/teo.odt').existsSync(), isTrue);
      expect(readBook(dir).notes.where((n) => n.id == teo.id), isEmpty);
    });

    test('A nota não conta no livro nem na meta', () async {
      await openBookWithMd();
      final b = h.workspace.book;
      expect(b.book!.words, 500);
      expect(b.book!.chapters.map((c) => c.id), ['c1']);
      await b.refreshWords();
      expect(b.goalLog?.base.keys, ['c1']);
    });

    test('Quando faço um instantâneo de uma nota, então ele vai para '
        'versoes/<id> (a classe 1)', () async {
      await openBookWithMd();
      final teo = note('Teo');
      h.workspace.openNote(teo);
      await settle();
      final node = h.workspace.book.snapshotNodeAt(h.doc.path);
      expect(node?.id, teo.id);
      expect(await h.workspace.takeSnapshot(node!, name: 'antes'), isNotNull);
      expect(listSnapshots(dir, teo.id).single.name, 'antes');
    });

    test('Dada uma nota modificada e uma queda, então a recuperação a oferece '
        '(a classe 1)', () async {
      final saved = DocumentController.autosaveEvery,
          pause = DocumentController.autosavePause;
      DocumentController.autosaveEvery = const Duration(milliseconds: 60);
      DocumentController.autosavePause = const Duration(milliseconds: 30);
      addTearDown(() {
        DocumentController.autosaveEvery = saved;
        DocumentController.autosavePause = pause;
      });
      final rec = Directory('${h.dir.path}/recuperacao');
      h.doc.recovery = RecoveryStore(rec, session: 'agora');
      await openBookWithMd();
      final teo = note('Teo');
      h.workspace.openNote(teo);
      await settle();
      h.doc.insertText('mais');
      await settle(200);
      final after = RecoveryStore(rec, session: 'depois').pending();
      expect(after.map((e) => e.original), ['$dir/${teo.file}']);
      expect(after.single.title, 'Dustland — Teo');
    });
  });

  group('o que se lê das notas', () {
    test('Dado "Aparece em", então ele lista os capítulos que citam o nome ou '
        'um apelido', () async {
      final tmp = Directory.systemTemp.createTempSync('quill-aparece-');
      addTearDown(() => tmp.deleteSync(recursive: true));
      String fodt(String name, String body) =>
          (File('${tmp.path}/$name.fodt')..writeAsStringSync(
                '<office:document><office:body><office:text>'
                '<text:p>$body</text:p></office:text></office:body></office:document>',
              ))
              .path;
      final ana = BookNote(
        id: 'n1',
        name: 'Ana Ruiz',
        aliases: const ['a Ruiva'],
        file: 'notas/a.odt',
      );
      final found = await noteAppearances(ana, {
        'c1': (path: fodt('c1', 'A Ruiva desceu.'), flat: true),
        'c2': (path: fodt('c2', 'Ninguém aqui.'), flat: true),
        'c3': (path: fodt('c3', 'Ana Ruiz voltou.'), flat: true),
      });
      expect(found, ['c1', 'c3']);
    });

    test('Dado "Citada por", então ele lista as notas e as referências que '
        'ligam a ela', () async {
      await openBookWithMd();
      final ana = note('Ana Ruiz'), teo = note('Teo');
      final by = await h.workspace.citationsOf(teo.id);
      expect(by, [ana.id]);
      final byAna = await h.workspace.citationsOf(ana.id);
      expect(byAna, [teo.id]);
    });

    test('Dada uma nota de linha do tempo em ODT, então os eventos saem dos '
        'itens de lista', () {
      const xml =
          '<office:text><text:h>Linha</text:h><text:p>Texto solto: não é evento</text:p>'
          '<text:list><text:list-item><text:p>Ano 1: a Poeira cai</text:p></text:list-item>'
          '<text:list-item><text:p>Antes da Poeira — os Construtores</text:p></text:list-item>'
          '<text:list-item><text:p>sem separador</text:p></text:list-item></text:list>'
          '</office:text>';
      expect(timelineEventsInOdt(xml), [
        (when: 'Ano 1', text: 'a Poeira cai'),
        (when: 'Antes da Poeira', text: 'os Construtores'),
      ]);
    });

    test('Dada a busca nas notas, então ela acha pelo texto do ODT, e a última '
        'pergunta vale', () async {
      await openBookWithMd();
      final runner = NoteSearchRunner(h.workspace.searchNotes);
      // Pelo texto do corpo: "calada" só está na Ana.
      final first = runner.run('irmão');
      final last = runner.run('calada');
      expect(await first, isNull, reason: 'a pergunta velha não responde');
      expect(await last, [note('Ana Ruiz').id]);
      // Pelo apelido, sem acento.
      expect(await h.workspace.searchNotes('RUIVA'), [note('Ana Ruiz').id]);
    });
  });
}
