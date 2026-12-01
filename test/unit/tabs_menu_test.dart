// O menu da aba e o fechar de várias (Etapa 7, B4, emenda ao D-054): um laço
// só que pergunta pelas alterações, os fechados que reabrem, o caminho na
// área do sistema e "Mostrar na pasta".
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/l10n/gen/app_localizations.dart';
import 'package:psito_quill/src/commands/command_registry.dart';
import 'package:psito_quill/src/commands/commands_document.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/document/paste_plan.dart';
import 'package:psito_quill/src/document/system_clipboard.dart';
import 'package:psito_quill/src/document/workspace.dart';
import 'package:psito_quill/src/files/open_folder.dart' as folder;

import '../support/harness.dart';

void main() {
  late Harness h;
  late MemoryClipboard clipboard;
  setUp(() {
    clipboard = MemoryClipboard();
    h = Harness(clipboard: clipboard);
  });
  tearDown(() => h.dispose());

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 50));

  /// Abre [names] em abas, e marca como modificadas as de [modified].
  Future<List<String>> openTabs(
    List<String> names, {
    Set<String> modified = const {},
  }) async {
    final paths = <String>[];
    for (final n in names) {
      final p = h.file(n);
      paths.add(p);
      await h.workspace.openPath(p);
      if (modified.contains(n)) h.kit.emitState('.uno:ModifiedStatus', 'true');
    }
    return paths;
  }

  List<String?> shown() => [for (final t in h.doc.tabs) h.doc.tabPath(t)];

  group('fechar várias abas (defeito 1: um laço só)', () {
    test('Dadas quatro abas, a segunda e a quarta com alterações, quando '
        'escolho "Fechar as outras" na primeira e cancelo na quarta, então '
        'a terceira e a segunda fecharam, a quarta ficou, e a primeira '
        'também', () async {
      final p = await openTabs(
        ['a.odt', 'b.odt', 'c.odt', 'd.odt'],
        modified: {'b.odt', 'd.odt'},
      );
      h.doc.activateTab(h.doc.tabs.first);
      final answers = [UnsavedChoice.discard, UnsavedChoice.cancel];
      var asked = 0;
      h.workspace.onUnsaved = () async => answers[asked++];
      expect(await h.workspace.closeOthers(h.doc.tabs.first), isFalse);
      expect(asked, 2);
      expect(shown(), [p[0], p[3]]);
    });

    test('Quando escolho "Fechar as da direita" na segunda de quatro, então '
        'ficam a primeira e a segunda', () async {
      final p = await openTabs(['a.odt', 'b.odt', 'c.odt', 'd.odt']);
      expect(await h.workspace.closeToTheRight(h.doc.tabs[1]), isTrue);
      expect(shown(), [p[0], p[1]]);
    });

    test('Quando escolho "Fechar todas", então não sobra nenhuma, e a pergunta '
        'vem uma vez por aba modificada', () async {
      await openTabs(['a.odt', 'b.odt', 'c.odt'], modified: {'a.odt', 'c.odt'});
      var asked = 0;
      h.workspace.onUnsaved = () async {
        asked++;
        return UnsavedChoice.discard;
      };
      expect(await h.workspace.closeAll(), isTrue);
      expect(asked, 2);
      expect(h.doc.tabs, isEmpty);
    });

    test(
      'Dado o requestExit com duas abas modificadas, quando cancelo na '
      'segunda, então nada sai (o comportamento de hoje, pelo closeTabs)',
      () async {
        await openTabs(['a.odt', 'b.odt'], modified: {'a.odt', 'b.odt'});
        final answers = [UnsavedChoice.discard, UnsavedChoice.cancel];
        var asked = 0;
        h.workspace.onUnsaved = () async => answers[asked++];
        expect(await h.workspace.requestExit(), isFalse);
        expect(asked, 2);
        expect(h.doc.tabs, hasLength(2), reason: 'nenhuma aba fechou');
      },
    );
  });

  group('reabrir a aba fechada (defeito 3: o que não reabre)', () {
    test('Dadas três abas fechadas (um arquivo, um instantâneo e um '
        'documento sem arquivo), quando reabro duas vezes, então volta só o '
        'arquivo, e a segunda vez não faz nada', () async {
      final p = h.file('a.odt');
      await h.workspace.openPath(p);
      h.doc.open(h.file('snap.odt'), viewing: '1 de dez');
      await h.workspace.newDocument();
      expect(h.doc.tabs, hasLength(3));
      expect(await h.workspace.closeAll(), isTrue);
      expect(h.doc.tabs, isEmpty);

      expect(h.workspace.canReopenClosed, isTrue);
      expect(await h.workspace.reopenClosed(), isTrue);
      expect(shown(), [p]);
      expect(h.workspace.canReopenClosed, isFalse);
      expect(await h.workspace.reopenClosed(), isFalse);
      expect(shown(), [p]);
    });

    test('Dada uma cópia recuperada e um modelo aberto como novo, então não '
        'entram nos fechados', () async {
      h.doc.open(h.file('r.odt'), asNew: true);
      await h.workspace.closeAll();
      expect(h.workspace.canReopenClosed, isFalse);
    });

    test('A lista guarda no máximo 10 caminhos, e só na memória', () async {
      for (var i = 0; i < 12; i++) {
        await h.workspace.openPath(h.file('$i.odt'));
        await h.workspace.closeTab();
      }
      var reopened = 0;
      while (h.workspace.canReopenClosed && reopened < 20) {
        await h.workspace.reopenClosed();
        reopened++;
      }
      expect(reopened, 10);
      // Nada no disco (os recentes de arquivos são outra coisa).
      final extra = h.dir
          .listSync()
          .whereType<File>()
          .map((f) => f.uri.pathSegments.last)
          .where((n) => !n.endsWith('.odt') && n != 'recentes.json');
      expect(extra, isEmpty);
    });

    test('Dado um caminho fechado que sumiu do disco, quando reabro, então '
        'abre o seguinte', () async {
      final a = h.file('a.odt'), b = h.file('b.odt');
      await h.workspace.openPath(a);
      await h.workspace.closeTab();
      await h.workspace.openPath(b);
      await h.workspace.closeTab();
      File(b).deleteSync();
      expect(await h.workspace.reopenClosed(), isTrue);
      expect(shown(), [a]);
    });

    test('Dado um caminho fechado que já está numa aba, quando reabro, então '
        'ela vai para a tela', () async {
      final a = h.file('a.odt'), b = h.file('b.odt');
      await h.workspace.openPath(a);
      await h.workspace.closeTab();
      await h.workspace.openPath(b);
      await h.workspace.openPath(a);
      expect(await h.workspace.reopenClosed(), isTrue);
      expect(h.doc.tabs.map(h.doc.tabPath).where((p) => p == a), hasLength(1));
      expect(h.doc.path, a);
    });

    test('Dado um capítulo fechado, quando reabro, então ele abre como '
        'capítulo, e os recentes não mudam', () async {
      final dir = '${h.dir.path}/Livro.psitobook';
      createBookDir(dir);
      File('$dir/capitulos/001-um.odt').writeAsStringSync('um');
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
          ],
        ),
      );
      await h.workspace.openPath(dir);
      await settle();
      expect(h.doc.tabs, hasLength(1), reason: 'o primeiro capítulo abriu');
      await h.workspace.closeTab();
      final before = [...h.recents.paths];
      expect(await h.workspace.reopenClosed(), isTrue);
      await settle();
      expect(h.doc.path, '$dir/capitulos/001-um.odt');
      expect(h.recents.paths, before);
      expect(h.recents.paths.any((p) => p.endsWith('001-um.odt')), isFalse);
    });
  });

  group('copiar o caminho e mostrar na pasta', () {
    test(
      'Quando escolho "Copiar o caminho", então a área tem o caminho como '
      'texto de fora, e o pasteActionFor dá o PastePlain (defeito 2)',
      () async {
        final p = (await openTabs(['a.odt'])).single;
        await h.workspace.copyTabPath(h.doc.tabs.single);
        expect(clipboard.content, isA<ForeignText>());
        expect((clipboard.content as ForeignText).text, p);
        final action = pasteActionFor(
          await clipboard.read(rich: true),
          plainOnly: false,
        );
        expect(action, isA<PastePlain>());
        expect((action as PastePlain).text, p);
      },
    );

    test('Quando escolho "Mostrar na pasta", então o openFolder recebe a '
        'pasta do arquivo', () async {
      await openTabs(['a.odt']);
      final saved = folder.openFolder;
      addTearDown(() => folder.openFolder = saved);
      final opened = <String>[];
      folder.openFolder = (dir) async => opened.add(dir);
      await h.workspace.showTabInFolder(h.doc.tabs.single);
      expect(opened, [h.dir.path]);
    });
  });

  group('mover pelo teclado (B5)', () {
    test('Dada a segunda aba na tela, quando aperto Ctrl+Shift+PgUp, então '
        'ela vai a primeira; de novo, não dá a volta', () async {
      final r = CommandRegistry();
      registerEditorCommands(
        r,
        doc: h.doc,
        workspace: h.workspace,
        l10n: lookupAppLocalizations(const Locale('pt')),
      );
      addTearDown(r.dispose);
      final p = await openTabs(['a.odt', 'b.odt', 'c.odt']);
      h.doc.activateTab(h.doc.tabs[1]);
      expect(r[CommandIds.moveTabLeft]!.enabled, isTrue);
      r.run(CommandIds.moveTabLeft);
      expect(shown(), [p[1], p[0], p[2]]);
      expect(h.doc.path, p[1], reason: 'a mesma aba segue na tela');
      expect(r[CommandIds.moveTabLeft]!.enabled, isFalse);
      expect(r.run(CommandIds.moveTabLeft), isFalse);
      expect(shown(), [p[1], p[0], p[2]]);
      r.run(CommandIds.moveTabRight);
      r.run(CommandIds.moveTabRight);
      expect(shown(), [p[0], p[2], p[1]]);
      expect(r.run(CommandIds.moveTabRight), isFalse);
      for (final scheme in ShortcutScheme.values) {
        final left = r[CommandIds.moveTabLeft]!.shortcuts[scheme]!;
        expect(
          (left.trigger, left.control, left.shift),
          (LogicalKeyboardKey.pageUp, true, true),
        );
      }
    });

    test('abas.reabrir é o Ctrl+Shift+T nos dois jogos e só roda com um '
        'fechado', () async {
      final r = CommandRegistry();
      registerEditorCommands(
        r,
        doc: h.doc,
        workspace: h.workspace,
        l10n: lookupAppLocalizations(const Locale('pt')),
      );
      addTearDown(r.dispose);
      for (final scheme in ShortcutScheme.values) {
        final a = r[CommandIds.reopenTab]!.shortcuts[scheme]!;
        expect(
          (a.trigger, a.control, a.shift),
          (LogicalKeyboardKey.keyT, true, true),
        );
      }
      expect(r[CommandIds.reopenTab]!.enabled, isFalse);
      await openTabs(['a.odt']);
      await h.workspace.closeTab();
      expect(r[CommandIds.reopenTab]!.enabled, isTrue);
    });
  });
}
