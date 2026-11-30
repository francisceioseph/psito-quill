// As telas do arquivo que segue o título (Etapa 4 dos ajustes, C5, D-100):
// a aba de um capítulo mostra o título dele (o caminho fica na dica), e o
// fichário pergunta antes de renomear um capítulo aberto e modificado.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/ui/organisms/binder_panel.dart';
import 'package:psito_quill/src/ui/organisms/doc_tabs.dart';

import '../support/harness.dart';

void main() {
  Harness? current;
  tearDown(() {
    current?.dispose();
    current = null;
  });

  /// O app com um livro de um capítulo, "O Poço", aberto numa aba.
  Future<(Harness, String)> pumpBook(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1500, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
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
    final dir = '${h.dir.path}/Livro.psitobook';
    createBookDir(dir);
    File('$dir/capitulos/001-o-poco.odt').writeAsStringSync('');
    writeBook(
      dir,
      Book(
        title: 'Livro',
        nodes: [
          BookNode(
            id: 'a',
            kind: BookNodeKind.chapter,
            title: 'O Poço',
            file: 'capitulos/001-o-poco.odt',
          ),
        ],
      ),
    );
    await tester.runAsync(() => h.workspace.openBook(dir));
    await tester.pump();
    return (h, dir);
  }

  testWidgets(
    'Dado um capítulo do livro numa aba, então a aba mostra o título do '
    'capítulo, e a dica, o caminho',
    (tester) async {
      final (h, dir) = await pumpBook(tester);
      // Um documento avulso ao lado: a fileira aparece com duas abas.
      h.workspace.openPath('${h.dir.path}/avulso.odt');
      await tester.pump();
      await tester.pump();

      final strip = find.byType(DocTabStrip);
      expect(
        find.descendant(of: strip, matching: find.text('O Poço')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: strip, matching: find.text('avulso.odt')),
        findsOneWidget,
        reason: 'fora do livro, o nome do arquivo, como antes',
      );
      expect(
        find.descendant(
          of: strip,
          matching: find.byWidgetPredicate(
            (w) => w is Tooltip && w.message == '$dir/capitulos/001-o-poco.odt',
          ),
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('O Poço'), findsWidgets);
    },
  );

  testWidgets(
    'Dado um capítulo aberto e modificado, quando o renomeio no fichário, '
    'então a pergunta aparece, com o botão principal no foco, e o Enter salva '
    'e renomeia o arquivo',
    (tester) async {
      final (h, dir) = await pumpBook(tester);
      h.doc.insertText('x');
      await tester.pump();
      final binderItem = find.descendant(
        of: find.byType(BinderPanel),
        matching: find.text('O Poço'),
      );
      await tester.tap(binderItem);
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pump();
      await tester.pump();
      await tester.enterText(find.byType(TextField).first, 'A Poeira');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.text('Salvar e renomear o arquivo?'), findsOneWidget);
      expect(find.bySemanticsLabel('Salvar e renomear'), findsOneWidget);
      expect(find.bySemanticsLabel('Agora não'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(find.text('Salvar e renomear o arquivo?'), findsNothing);
      expect(h.kit.saved.last.$1, '$dir/capitulos/001-o-poco.odt');
      expect(readBook(dir).find('a')!.$1.file, 'capitulos/001-a-poeira.odt');
      expect(File('$dir/capitulos/001-a-poeira.odt').existsSync(), isTrue);
      expect(h.doc.path, '$dir/capitulos/001-a-poeira.odt');
    },
  );
}
