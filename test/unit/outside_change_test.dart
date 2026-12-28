// Outro programa mudou o arquivo de uma aba (D-152): nada some, nem o texto
// da tela, nem o do arquivo. Pelo motor falso, numa pasta temporária.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/snapshots.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/outside_change.dart';

import '../support/harness.dart';

void main() {
  late Harness h;
  late String dir, path;
  final outside = File('test/fixtures/capitulo-curto.odt');

  setUp(() {
    h = Harness();
    h.workspace.outside
      ..settle = Duration.zero
      ..names = (
        theirs: 'de fora',
        mine: 'da tela',
        reloaded: 'recarregou',
        failed: 'falhou',
      );
    h.workspace.autoSnapshots = false;
    dir = '${h.dir.path}/Livro.psitobook';
    createBookDir(dir);
    path = '$dir/capitulos/001-um.odt';
    File(path).writeAsStringSync('antes');
    File('$dir/capitulos/002-dois.odt').writeAsStringSync('dois');
    writeBook(
      dir,
      Book(
        title: 'Livro',
        nodes: [
          for (final (i, t) in ['um', 'dois'].indexed)
            BookNode(
              id: 'c${i + 1}',
              kind: BookNodeKind.chapter,
              title: t,
              file: 'capitulos/00${i + 1}-$t.odt',
            ),
        ],
      ),
    );
  });
  tearDown(() => h.dispose());

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 50));
  Future<void> openChapter() async {
    await h.workspace.openBook(dir);
    await h.workspace.openPath(path);
    await settle();
    h.kit.opened.clear();
  }

  void changeOutside([String? p]) => outside.copySync(p ?? path);
  List<Snapshot> versions() => listSnapshots(dir, 'c1');
  void answer(OutsideChoice c) =>
      h.workspace.outside.ask = ({required inBook}) async => c;

  test('Dado um arquivo que ninguém mudou, quando salvo duas vezes, então '
      'nada pergunta', () async {
    h.workspace.outside.ask = ({required inBook}) async => fail('não mudou');
    await openChapter();
    h.doc.insertText('x');
    expect(await h.workspace.save(), isTrue);
    h.doc.insertText('y');
    expect(await h.workspace.save(), isTrue);
    await h.workspace.outside.check();
    expect(h.kit.opened, isEmpty);
    expect(versions(), isEmpty);
  });

  test('Quando fico com o meu, então o do arquivo vira um instantâneo antes '
      'de salvar', () async {
    await openChapter();
    h.doc.insertText('x');
    changeOutside();
    var inBookAsked = false;
    h.workspace.outside.ask = ({required inBook}) async {
      inBookAsked = inBook;
      return OutsideChoice.mine;
    };
    expect(await h.workspace.save(), isTrue);
    expect(inBookAsked, isTrue);
    expect(h.kit.saved.single.$1, path);
    final s = versions().single;
    expect(s.name, 'de fora');
    expect(
      File(snapshotPath(dir, 'c1', s)).readAsBytesSync(),
      outside.readAsBytesSync(),
    );
  });

  test('Quando uso o do arquivo, então o meu vira um instantâneo, a aba lê '
      'o arquivo e nada é salvo', () async {
    await openChapter();
    h.doc.insertText('x');
    changeOutside();
    answer(OutsideChoice.theirs);
    expect(await h.workspace.save(), isFalse);
    await settle();
    expect(h.kit.saved, isEmpty);
    expect(h.kit.opened, [path]);
    expect(h.doc.isOpen, isTrue);
    expect(h.doc.changedOutside(h.doc.currentTab!), isFalse);
    expect(versions().single.name, 'da tela');
    expect((h.doc.message! as NoticeMessage).text, 'recarregou');
    expect(File(path).readAsBytesSync(), outside.readAsBytesSync());
  });

  test('Quando decido depois, então nada muda; o foco não pergunta de novo, '
      'e o salvar pergunta', () async {
    await openChapter();
    h.doc.insertText('x');
    changeOutside();
    var asked = 0;
    h.workspace.outside.ask = ({required inBook}) async {
      asked++;
      return OutsideChoice.later;
    };
    await h.workspace.outside.check();
    await h.workspace.outside.check();
    expect(asked, 1);
    expect(await h.workspace.save(), isFalse);
    expect(asked, 2);
    expect(h.kit.saved, isEmpty);
    expect(h.doc.modified, isTrue);
    expect(versions(), isEmpty);
  });

  test('Dada a pergunta do salvar na tela, quando a janela volta, então não '
      'abre outra por cima', () async {
    await openChapter();
    h.doc.insertText('x');
    changeOutside();
    final gate = Completer<OutsideChoice>();
    var asked = 0;
    h.workspace.outside.ask = ({required inBook}) {
      asked++;
      return gate.future;
    };
    final saving = h.workspace.save();
    await h.workspace.outside.check();
    expect(asked, 1);
    gate.complete(OutsideChoice.mine);
    expect(await saving, isTrue);
  });

  test('Sem nada por salvar, quando a janela volta, então a aba lê o arquivo '
      'sozinha, e o de antes vira um instantâneo', () async {
    h.workspace.outside.ask = ({required inBook}) async => fail('não pergunta');
    await openChapter();
    changeOutside();
    await h.workspace.outside.check();
    await settle();
    expect(h.kit.opened, [path]);
    expect(versions().single.name, 'da tela');
    await h.workspace.outside.check();
    expect(h.kit.opened, hasLength(1));
  });

  test('Dado um arquivo pela metade, quando a janela volta, então a aba não '
      'o lê', () async {
    await openChapter();
    final bytes = outside.readAsBytesSync();
    File(path).writeAsBytesSync(bytes.sublist(0, bytes.length ~/ 2));
    await h.workspace.outside.check();
    expect(h.kit.opened, isEmpty);
    expect(h.doc.isOpen, isTrue);
  });

  test('Dada uma aba de fundo mudada por fora, quando volto a ela, então ela '
      'lê o arquivo', () async {
    await openChapter();
    final tab = h.doc.currentTab!;
    await h.workspace.openPath('$dir/capitulos/002-dois.odt');
    await settle();
    changeOutside();
    h.kit.opened.clear();
    h.doc.activateTab(tab);
    await settle();
    expect(h.kit.opened, [path]);
  });

  test('Fora de um livro, o texto que não fica vai para um arquivo ao lado, '
      'sem apagar o que já havia', () async {
    final loose = h.file('conto.odt');
    File('${h.dir.path}/conto (de fora).odt').writeAsStringSync('outro');
    await h.workspace.openPath(loose);
    h.doc.insertText('x');
    changeOutside(loose);
    answer(OutsideChoice.mine);
    expect(await h.workspace.save(), isTrue);
    expect(
      File('${h.dir.path}/conto (de fora 2).odt').readAsBytesSync(),
      outside.readAsBytesSync(),
    );
    expect(
      File('${h.dir.path}/conto (de fora).odt').readAsStringSync(),
      'outro',
    );

    h.doc.insertText('y');
    File(loose).writeAsBytesSync([...outside.readAsBytesSync(), 0]);
    outside.copySync(loose);
    answer(OutsideChoice.theirs);
    expect(await h.workspace.save(), isFalse);
    expect(File('${h.dir.path}/conto (da tela).odt').existsSync(), isTrue);
  });

  test('Dado que o texto de fora não se guarda, então nada é salvo', () async {
    await openChapter();
    h.doc.insertText('x');
    changeOutside();
    answer(OutsideChoice.mine);
    // No lugar da pasta das versões há um arquivo.
    File('$dir/$versionsDir').writeAsStringSync('');
    expect(await h.workspace.save(), isFalse);
    expect(h.kit.saved, isEmpty);
    expect((h.doc.message! as NoticeMessage).text, 'falhou');
  });
}
