import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/book/snapshots.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/files/lo_lock.dart';

import '../support/harness.dart';

void main() {
  late Harness h;
  setUp(() => h = Harness());
  tearDown(() => h.dispose());

  test('abrir põe nos recentes', () async {
    final p = h.file('cap.odt');
    await h.workspace.openPath(p);
    expect(h.doc.isOpen, isTrue);
    expect(h.recents.paths, [p]);
  });

  test('arquivo que sumiu sai dos recentes quando não abre', () async {
    h.kit.openFails = true;
    h.recents.add('/nao/existe.odt');
    await h.workspace.openPath('/nao/existe.odt');
    expect(h.doc.docStatus, DocStatus.failed);
    expect(h.recents.paths, isEmpty);
  });

  test('trava velha do próprio Quill é apagada, e abre editável', () async {
    final p = h.file('cap.odt');
    h.lock(p);
    await h.workspace.openPath(p);
    expect(LoLock.fileFor(p).existsSync(), isFalse);
    expect(h.doc.readOnly, isFalse);
  });

  test(
    'trava de outro abre só leitura, com o nome de quem está com o arquivo',
    () async {
      final p = h.file('cap.odt');
      h.lock(
        p,
        profile: 'file:///home/eu/.config/libreoffice/4',
        user: 'maria',
      );
      await h.workspace.openPath(p);
      expect(h.doc.readOnly, isTrue);
      expect(h.doc.lockOwner, 'maria');
      h.doc.uno('.uno:Bold');
      expect(h.kit.unoCommands, isEmpty, reason: 'só leitura não edita');
    },
  );

  test('salvar sem arquivo pergunta onde; cancelar não salva', () async {
    h.doc.open('');
    expect(await h.workspace.save(), isFalse);
    expect(h.dialogs.saves, ['Sem título.odt']);
    expect(h.kit.saved, isEmpty);
    h.dialogs.saveAnswer = '${h.dir.path}/novo.docx';
    expect(await h.workspace.save(), isTrue);
    expect(h.kit.saved.single, ('${h.dir.path}/novo.docx', 'docx'));
    expect(h.doc.path, '${h.dir.path}/novo.docx');
  });

  test(
    'abas: novo e abrir não perguntam nada, cada um numa aba (D-054)',
    () async {
      final p = h.file('cap.odt');
      await h.workspace.openPath(p);
      h.doc.insertText('olá');
      h.workspace.onUnsaved = () async => fail('não devia perguntar');
      await h.workspace.newDocument();
      expect(h.doc.tabs, hasLength(2));
      expect(h.doc.tabModified(h.doc.tabs.first), isTrue);
    },
  );

  test('abrir um arquivo já aberto só traz a aba dele', () async {
    final a = h.file('a.odt'), b = h.file('b.odt');
    await h.workspace.openPath(a);
    await h.workspace.openPath(b);
    await h.workspace.openPath(a);
    expect(h.doc.tabs, hasLength(2));
    expect(h.doc.path, a);
    expect(h.kit.opened, [a, b]);
  });

  test(
    'fechar a aba com alterações: Cancelar fica; Salvar salva e fecha',
    () async {
      final p = h.file('cap.odt');
      await h.workspace.openPath(p);
      await h.workspace.openPath(h.file('outro.odt'));
      final cap = h.doc.tabs.first;
      h.doc.activateTab(cap);
      h.doc.insertText('olá');
      h.doc.activateTab(h.doc.tabs.last);

      h.workspace.onUnsaved = () async => UnsavedChoice.cancel;
      expect(await h.workspace.closeTab(cap), isFalse);
      expect(h.doc.tabs, hasLength(2));
      expect(h.doc.currentTab, cap, reason: 'a pergunta vem com a aba na tela');

      h.workspace.onUnsaved = () async => UnsavedChoice.save;
      expect(await h.workspace.closeTab(cap), isTrue);
      expect(h.kit.saved.single.$1, p);
      expect(h.doc.tabs, hasLength(1));
    },
  );

  test(
    'sair pergunta por aba com alterações; Cancelar em uma não sai',
    () async {
      await h.workspace.openPath(h.file('a.odt'));
      h.doc.insertText('x');
      await h.workspace.openPath(h.file('b.odt'));
      await h.workspace.openPath(h.file('c.odt'));
      h.doc.insertText('y');
      final asked = <String?>[];
      h.workspace.onUnsaved = () async {
        asked.add(h.doc.path);
        return asked.length == 1 ? UnsavedChoice.discard : UnsavedChoice.cancel;
      };
      expect(await h.workspace.requestExit(), isFalse);
      expect(asked, [h.file('a.odt'), h.file('c.odt')]);
      expect(h.doc.tabs, hasLength(3));

      h.workspace.onUnsaved = () async => UnsavedChoice.discard;
      expect(await h.workspace.requestExit(), isTrue);
      expect(h.doc.tabs, isEmpty);
      expect(h.kit.openIds, isEmpty);
    },
  );

  test('sem ninguém para perguntar, nada se perde (cancela)', () async {
    await h.workspace.openPath(h.file('cap.odt'));
    h.doc.insertText('x');
    expect(await h.workspace.requestExit(), isFalse);
    expect(h.doc.isOpen, isTrue);
  });

  test('sair sem alterações fecha o documento no motor', () async {
    await h.workspace.openPath(h.file('cap.odt'));
    expect(await h.workspace.requestExit(), isTrue);
    expect(h.doc.docStatus, DocStatus.none);
  });

  test('Abrir pelo diálogo; cancelar não faz nada', () async {
    await h.workspace.openWithDialog();
    expect(h.kit.opened, isEmpty);
    h.dialogs.openAnswer = h.file('b.docx');
    await h.workspace.openWithDialog();
    expect(h.kit.opened.single, h.dialogs.openAnswer);
  });
  group('nada de dentro do livro nos recentes (A3)', () {
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 50));

    /// Um livro com dois capítulos, fechado.
    String livro() {
      final dir = '${h.dir.path}/Livro.psitobook';
      createBookDir(dir);
      for (final f in ['001-um', '002-dois']) {
        File('$dir/capitulos/$f.odt').writeAsStringSync('x');
      }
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
      return dir;
    }

    test('Dado um livro aberto com o capítulo numa aba, quando ele é aberto de '
        'novo, os recentes têm o livro e não o capítulo', () async {
      final dir = livro();
      await h.workspace.openPath(dir);
      await settle();
      final um = h.workspace.book.book!.chapters.first;
      expect(h.doc.path, '$dir/capitulos/001-um.odt');
      h.workspace.openChapter(um);
      await settle();
      expect(h.recents.paths, [dir]);
    });

    test('Dado o livro fechado, quando um capítulo é aberto pelo "Abrir", '
        'entra o livro', () async {
      final dir = livro();
      h.dialogs.openAnswer = '$dir/capitulos/002-dois.odt';
      await h.workspace.openWithDialog();
      await settle();
      expect(h.doc.path, '$dir/capitulos/002-dois.odt');
      expect(h.recents.paths, [dir]);
    });

    test('Quando um capítulo é salvo como um arquivo fora do livro, entra o '
        'arquivo novo', () async {
      final dir = livro();
      await h.workspace.openPath(dir);
      await settle();
      final copia = '${h.dir.path}/copia.odt';
      h.dialogs.saveAnswer = copia;
      expect(await h.workspace.saveAs(), isTrue);
      expect(h.recents.paths, [copia, dir]);
    });

    test(
      'Quando se salva como para dentro da pasta de um livro, entra o livro',
      () async {
        final dir = livro();
        await h.workspace.openPath(h.file('carta.odt'));
        h.dialogs.saveAnswer = '$dir/capitulos/003-carta.odt';
        expect(await h.workspace.saveAs(), isTrue);
        expect(h.recents.paths.first, dir);
        expect(h.recents.paths, isNot(contains(h.dialogs.saveAnswer)));
      },
    );

    test(
      'Quando um instantâneo abre para comparar, os recentes não mudam',
      () async {
        final dir = livro();
        await h.workspace.openPath(dir);
        await settle();
        final um = h.workspace.book.book!.chapters.first;
        final s = Snapshot(file: '20260201-000000.odt', at: DateTime(2026, 2));
        File(snapshotPath(dir, um.id, s))
          ..parent.createSync(recursive: true)
          ..writeAsStringSync('x');
        final antes = h.recents.paths;
        expect(h.workspace.viewSnapshot(um, s, label: 'versão'), isTrue);
        await settle();
        expect(h.doc.path, snapshotPath(dir, um.id, s));
        expect(h.recents.paths, antes);
      },
    );

    test('Dados A e B abertos seguidos, sem esperar, os dois entram', () async {
      final a = h.file('a.odt'), b = h.file('b.odt');
      // O motor responde depois: o B é pedido antes de o A abrir.
      h.kit.holdOpens = true;
      await h.workspace.openPath(a);
      await h.workspace.openPath(b);
      h.kit.finishOpens();
      await settle();
      expect(h.doc.tabs, hasLength(2));
      expect(h.recents.paths, unorderedEquals([a, b]));
    });

    test('o construtor limpa os recentes que já tinham um capítulo', () async {
      final dir = livro();
      final velho = Harness();
      addTearDown(velho.dispose);
      velho.recents
        ..add('$dir/capitulos/001-um.odt')
        ..add('/carta.odt');
      final ws = Workspace(
        doc: velho.doc,
        recents: velho.recents,
        dialogs: velho.dialogs,
        locks: LockInspector(profileUrl: testProfileUrl, hostname: testHost),
      );
      addTearDown(ws.dispose);
      expect(velho.recents.paths, ['/carta.odt', dir]);
    });
  });

  group('o aviso de formato (C2)', () {
    /// Abre [name] e conta as perguntas; responde [choice].
    Future<List<String>> abrir(
      String name, {
      ForeignFormatChoice choice = ForeignFormatChoice.keep,
    }) async {
      final perguntas = <String>[];
      h.workspace.onForeignFormat = (path) async {
        perguntas.add(path);
        return choice;
      };
      await h.workspace.openPath(h.file(name));
      return perguntas;
    }

    test('Dado um .docx aberto, quando salvo duas vezes, pergunta só na '
        'primeira', () async {
      final perguntas = await abrir('a.docx');
      expect(await h.workspace.save(), isTrue);
      expect(await h.workspace.save(), isTrue);
      expect(perguntas, ['${h.dir.path}/a.docx']);
      expect(h.kit.saved, hasLength(2));
    });

    test('Dado keep, salva em docx', () async {
      await abrir('a.docx');
      expect(await h.workspace.save(), isTrue);
      expect(h.kit.saved.single, ('${h.dir.path}/a.docx', 'docx'));
    });

    test('Dado useOdt, abre o "Salvar como" com x.odt sugerido', () async {
      await abrir('a.docx', choice: ForeignFormatChoice.useOdt);
      expect(await h.workspace.save(), isFalse, reason: 'a janela cancelou');
      expect(h.dialogs.saves, ['a.odt']);
      expect(h.kit.saved, isEmpty);
      h.dialogs.saveAnswer = '${h.dir.path}/a.odt';
      expect(await h.workspace.save(), isTrue);
      expect(h.kit.saved.single, ('${h.dir.path}/a.odt', 'odt'));
    });

    test('Dado cancel, não salva e devolve false', () async {
      await abrir('a.docx', choice: ForeignFormatChoice.cancel);
      expect(await h.workspace.save(), isFalse);
      expect(h.kit.saved, isEmpty);
      expect(h.dialogs.saves, isEmpty);
    });

    test('Dado um .odt, nunca pergunta', () async {
      final perguntas = await abrir('a.odt');
      expect(await h.workspace.save(), isTrue);
      expect(perguntas, isEmpty);
    });

    test('Dado um .rtf aberto, pergunta', () async {
      final perguntas = await abrir('a.rtf');
      expect(await h.workspace.save(), isTrue);
      expect(perguntas, ['${h.dir.path}/a.rtf']);
      expect(h.kit.saved.single, ('${h.dir.path}/a.rtf', 'rtf'));
    });

    test(
      'Ao sair com um .docx modificado e "Salvar", pergunta o formato',
      () async {
        final perguntas = await abrir('a.docx');
        h.doc.insertText('x');
        h.workspace.onUnsaved = () async => UnsavedChoice.save;
        expect(await h.workspace.requestExit(), isTrue);
        expect(perguntas, ['${h.dir.path}/a.docx']);
        expect(h.kit.saved.single.$2, 'docx');
      },
    );

    test('Depois de salvar como .docx, o Ctrl+S seguinte pergunta', () async {
      final perguntas = await abrir('a.odt');
      h.dialogs.saveAnswer = '${h.dir.path}/a.docx';
      expect(await h.workspace.saveAs(), isTrue);
      expect(
        perguntas,
        isEmpty,
        reason: 'quem escolheu o formato foi a pessoa',
      );
      expect(await h.workspace.save(), isTrue);
      expect(perguntas, ['${h.dir.path}/a.docx']);
    });

    test('Sem ninguém para perguntar, salva no formato do nome', () async {
      await h.workspace.openPath(h.file('a.docx'));
      expect(await h.workspace.save(), isTrue);
      expect(h.kit.saved.single.$2, 'docx');
    });

    test(
      'Com o documento só leitura, vai ao "Salvar como" sem o aviso',
      () async {
        final p = h.file('a.docx');
        h.lock(p, profile: 'file:///home/eu/.config/libreoffice/4');
        final perguntas = <String>[];
        h.workspace.onForeignFormat = (path) async {
          perguntas.add(path);
          return ForeignFormatChoice.keep;
        };
        await h.workspace.openPath(p);
        expect(h.doc.readOnly, isTrue);
        expect(await h.workspace.save(), isFalse);
        expect(h.dialogs.saves, ['a.docx']);
        expect(perguntas, isEmpty);
      },
    );
  });
}
