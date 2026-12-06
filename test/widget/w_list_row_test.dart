// A linha de lista dos painéis (C9.6, D-106): a interação num lugar só, em volta
// do conteúdo que cada painel dá.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ui/molecules/w_list_row.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';
import 'package:psito_quill/src/ui/tokens/tokens.dart';

import 'helpers.dart';

Widget _row({
  QuillTokens tokens = claro,
  VoidCallback? onPressed,
  VoidCallback? onSecondary,
  bool selected = false,
  Map<ShortcutActivator, VoidCallback>? shortcuts,
}) => themed(
  Center(
    child: SizedBox(
      width: 200,
      child: WListRow(
        semanticLabel: 'Capítulo um',
        selected: selected,
        onPressed: onPressed,
        onSecondary: onSecondary,
        shortcuts: shortcuts,
        child: const SizedBox(height: 28, child: Text('um')),
      ),
    ),
  ),
  tokens,
);

/// As decorações que a linha desenha em volta do conteúdo.
Iterable<BoxDecoration> _decorations(WidgetTester tester) => tester
    .widgetList<DecoratedBox>(
      find.ancestor(of: find.text('um'), matching: find.byType(DecoratedBox)),
    )
    .map((b) => b.decoration)
    .whereType<BoxDecoration>();

Iterable<Color?> _fills(WidgetTester tester) =>
    _decorations(tester).map((d) => d.color);

bool _hasRing(WidgetTester tester, QuillTokens t) =>
    _decorations(tester)
        .any((d) => (d.border as Border?)?.top.color == t.colors.focusRing);

/// Põe o foco na linha como a pessoa poria: pelo Tab.
Future<void> _focus(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pump();
}

Future<TestGesture> _hover(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  await mouse.moveTo(tester.getCenter(find.text('um')));
  await tester.pump();
  return mouse;
}

MouseCursor? _cursor() =>
    RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);

void main() {
  testWidgets('WListRow: o clique, o Enter e o Espaço ativam', (tester) async {
    var runs = 0;
    await tester.pumpWidget(_row(onPressed: () => runs++));

    await tester.tap(find.text('um'));
    expect(runs, 1, reason: 'o clique');

    await _focus(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(runs, 2, reason: 'o Enter');
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(runs, 3, reason: 'o Espaço');
  });

  testWidgets(
    'WListRow: o clique direito e a tecla Menu chamam o onSecondary',
    (tester) async {
      var runs = 0, menus = 0;
      await tester.pumpWidget(
        _row(onPressed: () => runs++, onSecondary: () => menus++),
      );

      await tester.tap(find.text('um'), buttons: kSecondaryButton);
      expect(menus, 1, reason: 'o clique direito');
      await _focus(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
      expect(menus, 2, reason: 'a tecla Menu');
      expect(runs, 0);
    },
  );

  testWidgets('WListRow: os atalhos próprios da linha rodam com o foco nela', (
    tester,
  ) async {
    var deletes = 0;
    await tester.pumpWidget(
      _row(
        onPressed: () {},
        shortcuts: {
          const SingleActivator(LogicalKeyboardKey.delete): () => deletes++,
        },
      ),
    );

    await _focus(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    expect(deletes, 1);
  });

  testWidgets('WListRow: o foco mostra o anel', (tester) async {
    await tester.pumpWidget(_row(onPressed: () {}));
    expect(_hasRing(tester, claro), isFalse);

    await _focus(tester);
    expect(_hasRing(tester, claro), isTrue);
  });

  testWidgets('WListRow: o mouse em cima mostra o fundo e a mão', (
    tester,
  ) async {
    await tester.pumpWidget(_row(onPressed: () {}));
    expect(_fills(tester), isNot(contains(claro.colors.surfaceHigh)));

    await _hover(tester);
    expect(_fills(tester), contains(claro.colors.surfaceHigh));
    expect(_cursor(), SystemMouseCursors.click);
  });

  testWidgets('WListRow: desligada, mostra a seta', (tester) async {
    await tester.pumpWidget(_row());

    await _hover(tester);
    expect(_cursor(), SystemMouseCursors.basic);
  });

  testWidgets('WListRow: o leitor de tela lê o rótulo, "botão" e "escolhido"', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_row(onPressed: () {}, selected: true));

    expect(
      tester.getSemantics(find.bySemanticsLabel('Capítulo um')),
      isSemantics(
        label: 'Capítulo um',
        isButton: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('WListRow no Clássico 97: o escolhido é marinho com o texto '
      'claro; no moderno, o fundo suave', (tester) async {
    for (final (tokens, fill, ink) in [
      (
        classico97,
        classico97.colors.primaryContainer,
        classico97.colors.onPrimaryContainer,
      ),
      (
        claro,
        claro.colors.secondaryContainer,
        claro.colors.onSecondaryContainer,
      ),
    ]) {
      await tester.pumpWidget(
        _row(tokens: tokens, onPressed: () {}, selected: true),
      );
      await tester.pumpAndSettle();
      expect(_fills(tester), contains(fill), reason: tokens.id);
      expect(
        DefaultTextStyle.of(tester.element(find.text('um'))).style.color,
        ink,
        reason: tokens.id,
      );
    }
  });
}
