// A mão em tudo o que clica (C9.3). As telas são as do inventário
// (test/support/screens.dart).
@Tags(['vermelho'])
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:psito_quill/src/ui/organisms/binder_panel.dart';
import 'package:psito_quill/src/ui/organisms/doc_tabs.dart';

import '../support/clickables.dart';
import '../support/harness.dart';
import '../support/real_fonts.dart';
import '../support/screens.dart';

const _themes = ['claro', 'classico97'];

Screen _screen(String name) =>
    inventoryScreens.firstWhere((s) => s.name == name);

String _kind(MouseCursor c) => c is SystemMouseCursor ? c.kind : '$c';

void main() {
  setUpAll(loadRealFonts);

  group('Em todas as telas do inventário, todo clicável ligado mostra a mão, '
      'e todo desligado mostra a seta', () {
    for (final theme in _themes) {
      for (final screen in inventoryScreens) {
        if (screen.only case final only? when !only(theme)) continue;
        testWidgets('${screen.name}, $theme', (tester) async {
          final semantics = tester.ensureSemantics();
          final h = Harness();
          addTearDown(h.dispose);
          // O estouro de layout entra na conta, em vez de esconder o resto.
          final errors = <String>{};
          final before = FlutterError.onError;
          FlutterError.onError = (d) =>
              errors.add(d.exceptionAsString().split('\n').first);
          late final List<String> wrong;
          late final List<String> gestures;
          try {
            await pumpScreen(tester, h, screen, theme: theme);
            wrong = [
              for (final c in clickablesOn(tester))
                if (c.wrong) '$c',
            ];
            gestures = [
              for (final g in gesturesWithoutHand(tester))
                // A alça da largura do painel arrasta: o cursor dela é outro.
                if (!g.endsWith(': resizeColumn')) g,
            ];
          } finally {
            FlutterError.onError = before;
          }
          semantics.dispose();
          expect(errors, isEmpty, reason: 'a tela monta sem erro');
          expect(wrong, isEmpty, reason: 'clicáveis com o cursor errado');
          expect(gestures, isEmpty, reason: 'GestureDetector sem a mão');
        });
      }
    }
  });

  for (final (theme, name) in const [
    ('claro', 'menu de contexto'),
    ('classico97', 'menu de contexto'),
    ('classico97', 'menu Arquivo do Clássico'),
    ('classico97', 'menu Exibir do Clássico'),
  ]) {
    testWidgets('Os itens da barra de menus do Clássico e do menu de contexto '
        'mostram a mão ($name, $theme)', (tester) async {
      final h = Harness();
      addTearDown(h.dispose);
      await pumpScreen(tester, h, _screen(name), theme: theme);

      final items = find.byWidgetPredicate(
        (w) => w is MenuItemButton || w is SubmenuButton || w is PopupMenuItem,
      );
      final wrong = <String>[];
      var seen = 0;
      for (final e in items.evaluate()) {
        final w = e.widget;
        final enabled = switch (w) {
          MenuItemButton() => w.onPressed != null,
          PopupMenuItem() => w.enabled,
          _ => true,
        };
        final box = e.renderObject! as RenderBox;
        final centre = box.localToGlobal(box.size.center(Offset.zero));
        final cursor = cursorAt(tester, centre);
        final expected = enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic;
        seen++;
        if (cursor != expected) {
          final label = find
              .descendant(
                of: find.byElementPredicate((x) => x == e),
                matching: find.byType(Text),
              )
              .evaluate()
              .map((t) => (t.widget as Text).data)
              .firstOrNull;
          wrong.add('$label${enabled ? '' : ' (desligado)'}: ${_kind(cursor)}');
        }
      }
      expect(seen, isPositive, reason: 'o menu está aberto');
      expect(wrong, isEmpty);
    });
  }

  testWidgets('A aba do documento, a seta do fichário e a grade da tabela '
      'mostram a mão', (tester) async {
    final h = Harness();
    addTearDown(h.dispose);
    // O editor, com o fichário à vista e o capítulo fechado: a seta das cenas
    // aparece.
    final driver = await pumpScreen(
      tester,
      h,
      _screen('editor'),
      theme: 'claro',
    );
    String at(Finder f) => _kind(cursorAt(tester, tester.getCenter(f.first)));

    final tab = at(
      find.descendant(
        of: find.byType(DocTabStrip),
        matching: find.text('cap.odt'),
      ),
    );
    final arrow = at(
      find.descendant(
        of: find.byType(BinderPanel),
        matching: find.byWidgetPredicate(
          (w) =>
              w is Icon &&
              (w.icon == Symbols.chevron_right_rounded ||
                  w.icon == Symbols.expand_more_rounded),
        ),
      ),
    );
    await _screen('diálogo table_size_dialog').open(driver);
    final cell = at(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(GestureDetector),
      ),
    );

    expect(
      {'aba': tab, 'seta do fichário': arrow, 'grade da tabela': cell},
      {'aba': 'click', 'seta do fichário': 'click', 'grade da tabela': 'click'},
    );
  });
}
