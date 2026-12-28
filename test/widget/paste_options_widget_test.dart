// As opções de colar na tela (M3, D-101): o botão pequeno ao lado do cursor
// depois de um colar que tinha duas formas, o Ctrl sozinho que o abre, o
// anúncio do leitor de tela, e o botão dividido do Colar na faixa (o resto
// do M2).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/document/paste_plan.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/ui/molecules/w_paste_options.dart';
import 'package:psito_quill/src/ui/atoms/w_button.dart';
import 'package:psito_quill/src/ui/organisms/ribbon.dart';

import '../support/harness.dart';

void main() {
  Harness? current;

  Future<Harness> pumpApp(
    WidgetTester tester, {
    Locale locale = const Locale('pt', 'BR'),
  }) async {
    await tester.binding.setSurfaceSize(const Size(1400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final h = current = Harness();
    h.settings.inspector = false;
    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
      ),
    );
    h.doc.open('/livro/cap.odt');
    await tester.pumpAndSettle();
    return h;
  }

  tearDown(() {
    current?.dispose();
    current = null;
  });

  const html = '<p>Poeira na estrada de <b>Dustland</b>.</p>';
  const text = 'Poeira na estrada de Dustland.';

  Future<void> ctrl(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  Future<void> ctrlAlone(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  Future<Harness> pasteHtml(WidgetTester tester) async {
    final h = await pumpApp(tester);
    h.kit.setForeignClipboard(text: text, rich: html);
    await ctrl(tester, LogicalKeyboardKey.keyV);
    return h;
  }

  final options = find.byType(WPasteOptions);
  final keepItem = find.text('Manter a formatação');
  final plainItem = find.text('Só o texto');

  testWidgets('Dado um HTML na área (o kit falso), quando aperto Ctrl+V, então '
      'a escolha aparece ao lado do cursor, com "Manter a formatação" '
      'marcada', (tester) async {
    final h = await pasteHtml(tester);
    expect(options, findsOneWidget);
    expect(find.bySemanticsLabel('Opções de colar'), findsOneWidget);
    // Ao lado do cursor: à direita e na altura dele, na tela.
    final box = tester.getRect(options);
    final caret = tester.getRect(find.byKey(const ValueKey('cursor-texto')));
    expect(box.left, greaterThanOrEqualTo(caret.right - 1));
    expect((box.top - caret.top).abs(), lessThan(caret.height + box.height));
    await tester.tap(options);
    await tester.pumpAndSettle();
    expect(keepItem, findsOneWidget);
    expect(plainItem, findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Manter a formatação')),
      isSemantics(isChecked: true),
    );
    expect(h.doc.lastPaste?.form, PasteForm.keep);
  });

  testWidgets('Dada a escolha na tela, quando digito uma letra, então ela '
      'some, e o motor não recebe Undo', (tester) async {
    final h = await pasteHtml(tester);
    // A letra chega pelo IME, como no app (o TextInput do sistema).
    tester.testTextInput.updateEditingValue(const TextEditingValue(text: 'a'));
    await tester.pumpAndSettle();
    expect(options, findsNothing);
    expect(h.kit.unoCommands, isNot(contains('.uno:Undo')));
  });

  testWidgets(
    'Dada a escolha na tela, quando escolho "Só o texto", então o kit '
    'recebe o .uno:Undo e depois o pasteText com o texto da área, e a '
    'escolha some',
    (tester) async {
      final h = await pasteHtml(tester);
      h.kit.unoCommands.clear();
      await tester.tap(options);
      await tester.pumpAndSettle();
      await tester.tap(plainItem);
      await tester.pumpAndSettle();
      expect(h.kit.unoCommands, ['.uno:Undo']);
      expect(h.kit.pasted, [text]);
      // O menu fecha; o botão fica, agora com "Só o texto" marcado.
      expect(plainItem, findsNothing);
      expect(h.doc.lastPaste?.form, PasteForm.text);
    },
  );

  testWidgets('Dada a escolha na tela, quando aperto e solto o Ctrl sozinho, '
      'então ela abre, e as setas e o Enter escolhem', (tester) async {
    final h = await pasteHtml(tester);
    h.kit.unoCommands.clear();
    await ctrlAlone(tester);
    expect(keepItem, findsOneWidget);
    expect(plainItem, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(h.kit.unoCommands, ['.uno:Undo']);
    expect(h.kit.pasted, [text]);
  });

  testWidgets('Dado um HTML na área, quando aperto Ctrl+Alt+V, então mescla, e '
      'a escolha mostra as três formas (D-151)', (tester) async {
    final h = await pumpApp(tester);
    h.kit.setForeignClipboard(text: text, rich: html);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await ctrl(tester, LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(h.kit.merged, hasLength(1));
    await tester.tap(options);
    await tester.pumpAndSettle();
    expect(keepItem, findsOneWidget);
    expect(plainItem, findsOneWidget);
    expect(
      tester.getSemantics(
        find.bySemanticsLabel('Mesclar: só negrito, itálico e afins'),
      ),
      isSemantics(isChecked: true),
    );
  });

  testWidgets('Dada a escolha na tela, quando aperto Esc, então ela some', (
    tester,
  ) async {
    final h = await pasteHtml(tester);
    await ctrlAlone(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(plainItem, findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(options, findsNothing);
    expect(h.kit.unoCommands, isNot(contains('.uno:Undo')));
  });

  testWidgets('Dado Ctrl+C (o Ctrl com outra tecla), então a escolha não '
      'abre', (tester) async {
    await pasteHtml(tester);
    await ctrl(tester, LogicalKeyboardKey.keyC);
    expect(plainItem, findsNothing);
  });

  testWidgets('Dado um texto simples de fora na área, quando aperto Ctrl+V, '
      'então a escolha não aparece', (tester) async {
    final h = await pumpApp(tester);
    h.kit.setForeignClipboard(text: 'só texto');
    await ctrl(tester, LogicalKeyboardKey.keyV);
    expect(h.kit.pasted, ['só texto']);
    expect(options, findsNothing);
  });

  testWidgets('Dada a área vazia, quando aperto Ctrl+V, então a escolha não '
      'aparece', (tester) async {
    final h = await pumpApp(tester);
    h.kit.setForeignClipboard();
    await ctrl(tester, LogicalKeyboardKey.keyV);
    expect(options, findsNothing);
  });

  testWidgets('Dada a preferência "só o texto", quando aperto Ctrl+V com um '
      'HTML, então entra o texto, e a escolha oferece "Manter a '
      'formatação"', (tester) async {
    final h = await pumpApp(tester);
    h.settings.pasteKeepsFormat = false;
    await tester.pump();
    h.kit.setForeignClipboard(text: text, rich: html);
    await ctrl(tester, LogicalKeyboardKey.keyV);
    expect(h.kit.pasted, [text]);
    await tester.tap(options);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Só o texto')),
      isSemantics(isChecked: true),
    );
    await tester.tap(keepItem);
    await tester.pumpAndSettle();
    expect(h.kit.pastedData.single.$1, 'text/html');
  });

  testWidgets('Dada a escolha na tela, quando a janela perde o foco, então ela '
      'some', (tester) async {
    await pasteHtml(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(options, findsNothing);
  });

  testWidgets('Dada a escolha na tela, então o leitor de tela recebe o '
      'anúncio, e cada opção tem nome', (tester) async {
    final announced = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(
      SystemChannels.accessibility,
      (m) async {
        final map = m as Map;
        if (map['type'] == 'announce') {
          announced.add((map['data'] as Map)['message'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<dynamic>(
            SystemChannels.accessibility,
            null,
          ),
    );
    await pasteHtml(tester);
    expect(announced, ['Opções de colar: Ctrl']);
    await ctrlAlone(tester);
    expect(find.bySemanticsLabel('Manter a formatação'), findsOneWidget);
    expect(find.bySemanticsLabel('Só o texto'), findsOneWidget);
  });

  testWidgets('Dada a faixa, quando abro a seta do Colar, então aparece '
      '"Colar sem formatação", e escolher chama o pastePlain', (tester) async {
    final h = await pumpApp(tester);
    h.kit.setForeignClipboard(text: text, rich: html);
    final arrow = find.descendant(
      of: find.byType(Ribbon),
      matching: find.bySemanticsLabel('Mais formas de colar'),
    );
    expect(arrow, findsOneWidget);
    await tester.tap(arrow);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Colar sem formatação').last);
    await tester.pumpAndSettle();
    expect(h.kit.pasted, [text]);
    expect(h.kit.pastedData, isEmpty);
  });

  testWidgets('Dada a faixa, então o Colar dividido está nos três tamanhos', (
    tester,
  ) async {
    // Em inglês: em português o grupo não fica mais estreito que o nome
    // ("Área de transferência"), e a faixa salta do grande para o pequeno.
    await pumpApp(tester, locale: const Locale('en'));
    final ribbon = find.byType(Ribbon);
    int count(bool Function(Widget) test) => find
        .descendant(of: ribbon, matching: find.byWidgetPredicate(test))
        .evaluate()
        .length;
    for (final (width, level) in _levelWidths) {
      await tester.binding.setSurfaceSize(Size(width, 800));
      await tester.pumpAndSettle();
      final big = count((w) => w is WBigButton && w.label == 'Paste');
      final cut = count((w) => w is WButton && w.label == 'Cut');
      expect(
        switch ((big, cut)) {
          (1, 1) => 'grande',
          (1, 0) => 'médio',
          _ => 'pequeno',
        },
        level,
        reason: 'largura $width',
      );
      expect(
        find.descendant(
          of: ribbon,
          matching: find.bySemanticsLabel('More ways to paste'),
        ),
        findsOneWidget,
        reason: 'a seta na largura $width',
      );
    }
  });

  testWidgets('Dada a escolha na tela, quando troco de aba, então ela some', (
    tester,
  ) async {
    final h = await pasteHtml(tester);
    h.doc.open('/livro/outro.odt');
    await tester.pumpAndSettle();
    expect(options, findsNothing);
    expect(h.kit.unoCommands, isNot(contains('.uno:Undo')));
  });
}

/// Larguras da janela que levam o grupo Clipboard a cada nível (medidas).
const _levelWidths = [
  (1900.0, 'grande'),
  (1435.0, 'médio'),
  (900.0, 'pequeno'),
];
