// A aba volta onde estava (Etapa 4 dos ajustes, A1, D-100): trocar de aba,
// entrar e sair do zen, da Leitura, da cortiça e do painel Arquivo, e voltar
// a uma aba que o limite descarregou não leva a página ao começo.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/kit/fake/fake_quill_kit.dart';
import 'package:psito_quill/src/kit/lok/vcl_keys.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill/src/ui/organisms/document_view.dart';

import '../support/harness.dart';

void main() {
  late Harness h;
  late FakeQuillKit kit;
  Harness? current;

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1500, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    h = current = Harness();
    kit = h.kit;
    h.settings.inspector = false;
    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
      ),
    );
  }

  tearDown(() {
    current?.dispose();
    current = null;
  });

  ScrollPosition vertical(WidgetTester tester) => tester
      .stateList<ScrollableState>(
        find.descendant(
          of: find.byType(DocumentView),
          matching: find.byType(Scrollable),
        ),
      )
      .map((s) => s.position)
      .firstWhere((p) => p.axis == Axis.vertical);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump();
    }
  }

  /// Abre [paths], cada um numa aba, e volta à primeira.
  Future<void> openTabs(WidgetTester tester, List<String> paths) async {
    for (final p in paths) {
      h.doc.open(p);
      await settle(tester);
    }
    h.doc.activateTab(h.doc.tabs.first);
    await settle(tester);
  }

  /// Rola a página da tela até o meio (sem mexer no cursor, como a roda).
  Future<double> scrollToMiddle(WidgetTester tester) async {
    final p = vertical(tester);
    p.jumpTo(p.maxScrollExtent / 2);
    await settle(tester);
    expect(vertical(tester).pixels, greaterThan(500));
    return vertical(tester).pixels;
  }

  /// O cursor no começo do documento, como o motor o manda.
  const top = Rect.fromLTWH(1418, 1091, 0, 276);

  group('A1 · a causa 1: o cursor depois de trocar (a suspeita caiu)', () {
    // A sonda a1-ativar (Fase 1): a 24.2 não manda cursor nenhum depois do
    // activate. Estes ficam como guarda do fluxo de verdade, sem o cursor
    // injetado; o cursor quieto é só da aba reaberta (D-100).
    testWidgets(
      'Dadas duas abas e a primeira rolada até o meio, quando vou à segunda e '
      'volto, então a rolagem é a do meio',
      (tester) async {
        await pumpApp(tester);
        await openTabs(tester, ['/livro/a.odt', '/livro/b.odt']);
        final middle = await scrollToMiddle(tester);

        h.doc.activateTab(h.doc.tabs.last);
        await settle(tester);
        h.doc.activateTab(h.doc.tabs.first);
        await settle(tester);

        expect(vertical(tester).pixels, closeTo(middle, 2));
      },
    );

    testWidgets(
      'Dado o zen com a máquina de escrever, quando troco de aba e volto, '
      'então a tela não centraliza',
      (tester) async {
        await pumpApp(tester);
        await openTabs(tester, ['/livro/a.odt', '/livro/b.odt']);
        h.settings
          ..zen = true
          ..zenTypewriter = true;
        await settle(tester);
        final middle = await scrollToMiddle(tester);

        h.doc.activateTab(h.doc.tabs.last);
        await settle(tester);
        h.doc.activateTab(h.doc.tabs.first);
        await settle(tester);

        expect(vertical(tester).pixels, closeTo(middle, 2));
      },
    );
  });

  group('A1 · a causa 2: a vista que nasce de novo', () {
    testWidgets(
      'Dada a aba rolada, quando entro e saio do zen, então a rolagem é a '
      'mesma',
      (tester) async {
        await pumpApp(tester);
        await openTabs(tester, ['/livro/a.odt']);
        final middle = await scrollToMiddle(tester);

        h.settings.zen = true;
        await settle(tester);
        expect(vertical(tester).pixels, closeTo(middle, 2), reason: 'no zen');
        h.settings.zen = false;
        await settle(tester);

        expect(vertical(tester).pixels, closeTo(middle, 2));
      },
    );

    testWidgets(
      'Dada a aba rolada, quando entro e saio da Leitura, então a rolagem é a '
      'mesma',
      (tester) async {
        await pumpApp(tester);
        await openTabs(tester, ['/livro/a.odt']);
        final middle = await scrollToMiddle(tester);

        h.doc.reading = true;
        await settle(tester);
        h.doc.reading = false;
        await settle(tester);

        expect(vertical(tester).pixels, closeTo(middle, 2));
      },
    );

    testWidgets(
      'Dada a aba rolada, quando abro e fecho o painel Arquivo, então a '
      'rolagem é a mesma',
      (tester) async {
        await pumpApp(tester);
        await openTabs(tester, ['/livro/a.odt']);
        final middle = await scrollToMiddle(tester);

        await tester.tap(find.text('Arquivo'));
        await settle(tester);
        expect(find.byType(DocumentView), findsNothing);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(find.byType(DocumentView), findsOneWidget);
        expect(vertical(tester).pixels, closeTo(middle, 2));
      },
    );

    testWidgets(
      'Dada a aba rolada, quando abro e fecho a cortiça, então a rolagem é a '
      'mesma',
      (tester) async {
        await pumpApp(tester);
        final dir = Directory.systemTemp.createTempSync('quill-a1-').path;
        addTearDown(() => Directory(dir).deleteSync(recursive: true));
        Directory('$dir/$chaptersDir').createSync();
        File('$dir/capitulos/001-um.odt').writeAsBytesSync(const []);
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
        await tester.runAsync(() => h.workspace.openBook(dir));
        await settle(tester);
        expect(h.doc.isOpen, isTrue);
        final middle = await scrollToMiddle(tester);

        await tester.tap(find.bySemanticsLabel('Cortiça').first);
        await settle(tester);
        expect(find.byType(DocumentView), findsNothing);
        await tester.tap(find.bySemanticsLabel('Cortiça').first);
        await settle(tester);

        expect(find.byType(DocumentView), findsOneWidget);
        expect(vertical(tester).pixels, closeTo(middle, 2));
      },
    );
  });

  /// O cursor que a pessoa deixou na primeira aba, longe do começo.
  const kept = Rect.fromLTWH(3000, 20000, 0, 276);

  /// A primeira aba rolada até o meio, com o cursor em [kept], descarregada
  /// pelo limite (oito abas depois dela). Devolve a rolagem do meio.
  Future<double> unloadFirst(WidgetTester tester) async {
    h.doc.open('/livro/0.odt');
    await settle(tester);
    kit.emit(const CursorMoved(kept));
    await settle(tester);
    final middle = await scrollToMiddle(tester);
    for (var i = 1; i <= DocumentController.maxLoadedTabs; i++) {
      h.doc.open('/livro/$i.odt');
      await settle(tester);
    }
    expect(h.doc.tabs.first.engineId, isNull, reason: 'o limite a descarregou');
    return middle;
  }

  group('A1 · as causas 2 e 4: a aba que o limite descarregou', () {
    testWidgets(
      'Dadas nove abas no kit falso, com a primeira rolada e descarregada pelo '
      'limite, quando volto a ela, então a rolagem volta e o kit recebe o '
      'cursor no lugar guardado',
      (tester) async {
        await pumpApp(tester);
        final middle = await unloadFirst(tester);

        final clicks = kit.mice.length;
        h.doc.activateTab(h.doc.tabs.first);
        await settle(tester);

        expect(vertical(tester).pixels, closeTo(middle, 2));
        final restored = kit.mice.skip(clicks).toList();
        expect(restored, isNotEmpty, reason: 'o cursor volta por um clique');
        expect(restored.first.$2, closeTo(kept.left + 1, 2));
        expect(restored.first.$3, closeTo(kept.center.dy, 2));
      },
    );

    testWidgets(
      'Dado o cursor quieto, quando o controlador põe o cursor de volta na '
      'aba reaberta, então ele continua quieto e nenhum som toca',
      (tester) async {
        await pumpApp(tester);
        h.settings
          ..zen = true
          ..zenTypewriter = true
          ..typewriterSound = true;
        final middle = await unloadFirst(tester);
        final sounds = kit.sounds.length;

        h.doc.activateTab(h.doc.tabs.first);
        await settle(tester);
        // O motor responde ao clique com o cursor no lugar guardado.
        kit.emit(const CursorMoved(kept));
        await settle(tester);

        expect(kit.sounds.length, sounds, reason: 'o clique não é da pessoa');
        expect(vertical(tester).pixels, closeTo(middle, 2));
      },
    );

    testWidgets(
      'Dada a aba reaberta e quieta, quando aperto uma seta, então a tela '
      'segue o cursor (a regra do D-072 continua)',
      (tester) async {
        await pumpApp(tester);
        await unloadFirst(tester);
        h.doc.activateTab(h.doc.tabs.first);
        await settle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        kit.emit(const CursorMoved(top));
        await settle(tester);

        expect(kit.keys.last.$3, VclKey.up);
        expect(vertical(tester).pixels, lessThan(100));
      },
    );

    testWidgets(
      'Dada a aba reaberta, quando uso o salto da Estrutura, então a tela vai '
      'ao título',
      (tester) async {
        await pumpApp(tester);
        await unloadFirst(tester);
        h.doc.activateTab(h.doc.tabs.first);
        await settle(tester);

        h.doc.goToStart();
        kit.emit(const CursorMoved(top));
        await settle(tester);

        expect(vertical(tester).pixels, lessThan(100));
      },
    );
  });

  group('A1 · a causa 3: os zooms diferentes', () {
    testWidgets(
      'Dadas duas abas com zooms diferentes, a primeira rolada, quando vou e '
      'volto, então a rolagem é a guardada',
      (tester) async {
        await pumpApp(tester);
        await openTabs(tester, ['/livro/a.odt', '/livro/b.odt']);
        final middle = await scrollToMiddle(tester);
        h.doc.activateTab(h.doc.tabs.last);
        await settle(tester);
        h.doc.setZoom(2);
        await settle(tester);

        h.doc.activateTab(h.doc.tabs.first);
        await settle(tester);

        expect(vertical(tester).pixels, closeTo(middle, 2));
      },
    );
  });
}
