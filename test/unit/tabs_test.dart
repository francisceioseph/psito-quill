// As abas de documentos (D-054): vários documentos no motor, um na tela.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/fodt.dart' show TextHit;
import 'package:psito_quill/src/document/search.dart';
import 'package:psito_quill/src/kit/fake/fake_quill_kit.dart';
import 'package:psito_quill/src/kit/lok/quill_macros.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';

void main() {
  late FakeQuillKit kit;
  late DocumentController doc;

  setUp(() {
    kit = FakeQuillKit();
    doc = DocumentController(kit)..start();
  });
  tearDown(() => doc.dispose());

  test('abrir dois: duas abas no motor, a segunda na tela', () {
    doc.open('/a.odt');
    doc.open('/b.odt');
    expect(doc.tabs, hasLength(2));
    expect(doc.path, '/b.odt');
    expect(kit.openIds, hasLength(2));
    expect(doc.currentTab, doc.tabs.last);
  });

  test('trocar de aba: o motor troca, e cada uma guarda o seu estado', () {
    doc.open('/a.odt');
    doc.setZoom(1.5);
    doc.insertText('primeiro');
    kit.emitState('.uno:Bold', 'true');
    doc.open('/b.odt');
    kit.emitState('.uno:ModifiedStatus', 'true');
    expect(doc.isOn('.uno:Bold'), isFalse);
    expect(doc.zoom, 1.0);
    final a = doc.tabs.first, b = doc.tabs.last;
    final rev = doc.tabRevision;
    doc.activateTab(a);
    expect(doc.tabRevision, greaterThan(rev));
    expect(kit.activeId, a.engineId);
    expect(doc.path, '/a.odt');
    expect(doc.zoom, 1.5);
    expect(kit.text, 'primeiro');
    expect(doc.isOn('.uno:Bold'), isTrue);
    expect(doc.tabModified(b), isTrue);
    expect(doc.tabPath(b), '/b.odt');
    doc.cycleTab();
    expect(doc.path, '/b.odt');
    expect(doc.modified, isTrue);
    expect(doc.isOn('.uno:Bold'), isFalse);
  });

  test('um documento novo e vazio dá lugar ao que se abre', () {
    doc.open('');
    doc.open('/a.odt');
    expect(doc.tabs, hasLength(1));
    expect(kit.openIds, hasLength(1));
    expect(doc.path, '/a.odt');
  });

  test('um documento novo com alterações fica', () {
    doc.open('');
    kit.emitState('.uno:ModifiedStatus', 'true');
    doc.open('/a.odt');
    expect(doc.tabs, hasLength(2));
  });

  test(
    'fechar a aba da tela traz a vizinha; fechar a última não deixa nenhuma',
    () async {
      doc.open('/a.odt');
      doc.open('/b.odt');
      doc.open('/c.odt');
      doc.activateTab(doc.tabs[1]);
      await doc.closeTab(doc.currentTab!);
      expect(doc.tabs.map(doc.tabPath), ['/a.odt', '/c.odt']);
      expect(doc.path, '/c.odt');
      expect(kit.activeId, doc.currentTab!.engineId);
      await doc.closeTab(doc.tabs.first);
      expect(doc.tabs, hasLength(1));
      expect(doc.path, '/c.odt');
      await doc.closeTab(doc.currentTab!);
      expect(doc.tabs, isEmpty);
      expect(doc.docStatus, DocStatus.none);
      expect(kit.openIds, isEmpty);
    },
  );

  test('fechar tudo fecha todos no motor', () async {
    doc.open('/a.odt');
    doc.open('/b.odt');
    await doc.close();
    expect(kit.openIds, isEmpty);
    expect(doc.tabs, isEmpty);
    expect(doc.docStatus, DocStatus.none);
  });

  test(
    'até o motor confirmar a troca, os eventos do documento anterior saem',
    () {
      final slow = _SlowKit();
      final d = DocumentController(slow)..start();
      d.open('/a.odt');
      d.open('/b.odt');
      d.activateTab(d.tabs.first);
      // Atrasado, do /b.odt: não pode cair no /a.odt.
      slow.emitState('.uno:Bold', 'true');
      slow.emit(const CursorMoved(Rect.fromLTWH(9, 9, 20, 280)));
      expect(d.isOn('.uno:Bold'), isFalse);
      slow.confirm();
      slow.emitState('.uno:Italic', 'true');
      expect(d.isOn('.uno:Italic'), isTrue);
      d.dispose();
    },
  );

  test('o limite: além de 8, a aba salva usada há mais tempo sai do motor e reabre ao voltar', () {
    for (var i = 0; i < DocumentController.maxLoadedTabs + 1; i++) {
      doc.open('/cap$i.odt');
    }
    expect(doc.tabs, hasLength(9));
    expect(kit.openIds, hasLength(DocumentController.maxLoadedTabs));
    final first = doc.tabs.first;
    expect(first.engineId, isNull);
    final opens = kit.opened.length;
    doc.activateTab(first);
    expect(kit.opened.length, opens + 1);
    expect(kit.opened.last, '/cap0.odt');
    expect(doc.path, '/cap0.odt');
    expect(doc.isOpen, isTrue);
    // Reabrir de novo passou do limite: outra salva saiu.
    expect(kit.openIds, hasLength(DocumentController.maxLoadedTabs));
  });

  test(
    'fechar (Ctrl+W) uma aba que o limite está reabrindo: espera abrir e fecha',
    () async {
      for (var i = 0; i < DocumentController.maxLoadedTabs + 1; i++) {
        doc.open('/cap$i.odt');
      }
      final first = doc.tabs.first;
      expect(first.engineId, isNull);
      kit.holdOpens = true;
      doc.activateTab(first);
      final closing = doc.closeTab(first);
      await Future<void>.delayed(Duration.zero);
      kit.finishOpens();
      await closing;
      // A vizinha que vem para a tela também estava descarregada: reabre.
      kit
        ..holdOpens = false
        ..finishOpens();
      expect(doc.tabs, isNot(contains(first)));
      expect(doc.tabs, hasLength(DocumentController.maxLoadedTabs));
      expect(doc.currentTab, isNotNull);
      expect(kit.activeId, doc.currentTab!.engineId);
    },
  );

  test('o limite não fecha uma aba com alterações', () {
    doc.open('/cap0.odt');
    kit.emitState('.uno:ModifiedStatus', 'true');
    for (var i = 1; i < DocumentController.maxLoadedTabs + 1; i++) {
      doc.open('/cap$i.odt');
    }
    expect(doc.tabs.first.engineId, isNotNull);
    expect(doc.tabs[1].engineId, isNull);
  });

  group('o papel das abas de fundo', () {
    test(
      'mudar o tema com outra aba na tela: a de fundo ganha o papel ao voltar',
      () {
        doc.setPaperScheme('PsitoQuillClaro');
        doc.open('/a.odt');
        doc.open('/b.odt');
        final a = doc.tabs.first;
        doc.setPaperScheme('PsitoQuillSepia');
        doc.activateTab(a);
        expect(kit.paperSchemes[a.engineId], 'PsitoQuillSepia');
      },
    );

    test('trocar de aba sem mudar o tema não manda o ChangeTheme', () {
      doc.setPaperScheme('PsitoQuillClaro');
      doc.open('/a.odt');
      doc.open('/b.odt');
      kit.unoCommands.clear();
      doc.activateTab(doc.tabs.first);
      doc.activateTab(doc.tabs.last);
      expect(kit.unoCommands, isNot(contains('.uno:ChangeTheme')));
    });

    test('o documento que abre ganha o papel escolhido antes', () {
      doc.setPaperScheme('PsitoQuillSepia');
      doc.open('/a.odt');
      expect(kit.paperSchemes[doc.currentTab!.engineId], 'PsitoQuillSepia');
    });

    test('uma aba que o limite descarregou ganha o papel ao reabrir', () {
      doc.setPaperScheme('PsitoQuillClaro');
      for (var i = 0; i < DocumentController.maxLoadedTabs + 1; i++) {
        doc.open('/cap$i.odt');
      }
      final descarregada = doc.tabs[0];
      expect(descarregada.engineId, isNull);
      doc.setPaperScheme('PsitoQuillSepia');
      doc.activateTab(descarregada);
      expect(kit.paperSchemes[descarregada.engineId], 'PsitoQuillSepia');
    });
  });

  group('colar entre abas (C1)', () {
    late DocumentController d;

    setUp(() {
      d = DocumentController(kit)..start();
    });
    tearDown(() => d.dispose());

    void copyIn(String text) {
      kit
        ..selectedText = text
        ..emit(const SelectionChanged([Rect.fromLTWH(0, 0, 10, 10)]));
      d.copy();
    }

    test(
      'colar numa aba nova o que se copiou em outra cola a seleção guardada, '
      'não a área do LOK (que é de cada documento)',
      () async {
        d.open('/capitulo.odt');
        copyIn('parágrafos do capítulo');
        d.open('');
        await d.paste();
        expect(kit.text, 'parágrafos do capítulo');
        expect(kit.unoCommands, isNot(contains('.uno:Paste')));
        expect(kit.pasted, isEmpty, reason: 'com a formatação, não o texto');
      },
    );

    test(
      'a aba de origem fechada: cola a guardada, com a formatação',
      () async {
        d.open('/capitulo.odt');
        final capitulo = d.currentTab!;
        copyIn('um trecho');
        d.open('/outro.odt');
        await d.closeTab(capitulo);
        await d.paste();
        expect(kit.text, 'um trecho');
        expect(kit.pasted, isEmpty);
      },
    );

    test('o que veio de fora do Quill só como texto cola como texto '
        'simples', () async {
      d.open('/capitulo.odt');
      copyIn('um trecho');
      kit.setForeignClipboard(text: 'de outro programa');
      await d.paste();
      expect(kit.pasted, ['de outro programa']);
      expect(kit.unoCommands.last, quillMacro('Copiar'));
    });

    test(
      'Dado que copiei no Quill, quando colo em outra aba, então a macro '
      'Colar roda lá, com a formatação, e a área continua do Quill',
      () async {
        d.open('/capitulo.odt');
        copyIn('um trecho');
        d.open('/outro.odt');
        await d.paste();
        expect(kit.unoCommands.last, quillMacro('Colar'));
        expect(kit.clipboardOwner, ClipboardOrigin.quill);
      },
    );
  });

  group('O cursor quieto (A1, D-100)', () {
    test('Dada uma aba descarregada pelo limite, quando volto a ela, então o '
        'cursor fica quieto e volta por um clique no lugar guardado', () {
      _reopenFirst(doc, kit);
      expect(doc.cursorQuiet, isTrue);
      final click = kit.mice.where((m) => m.$1 == MouseEventType.down).last;
      expect((click.$2, click.$3), (3001, 20138));
    });

    test(
      'Dada uma aba carregada, quando troco para ela, então não fica quieta',
      () {
        doc.open('/a.odt');
        doc.open('/b.odt');
        doc.activateTab(doc.tabs.first);
        expect(doc.cursorQuiet, isFalse);
      },
    );

    test('Dado o cursor quieto, o que o Quill pede sozinho não o desliga', () {
      _reopenFirst(doc, kit);
      doc.setViewLayout(columns: 2);
      doc.setZoom(1.5);
      expect(doc.cursorQuiet, isTrue);
    });

    // Cada entrada da pessoa: uma que escape deixa a página parada enquanto
    // ela digita, o que é pior que o defeito.
    final entries = <String, Future<void> Function(DocumentController)>{
      'a tecla': (d) async => d.postKey(0, 1024),
      'o texto': (d) async => d.insertText('a'),
      'a pré-edição': (d) async => d.composeText('´'),
      'cancelar a pré-edição': (d) async => d.cancelComposition(),
      'o clique': (d) async =>
          d.postMouse(MouseEventType.down, const Offset(10, 10)),
      'o clique direito': (d) async =>
          d.requestContextMenu(const Offset(10, 10)),
      'um comando': (d) async => d.undo(),
      'selecionar tudo': (d) async => d.selectAll(),
      'o começo do documento': (d) async => d.goToStart(),
      'a busca': (d) async => d.find(const SearchQuery('poço')),
      'uma ocorrência': (d) async => d.goToHit(
        const TextHit(page: 1, before: 'o ', match: 'poço', after: ' fundo'),
      ),
      'o marcador': (d) async => d.goToBookmark('m'),
      'o menu do motor': (d) async => d.runEngineCommand('.uno:Copy'),
      'a ortografia': (d) async => d.toggleSpellOnline(),
      'as alterações': (d) async => d.nextChange(),
      'mostrar as alterações': (d) async => d.toggleShowChanges(),
      'colar': (d) async => d.paste(),
      'colar sem formatação': (d) async => d.pastePlain(),
    };
    for (final MapEntry(key: name, value: act) in entries.entries) {
      test(
        'Dado o cursor quieto, quando a pessoa usa $name, então ele desliga',
        () async {
          _reopenFirst(doc, kit);
          kit.setForeignClipboard(text: 'de fora');
          await act(doc);
          expect(doc.cursorQuiet, isFalse);
        },
      );
    }
  });

  group('mover as abas (Etapa 7, B5)', () {
    List<String?> order() => [for (final t in doc.tabs) doc.tabPath(t)];

    test('Dadas três abas, quando movo a terceira para o começo, então a '
        'ordem muda, e o tabRevision e a aba da tela não mudam', () {
      doc
        ..open('/a.odt')
        ..open('/b.odt')
        ..open('/c.odt');
      doc.activateTab(doc.tabs[1]);
      final rev = doc.tabRevision, current = doc.currentTab;
      final used = doc.tabs.map((t) => t.lastUsed).toList();
      var notified = 0;
      doc.addListener(() => notified++);
      doc.moveTab(doc.tabs[2], 0);
      expect(order(), ['/c.odt', '/a.odt', '/b.odt']);
      expect(doc.tabRevision, rev, reason: 'a aba da tela não mudou');
      expect(doc.currentTab, current);
      expect(notified, 1);
      expect(
        doc.tabs.map((t) => t.lastUsed).toSet(),
        used.toSet(),
        reason: 'o lastUsed não muda',
      );
      expect(kit.activeId, current!.engineId, reason: 'o motor não sabe');
    });

    test('moveTab para onde já está, ou fora da fileira, não faz nada', () {
      doc
        ..open('/a.odt')
        ..open('/b.odt');
      var notified = 0;
      doc.addListener(() => notified++);
      doc.moveTab(doc.tabs[1], 1);
      doc.moveTab(doc.tabs[1], 5);
      expect(order(), ['/a.odt', '/b.odt']);
      expect(notified, 0);
    });

    test('Dado um instantâneo aberto do capítulo A, e a aba A arrastada para '
        'o fim, quando fecho o instantâneo, então a tela volta para o A '
        '(defeito 1)', () async {
      doc
        ..open('/a.odt')
        ..open('/b.odt');
      final a = doc.tabs.first;
      doc.activateTab(a);
      doc.open('/snap.odt', viewing: 'ontem');
      expect(order(), ['/a.odt', '/snap.odt', '/b.odt']);
      final snap = doc.currentTab!;
      // A aba A vai para o fim: a da esquerda do instantâneo é outra agora.
      doc.moveTab(a, doc.tabs.length - 1);
      expect(order(), ['/snap.odt', '/b.odt', '/a.odt']);
      await doc.closeTab(snap);
      expect(doc.currentTab, a);
    });

    test(
      'Dado um instantâneo cuja aba de origem já fechou, quando fecho o '
      'instantâneo, então volta pela regra de antes (a da esquerda)',
      () async {
        doc
          ..open('/a.odt')
          ..open('/b.odt');
        doc.activateTab(doc.tabs.first);
        doc.open('/snap.odt', viewing: 'ontem');
        final snap = doc.currentTab!;
        await doc.closeTab(doc.tabs.first);
        expect(order(), ['/snap.odt', '/b.odt']);
        await doc.closeTab(snap);
        expect(doc.path, '/b.odt');
      },
    );
  });
}

/// A primeira de nove abas, descarregada pelo limite e reaberta agora, com o
/// cursor quieto (A1, D-100).
void _reopenFirst(DocumentController d, FakeQuillKit kit) {
  d.open('/0.odt');
  kit.emit(const CursorMoved(Rect.fromLTWH(3000, 20000, 0, 276)));
  for (var i = 1; i <= DocumentController.maxLoadedTabs; i++) {
    d.open('/$i.odt');
  }
  expect(d.tabs.first.engineId, isNull);
  d.activateTab(d.tabs.first);
}

/// Um kit que só confirma a troca de documento quando o teste manda.
class _SlowKit extends FakeQuillKit {
  int? _waiting;

  @override
  void activate(int id) => _waiting = id;

  void confirm() => super.activate(_waiting!);
}
