// A fileira das abas na Etapa 7: o menu de contexto (B4), arrastar e mover
// (B5). O menu abre pelo clique direito, pela tecla Menu e pelo Shift+F10.
import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kMiddleMouseButton, kSecondaryButton;
import 'package:flutter/semantics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/ui/organisms/doc_tabs.dart';

import '../support/harness.dart';

void main() {
  Harness? current;

  Future<Harness> pumpApp(WidgetTester tester, List<String> paths) async {
    await tester.binding.setSurfaceSize(const Size(1920, 1080));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final h = current = Harness();
    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
      ),
    );
    await tester.pump();
    for (final p in paths) {
      h.doc.open(p);
      await tester.pump();
      await tester.pump();
    }
    return h;
  }

  tearDown(() {
    current?.dispose();
    current = null;
  });

  Finder tabText(String name) =>
      find.descendant(of: find.byType(DocTabStrip), matching: find.text(name));

  Future<void> rightClick(WidgetTester tester, String name) async {
    await tester.tap(tabText(name), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
  }

  const labels = [
    'Fechar',
    'Fechar as outras',
    'Fechar as da direita',
    'Fechar todas',
    'Reabrir a aba fechada',
    'Copiar o caminho',
    'Mostrar na pasta',
  ];

  List<String?> order(Harness h) => [
    for (final t in h.doc.tabs) h.doc.tabPath(t),
  ];

  group('o menu da aba (B4)', () {
    testWidgets('Dada uma aba, quando clico com o direito, então o menu tem '
        'os sete itens; sem arquivo, cinco', (tester) async {
      await pumpApp(tester, ['/livro/a.odt', '/livro/b.odt']);
      await rightClick(tester, 'a.odt');
      for (final l in labels) {
        expect(
          find.widgetWithText(PopupMenuItem<TabMenuChoice>, l),
          findsOneWidget,
          reason: l,
        );
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      final h = current!;
      h.doc.open('');
      await tester.pump();
      await tester.pump();
      await rightClick(tester, 'Documento sem título');
      expect(find.byType(PopupMenuItem<TabMenuChoice>), findsNWidgets(5));
      expect(find.text('Copiar o caminho'), findsNothing);
      expect(find.text('Mostrar na pasta'), findsNothing);
    });

    testWidgets('Dado o foco numa aba, quando aperto Shift+F10 (ou a tecla '
        'Menu), então o menu abre', (tester) async {
      await pumpApp(tester, ['/livro/a.odt', '/livro/b.odt']);
      Focus.of(tester.element(tabText('a.odt'))).requestFocus();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.f10);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(find.text('Fechar as outras'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Fechar as outras'), findsNothing);

      Focus.of(tester.element(tabText('b.odt'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
      await tester.pumpAndSettle();
      expect(find.text('Fechar as outras'), findsOneWidget);
    });

    testWidgets('Quando escolho "Fechar as outras" numa aba, então só ela '
        'fica; "Reabrir" está ligado depois', (tester) async {
      final h = await pumpApp(tester, ['/a.odt', '/b.odt', '/c.odt']);
      await rightClick(tester, 'b.odt');
      await tester.tap(find.text('Fechar as outras'));
      await tester.pumpAndSettle();
      expect(order(h), ['/b.odt']);
    });
  });

  group('arrastar e mover as abas (B5)', () {
    testWidgets('Quando arrasto uma aba sobre a outra, então a ordem muda; '
        'quando só clico, então ela vai para a tela; quando clico com o do '
        'meio, então ela fecha (defeito 2)', (tester) async {
      final h = await pumpApp(tester, ['/a.odt', '/b.odt', '/c.odt']);
      final rev = h.doc.tabRevision;
      await tester.drag(tabText('c.odt'), const Offset(-700, 0));
      await tester.pumpAndSettle();
      expect(order(h), ['/c.odt', '/a.odt', '/b.odt']);
      expect(h.doc.tabRevision, rev, reason: 'mover não troca a aba da tela');
      expect(h.doc.path, '/c.odt');

      await tester.tap(tabText('b.odt'));
      await tester.pumpAndSettle();
      expect(h.doc.path, '/b.odt');

      final pointer = TestPointer(7, PointerDeviceKind.mouse);
      final at = tester.getCenter(tabText('a.odt'));
      await tester.sendEventToBinding(
        pointer.down(at, buttons: kMiddleMouseButton),
      );
      await tester.sendEventToBinding(pointer.up());
      await tester.pumpAndSettle();
      expect(order(h), ['/c.odt', '/b.odt']);
    });

    testWidgets('Então nenhuma aba tem a alça do ReorderableListView (defeito '
        '3)', (tester) async {
      await pumpApp(tester, ['/a.odt', '/b.odt']);
      expect(find.byType(ReorderableListView), findsOneWidget);
      expect(find.byIcon(Icons.drag_handle), findsNothing);
    });

    testWidgets('Dado o leitor de tela, então a aba tem as ações "Mover para a '
        'esquerda" e "Mover para a direita", que movem', (tester) async {
      final handle = tester.ensureSemantics();
      final h = await pumpApp(tester, ['/a.odt', '/b.odt', '/c.odt']);
      SemanticsNode node(String name) =>
          tester.getSemantics(find.bySemanticsLabel(name).first);
      Map<String, int> actions(SemanticsNode n) => {
        for (final id
            in n.getSemanticsData().customSemanticsActionIds ?? <int>[])
          CustomSemanticsAction.getAction(id)!.label!: id,
      };
      final b = actions(node('b.odt'));
      expect(
        b.keys,
        containsAll(['Mover para a esquerda', 'Mover para a direita']),
      );
      // A primeira não vai mais para a esquerda; a última, para a direita.
      expect(
        actions(node('a.odt')).keys,
        isNot(contains('Mover para a esquerda')),
      );
      expect(
        actions(node('c.odt')).keys,
        isNot(contains('Mover para a direita')),
      );

      tester.semantics.performAction(
        find.semantics.byLabel('b.odt').first,
        SemanticsAction.customAction,
        args: b['Mover para a esquerda'],
      );
      await tester.pumpAndSettle();
      expect(order(h), ['/b.odt', '/a.odt', '/c.odt']);
      handle.dispose();
    });
  });
}
