// A página fechada com uma janela ainda aberta (Etapa 10, os defeitos da mesma
// classe): a resposta que chega depois não pode mexer numa tela que já saiu.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/commands/commands_view.dart';
import 'package:psito_quill/src/ui/organisms/ribbon.dart';

import '../support/harness.dart';

void main() {
  Harness? current;
  tearDown(() {
    current?.dispose();
    current = null;
  });

  testWidgets('Quando a página sai com o painel Arquivo aberto e a janela de '
      'imagem ainda espera, a resposta que chega depois não derruba nada', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final h = current = Harness();
    h.settings.inspector = false;
    h.dialogs.imageGate = Completer<String?>();
    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
      ),
    );
    h.doc.open('/livro/cap.docx');
    await tester.pumpAndSettle();
    final commands = tester.widget<Ribbon>(find.byType(Ribbon)).commands;

    commands[ViewCommandIds.insertImage]!.run();
    commands[ViewCommandIds.filePanel]!.run();
    await tester.pumpAndSettle();
    // A página sai (a janela segue esperando) e só então a resposta chega.
    await tester.pumpWidget(const SizedBox());
    h.dialogs.imageGate!.complete(null);
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}
