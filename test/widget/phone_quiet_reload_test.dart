// O texto do telefone entra no capítulo da tela sem a tela piscar (D-145): a
// página, a faixa e a contagem ficam como estão até o motor reabrir, e o que a
// pessoa digita no meio espera a vez.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill/src/ui/organisms/busy_scope.dart';
import 'package:psito_quill/src/ui/organisms/document_view.dart';
import 'package:psito_quill/src/ui/organisms/status_bar.dart';

import '../support/harness.dart';

void main() {
  late Harness h;

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1500, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    h = Harness();
    addTearDown(() => h.dispose());
    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
      ),
    );
    await h.workspace.openPath(h.file('cap.odt'));
    await tester.pump();
    await tester.pump();
    h.kit.emitState('.uno:StateWordCount', '1.234 palavras, 5.678 caracteres');
    h.kit.emitState('.uno:Bold', 'true');
    await tester.pump();
  }

  /// A troca do telefone, com o motor segurando a reabertura.
  Future<void> reload(WidgetTester tester) async {
    h.kit.holdOpens = true;
    final path = h.doc.path!;
    await h.doc.quietly(
      () => h.doc.whileWorking(
        () => h.doc.reloadTab(h.doc.currentTab!, path, hold: true),
      ),
    );
    await tester.pump();
  }

  testWidgets('Dado o capítulo reabrindo, então a página é a mesma, com os '
      'ladrilhos e os estados, sem véu nem aviso; aberto, a vista os pede de '
      'novo', (tester) async {
    await pumpApp(tester);
    final view = tester.state(find.byType(DocumentView));
    final tiles = h.doc.tiles.length;
    expect(tiles, greaterThan(0));

    await reload(tester);

    expect(h.doc.busy, BusyKind.working);
    expect(tester.state(find.byType(DocumentView)), same(view));
    expect(h.doc.tiles.length, tiles);
    expect(h.doc.isOn('.uno:Bold'), isTrue);
    expect(find.byKey(BusyScope.veilKey), findsNothing);
    expect(find.byType(StatusProgress), findsNothing);

    final asked = h.kit.viewports.length;
    final last = h.kit.viewports.last;
    h.kit.finishOpens();
    await tester.pump();
    expect(h.doc.busy, isNull);
    expect(h.kit.viewports.length, greaterThan(asked));
    expect(h.kit.viewports[asked], last);
    expect(tester.state(find.byType(DocumentView)), same(view));
  });

  testWidgets('Dado o capítulo reabrindo, quando a pessoa digita, então o '
      'texto e as teclas esperam e entram na ordem, e um atalho não', (
    tester,
  ) async {
    await pumpApp(tester);
    await reload(tester);
    final keys = h.kit.keys.length, unos = h.kit.unoCommands.length;

    h.doc.insertText('a');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    h.doc.insertText('b');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(h.kit.keys.length, keys);

    h.kit.finishOpens();
    await tester.pump();
    final sent = [
      for (final k in h.kit.keys.skip(keys))
        if (k.$1 == KeyEventType.input) k.$2,
    ];
    expect(sent, ['a'.codeUnitAt(0), 13, 'b'.codeUnitAt(0)]);
    expect(h.kit.unoCommands.skip(unos), isNot(contains('.uno:Bold')));
  });

  testWidgets('Dado que a reabertura falha, então o que esperava sai, e a tela '
      'não fica travada', (tester) async {
    await pumpApp(tester);
    await reload(tester);
    h.doc.insertText('a');
    h.kit.openFails = true;
    h.kit.finishOpens();
    await tester.pump();
    expect(h.doc.busy, isNull);
    expect(h.doc.isOpen, isFalse);
    expect(h.doc.tiles, isEmpty);
  });
}
