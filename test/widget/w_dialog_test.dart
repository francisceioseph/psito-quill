// O esqueleto dos diálogos (C9.6, D-106): o título, o Esc, o Enter e os botões
// num lugar só; cada diálogo dá o conteúdo.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ui/atoms/w_button.dart';
import 'package:psito_quill/src/ui/molecules/w_dialog.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';
import 'package:psito_quill/src/ui/tokens/tokens.dart';

import 'helpers.dart';

/// Um diálogo aberto e o que ele respondeu.
class _Opened {
  bool closed = false;
  String? answer;
}

Future<_Opened> _open(
  WidgetTester tester, {
  QuillTokens tokens = claro,
  Widget content = const Text('conteúdo'),
  bool primaryOn = true,
}) async {
  final opened = _Opened();
  await tester.pumpWidget(
    themed(
      Builder(
        builder: (context) => GestureDetector(
          onTap: () async {
            opened.answer = await showWDialog<String>(
              context,
              builder: (context) => WDialog(
                title: 'Metas',
                content: content,
                actions: [
                  WDialogAction('Cancelar', () => Navigator.pop(context)),
                  WDialogAction(
                    'Aplicar',
                    primaryOn ? () => Navigator.pop(context, 'aplicar') : null,
                    kind: WDialogActionKind.primary,
                  ),
                ],
              ),
            );
            opened.closed = true;
          },
          child: const Text('abrir'),
        ),
      ),
      tokens,
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
  return opened;
}

Future<bool> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  final handled = await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
  return handled;
}

void main() {
  testWidgets('WDialog: o título sai no title do tema', (tester) async {
    for (final t in [claro, classico97]) {
      await _open(tester, tokens: t);
      final style = tester
          .widget<RichText>(
            find.descendant(
              of: find.text('Metas'),
              matching: find.byType(RichText),
            ),
          )
          .text
          .style!;
      expect(style.fontSize, t.font.title.fontSize, reason: t.id);
      // Sem família no tema, vale a do Material, como no resto da interface.
      if (t.font.family != null) {
        expect(style.fontFamily, t.font.family, reason: t.id);
      }
      await _press(tester, LogicalKeyboardKey.escape);
    }
  });

  testWidgets('WDialog: o Esc fecha devolvendo null', (tester) async {
    final opened = await _open(tester);
    await _press(tester, LogicalKeyboardKey.escape);

    expect(opened.closed, isTrue);
    expect(opened.answer, isNull);
    expect(find.text('Metas'), findsNothing);
  });

  testWidgets('WDialog: o Enter roda a ação principal', (tester) async {
    final opened = await _open(tester);
    await _press(tester, LogicalKeyboardKey.enter);

    expect(opened.answer, 'aplicar');
  });

  testWidgets('WDialog: o Enter num campo de uma linha roda a ação principal', (
    tester,
  ) async {
    final opened = await _open(
      tester,
      content: const TextField(autofocus: true),
    );
    await _press(tester, LogicalKeyboardKey.enter);

    expect(opened.answer, 'aplicar');
  });

  testWidgets(
    'WDialog: o Enter num campo de várias linhas faz uma linha nova',
    (tester) async {
      final opened = await _open(
        tester,
        content: const TextField(autofocus: true, maxLines: 4),
      );
      final handled = await _press(tester, LogicalKeyboardKey.enter);

      // Sem ninguém engolir a tecla, o sistema de entrada escreve a linha.
      expect(handled, isFalse);
      expect(opened.closed, isFalse);
      expect(find.text('Metas'), findsOneWidget);
    },
  );

  testWidgets('WDialog: a ação principal desligada não roda pelo Enter', (
    tester,
  ) async {
    final opened = await _open(tester, primaryOn: false);
    await _press(tester, LogicalKeyboardKey.enter);

    expect(opened.closed, isFalse);
    expect(find.text('Metas'), findsOneWidget);
  });

  testWidgets('WDialog: o Enter num botão focado aperta esse botão', (
    tester,
  ) async {
    final opened = await _open(tester);
    // Do botão principal, o Shift+Tab volta ao Cancelar.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await _press(tester, LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await _press(tester, LogicalKeyboardKey.enter);

    expect(opened.closed, isTrue);
    expect(opened.answer, isNull);
  });

  testWidgets('WDialog: a ação que apaga não é alcançada pelo Enter', (
    tester,
  ) async {
    var deleted = false;
    await tester.pumpWidget(
      themed(
        WDialog(
          title: 'Apagar?',
          content: const Text('conteúdo'),
          actions: [
            WDialogAction('Cancelar', () {}),
            WDialogAction(
              'Apagar',
              () => deleted = true,
              kind: WDialogActionKind.danger,
            ),
          ],
        ),
        claro,
      ),
    );
    await tester.pumpAndSettle();
    await _press(tester, LogicalKeyboardKey.enter);

    expect(deleted, isFalse);
  });

  testWidgets('WDialog no Clássico 97: os botões têm o bisel', (tester) async {
    await _open(tester, tokens: classico97);

    for (final label in ['Cancelar', 'Aplicar']) {
      final surface = find.ancestor(
        of: find.text(label),
        matching: find.byType(WControlSurface),
      );
      expect(surface, findsOneWidget, reason: label);
      expect(
        QuillTokens.of(tester.element(surface)).component,
        ComponentStyle.bevel,
      );
    }
  });
}
