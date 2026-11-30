// O arquivo do capítulo segue o título com a aba aberta (Etapa 4 dos
// ajustes, C5, D-100), e os defeitos da mesma classe: apagar um capítulo
// aberto e restaurar um instantâneo no lugar. Pelo motor falso, num livro
// numa pasta temporária.
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/snapshots.dart';
import 'package:psito_quill/src/document/recovery.dart';
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';

import '../support/harness.dart';

void main() {
  late Harness h;
  late String dir;
  setUp(() => h = Harness());
  tearDown(() => h.dispose());

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 50));

  /// O cursor e a rolagem que a pessoa deixou no capítulo.
  const kept = Rect.fromLTWH(3000, 20000, 0, 276);
  const scrolled = Offset(0, 900);

  /// Um livro com dois capítulos, "Um" e "Dois", fechados.
  Future<void> openBook() async {
    dir = '${h.dir.path}/Livro.psitobook';
    createBookDir(dir);
    File('$dir/capitulos/001-um.odt').writeAsStringSync('um');
    File('$dir/capitulos/002-dois.odt').writeAsStringSync('dois');
    writeBook(
      dir,
      Book(
        title: 'Livro',
        nodes: [
          BookNode(
            id: 'a',
            kind: BookNodeKind.chapter,
            title: 'Um',
            file: 'capitulos/001-um.odt',
          ),
          BookNode(
            id: 'b',
            kind: BookNodeKind.chapter,
            title: 'Dois',
            file: 'capitulos/002-dois.odt',
          ),
        ],
      ),
    );
    await h.workspace.openPath(dir);
    await settle();
  }

  BookNode node(String id) => h.workspace.book.book!.find(id)!.$1;
  String fileOf(String id) => readBook(dir).find(id)!.$1.file!;

  /// Abre o capítulo [id] e deixa nele o cursor e a rolagem da pessoa.
  Future<void> openAt(String id) async {
    h.workspace.openChapter(node(id));
    await settle();
    h.kit.emit(const CursorMoved(kept));
    h.doc.scrollPosition = scrolled;
  }

  group('renomear com a aba aberta', () {
    test('Dado um capítulo aberto e sem alterações, quando o renomeio, então o '
        'arquivo muda, a aba continua no mesmo lugar e com o caminho novo, e a '
        'rolagem e o cursor voltam', () async {
      await openBook();
      await openAt('b');
      await openAt('a');
      final tab = h.doc.currentTab!;
      final index = h.doc.tabs.indexOf(tab);
      final clicks = h.kit.mice.length;

      await h.workspace.renameChapter('a', 'O Poço');
      await settle();

      expect(fileOf('a'), 'capitulos/001-o-poco.odt');
      expect(File('$dir/capitulos/001-o-poco.odt').readAsStringSync(), 'um');
      expect(File('$dir/capitulos/001-um.odt').existsSync(), isFalse);
      expect(h.doc.tabs.indexOf(tab), index);
      expect(h.doc.currentTab, tab);
      expect(h.doc.path, '$dir/capitulos/001-o-poco.odt');
      expect(h.kit.opened.last, '$dir/capitulos/001-o-poco.odt');
      expect(h.doc.scrollPosition, scrolled);
      final click = h.kit.mice.skip(clicks).first;
      expect((click.$2, click.$3), (3001, 20138));
    });

    test(
      'Dado um capítulo aberto numa aba de fundo, quando o renomeio, então o '
      'arquivo muda, e a aba reabre quando volta à tela',
      () async {
        await openBook();
        await openAt('a');
        await openAt('b');
        final background = h.doc.tabs.firstWhere(
          (t) => h.doc.tabPath(t) == '$dir/capitulos/001-um.odt',
        );

        await h.workspace.renameChapter('a', 'O Poço');
        await settle();

        expect(fileOf('a'), 'capitulos/001-o-poco.odt');
        expect(h.doc.tabPath(background), '$dir/capitulos/001-o-poco.odt');
        expect(background.engineId, isNull, reason: 'fica descarregada');
        h.doc.activateTab(background);
        await settle();
        expect(h.kit.opened.last, '$dir/capitulos/001-o-poco.odt');
        expect(h.doc.path, '$dir/capitulos/001-o-poco.odt');
      },
    );

    test('Dado um capítulo aberto e modificado, quando o renomeio e escolho '
        'salvar, então salva, renomeia e reabre no mesmo lugar', () async {
      await openBook();
      await openAt('a');
      h.doc.insertText('mais');
      final tab = h.doc.currentTab!;
      var asked = 0;
      h.workspace.onRenameUnsaved = (title) async {
        expect(title, 'O Poço');
        asked++;
        return RenameUnsavedChoice.save;
      };

      await h.workspace.renameChapter('a', 'O Poço');
      await settle();

      expect(asked, 1);
      expect(h.kit.saved.last.$1, '$dir/capitulos/001-um.odt');
      expect(fileOf('a'), 'capitulos/001-o-poco.odt');
      expect(h.doc.currentTab, tab);
      expect(h.doc.path, '$dir/capitulos/001-o-poco.odt');
      expect(h.doc.scrollPosition, scrolled);
    });

    test('Dado um capítulo aberto e modificado, quando o renomeio e escolho '
        '"agora não", então o título muda e o arquivo não; ao fechar a aba, o '
        'arquivo muda', () async {
      await openBook();
      await openAt('a');
      h.doc.insertText('mais');
      h.workspace.onRenameUnsaved = (_) async => RenameUnsavedChoice.later;

      await h.workspace.renameChapter('a', 'O Poço');
      await settle();

      expect(node('a').title, 'O Poço');
      expect(fileOf('a'), 'capitulos/001-um.odt');
      expect(h.doc.path, '$dir/capitulos/001-um.odt');

      h.workspace.onUnsaved = () async => UnsavedChoice.discard;
      expect(await h.workspace.closeTab(), isTrue);
      await settle();

      expect(fileOf('a'), 'capitulos/001-o-poco.odt');
      expect(File('$dir/capitulos/001-o-poco.odt').existsSync(), isTrue);
    });

    test(
      'Dado que o renomear do arquivo falha no meio do reloadTab, então a aba '
      'reabre o caminho velho, e o título fica o novo',
      () async {
        await openBook();
        await openAt('a');
        // O destino já existe: o renameFile recusa.
        File('$dir/capitulos/001-o-poco.odt').writeAsStringSync('outro');

        await h.workspace.renameChapter('a', 'O Poço');
        await settle();

        expect(node('a').title, 'O Poço');
        expect(fileOf('a'), 'capitulos/001-um.odt');
        expect(h.doc.path, '$dir/capitulos/001-um.odt');
        expect(h.kit.opened.last, '$dir/capitulos/001-um.odt');
        expect(h.doc.isOpen, isTrue);
      },
    );

    test('Dado um capítulo fechado, quando o renomeio, então o arquivo muda na '
        'hora, sem abrir nada', () async {
      await openBook();
      await openAt('b');
      final opened = h.kit.opened.length;

      await h.workspace.renameChapter('a', 'O Poço');

      expect(fileOf('a'), 'capitulos/001-o-poco.odt');
      expect(h.kit.opened.length, opened);
    });
  });

  group('a recuperação acompanha', () {
    test(
      'Dada uma cópia de uma queda de um capítulo fechado, quando o renomeio, '
      'então a cópia passa a apontar para o arquivo novo',
      () async {
        final rec = Directory('${h.dir.path}/recuperacao');
        h.doc.recovery = RecoveryStore(rec, session: 'agora');
        await openBook();
        final crashed = RecoveryStore(rec, session: 'velha')..ensureDir();
        File(crashed.writingPath('velha-1')).writeAsStringSync('odt');
        crashed.commit('velha-1', original: '$dir/capitulos/002-dois.odt');

        await h.workspace.renameChapter('b', 'O Poço');

        expect(fileOf('b'), 'capitulos/002-o-poco.odt');
        expect(
          h.doc.recovery!.pending().single.original,
          '$dir/capitulos/002-o-poco.odt',
        );
      },
    );
  });

  group('acertar ao abrir', () {
    test('Dado um capítulo com uma cópia de recuperação de uma queda, quando o '
        'acerto passa ao abrir, então ele fica como está', () async {
      final rec = Directory('${h.dir.path}/recuperacao');
      final crashed = RecoveryStore(rec, session: 'velha')..ensureDir();
      h.doc.recovery = RecoveryStore(rec, session: 'agora');
      dir = '${h.dir.path}/Livro.psitobook';
      createBookDir(dir);
      File('$dir/capitulos/001-velho.odt').writeAsStringSync('um');
      File(crashed.writingPath('velha-1')).writeAsStringSync('odt');
      crashed.commit('velha-1', original: '$dir/capitulos/001-velho.odt');
      writeBook(
        dir,
        Book(
          title: 'Livro',
          nodes: [
            BookNode(
              id: 'a',
              kind: BookNodeKind.chapter,
              title: 'Um',
              file: 'capitulos/001-velho.odt',
            ),
          ],
        ),
      );

      await h.workspace.openPath(dir);
      await settle();

      expect(fileOf('a'), 'capitulos/001-velho.odt');
    });
  });

  group('apagar um capítulo aberto (o defeito 1)', () {
    test(
      'Dado um capítulo aberto, quando o apago no fichário, então a aba fecha '
      'antes, e o arquivo vai para a lixeira',
      () async {
        await openBook();
        await openAt('b');
        await openAt('a');

        expect(await h.workspace.removeChapter('a'), isTrue);
        await settle();

        expect(
          h.doc.tabs.map(h.doc.tabPath),
          isNot(contains('$dir/capitulos/001-um.odt')),
        );
        expect(File('$dir/lixeira/001-um.odt').existsSync(), isTrue);
        expect(File('$dir/capitulos/001-um.odt').existsSync(), isFalse);
        expect(readBook(dir).find('a'), isNull);
      },
    );

    test('Dado um capítulo aberto e modificado, quando o apago e cancelo a '
        'pergunta, então nada é apagado', () async {
      await openBook();
      await openAt('a');
      h.doc.insertText('mais');
      h.workspace.onUnsaved = () async => UnsavedChoice.cancel;

      expect(await h.workspace.removeChapter('a'), isFalse);

      expect(File('$dir/capitulos/001-um.odt').existsSync(), isTrue);
      expect(readBook(dir).find('a'), isNotNull);
      expect(h.doc.path, '$dir/capitulos/001-um.odt');
    });
  });

  group('restaurar um instantâneo (o defeito 2)', () {
    test('Dado um capítulo aberto, quando restauro um instantâneo, então a aba '
        'fica no mesmo lugar, e a rolagem volta', () async {
      await openBook();
      await openAt('a');
      await openAt('b');
      h.doc.activateTab(h.doc.tabs.first);
      await settle();
      h.doc.scrollPosition = scrolled;
      final tab = h.doc.currentTab!;
      final index = h.doc.tabs.indexOf(tab);
      final at = DateTime(2026, 11, 1, 10);
      final copy = newSnapshotPath(dir, 'a', at);
      File(copy).writeAsStringSync('o texto de antes');
      final s = recordSnapshot(dir, 'a', copy, at: at, words: 4);

      expect(
        await h.workspace.restoreSnapshot(node('a'), s, beforeName: 'Antes'),
        isTrue,
      );
      await settle();

      expect(
        File('$dir/capitulos/001-um.odt').readAsStringSync(),
        'o texto de antes',
      );
      expect(h.doc.tabs.indexOf(tab), index, reason: 'não vai para o fim');
      expect(h.doc.currentTab, tab);
      expect(h.doc.path, '$dir/capitulos/001-um.odt');
      expect(h.doc.scrollPosition, scrolled);
    });
  });
}
