// A recuperação na tela inicial (Fase 3, Etapa 2, D-073).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ui/atoms/w_button.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/document/recovery.dart';

import '../support/harness.dart';

void main() {
  Harness? current;

  tearDown(() {
    current?.dispose();
    current = null;
  });

  Future<(Harness, RecoveryStore)> pumpApp(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1500, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    final h = current = Harness();
    final recoveryDir = Directory('${h.dir.path}/recuperacao');
    final previousStore = RecoveryStore(recoveryDir, session: 'caiu')
      ..ensureDir();

    for (final (index, original, title) in [
      (1, '${h.dir.path}/livros/Silicon.odt', null),
      (2, null, 'Dustland — A poeira'),
    ]) {
      final id = previousStore.idFor(index);
      File(previousStore.writingPath(id)).writeAsStringSync('odt');
      previousStore.commit(
        id,
        original: original,
        title: title,
        at: DateTime(2026, 11, 20 + index, 9, 30),
      );
    }

    h.doc.recovery = RecoveryStore(recoveryDir, session: 'agora');
    h.workspace.loadRecoverable();

    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
      ),
    );
    await tester.pump();
    return (h, previousStore);
  }

  group('Listagem e semântica na tela inicial', () {
    testWidgets(
      'exibe seções, títulos, rótulos semânticos e ações de recuperar/descartar',
      (tester) async {
        await pumpApp(tester);

        expect(find.text('Recuperar arquivos'), findsOneWidget);
        expect(find.text('Silicon.odt'), findsOneWidget);
        expect(find.text('Dustland — A poeira'), findsOneWidget);
        expect(
          find.bySemanticsLabel(RegExp(r'^Dustland — A poeira, cópia de ')),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('Recuperar'), findsNWidgets(2));
        expect(find.bySemanticsLabel('Descartar'), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Recuperar ou descartar cópias', () {
    testWidgets(
      'Recuperar abre documento com sufixo "(recuperado)" e remove item da fila',
      (tester) async {
        final (h, _) = await pumpApp(tester);

        await tester.tap(find.bySemanticsLabel('Recuperar').first);
        await tester.pump();
        await tester.pump();

        expect(h.doc.isOpen, isTrue);
        expect(h.doc.path, isNull);
        // A fileira das abas só aparece com duas (D-054): o nome está no título.
        expect(
          h.window.titles.last,
          contains('Dustland — A poeira (recuperado)'),
        );
        expect(h.workspace.recoverable, hasLength(1));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Descartar pede confirmação, apaga arquivo recuperável e atualiza lista',
      (tester) async {
        final (h, previousStore) = await pumpApp(tester);

        await tester.tap(find.bySemanticsLabel('Descartar').last);
        await tester.pumpAndSettle();
        expect(find.text('Descartar a cópia?'), findsOneWidget);

        await tester.tap(find.widgetWithText(WTextButton, 'Descartar'));
        await tester.pumpAndSettle();

        expect(find.text('Silicon.odt'), findsNothing);
        final committedPath = previousStore
            .writingPath(previousStore.idFor(1))
            .replaceAll('.gravando', '');
        expect(File(committedPath).existsSync(), isFalse);
        expect(h.workspace.recoverable, hasLength(1));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
