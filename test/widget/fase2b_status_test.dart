// A barra de status maior e clicável (Etapa 7, passo 6, D-063): os campos
// abrem menus (as estatísticas, o idioma, o zoom), recebem o foco pelo Tab e
// respondem ao Enter.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/kit/lok/lok_payloads.dart';
import 'package:psito_quill/src/ui/organisms/document_view.dart';
import 'package:psito_quill/src/ui/organisms/outline_panel.dart';

import '../support/harness.dart';

void main() {
  Harness? current;

  Future<Harness> pumpApp(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1500, 900));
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
    h.doc.open('/livro/cap.odt');
    await tester.pump();
    await tester.pump();
    return h;
  }

  tearDown(() {
    current?.dispose();
    current = null;
  });

  group('Parsers de idioma e ajuste de zoom', () {
    test('interpreta rótulo e lista de idiomas vindos do motor', () {
      expect(parseLanguage('Português (Brasil);pt-BR'), (
        name: 'Português (Brasil)',
        tag: 'pt-BR',
      ));
      expect(parseLanguage('[Nenhum];-'), (name: '[Nenhum]', tag: '-'));
      expect(parseLanguage('sem etiqueta'), isNull);

      expect(
        parseLanguageList(
          '{"commandName":".uno:LanguageStatus","commandValues":["Português (Brasil);pt-BR","Inglês (EUA);en-US"]}',
        ),
        [
          (name: 'Inglês (EUA)', tag: 'en-US'),
          (name: 'Português (Brasil)', tag: 'pt-BR'),
        ],
      );
      expect(parseLanguageList('{"commandValues":{}}'), isEmpty);
    });

    test('calcula zoom para ajustar largura e página inteira', () {
      // A4 em pé: 11906 twips de largura, 16838 de altura (mais o espaço).
      const rowTwips = 11906 + 2 * 284.0;
      const pageHeightTwips = 16838 + 284.0;

      final widthZoom = fitZoom(
        const Size(1000, 700),
        rowTwips: rowTwips,
        pageHeightTwips: pageHeightTwips,
        whole: false,
      );
      expect(widthZoom, closeTo((1000 - 48) * 15 / rowTwips, 0.05));

      final wholePageZoom = fitZoom(
        const Size(1000, 700),
        rowTwips: rowTwips,
        pageHeightTwips: pageHeightTwips,
        whole: true,
      );
      expect(
        wholePageZoom,
        lessThan(widthZoom),
        reason: 'a página inteira cabe na altura',
      );
      expect((wholePageZoom * 20) % 1, 0, reason: 'em passos de 5 %');
      expect(
        fitZoom(
          Size.zero,
          rowTwips: rowTwips,
          pageHeightTwips: pageHeightTwips,
          whole: true,
        ),
        1,
      );
    });
  });

  group('Menus interativos, teclado e salvamento na barra de status', () {
    testWidgets(
      'menu de idioma troca idioma do parágrafo e desativa ortografia',
      (tester) async {
        final h = await pumpApp(tester);
        expect(h.doc.languages.map((l) => l.tag), ['en-US', 'pt-BR']);

        await tester.tap(find.text('Português (Brasil)'));
        await tester.pumpAndSettle();
        expect(find.text('Idioma do parágrafo'), findsOneWidget);

        await tester.tap(find.text('Inglês (EUA)'));
        await tester.pumpAndSettle();
        expect(h.kit.unoCommands.last, '.uno:LanguageStatus');
        expect(h.kit.unoArgs.last, contains('Paragraph_Inglês (EUA)'));

        await tester.tap(find.text('Português (Brasil)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sem verificação de ortografia'));
        await tester.pumpAndSettle();
        expect(h.kit.unoArgs.last, contains('Paragraph_LANGUAGE_NONE'));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('contagem de palavras abre estatísticas e Esc fecha o painel', (
      tester,
    ) async {
      final h = await pumpApp(tester);
      h.kit.emitState(
        '.uno:StateWordCount',
        '1.204 palavras, 7.010 caracteres',
      );
      await tester.pump();

      await tester.tap(find.text('1.204 palavras'));
      await tester.pumpAndSettle();
      expect(find.text('Caracteres'), findsOneWidget);
      expect(find.text('7.010'), findsOneWidget);
      expect(find.text('Páginas'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Caracteres'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('menu de zoom aplica escala fixa e ajuste à largura', (
      tester,
    ) async {
      final h = await pumpApp(tester);

      await tester.tap(find.bySemanticsLabel('100 %').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('150 %'));
      await tester.pumpAndSettle();
      expect(h.doc.zoom, 1.5);

      await tester.tap(find.bySemanticsLabel('150 %').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustar à largura'));
      await tester.pumpAndSettle();
      expect(h.doc.zoom, isNot(1.5));
      expect(h.doc.zoom, greaterThan(0.5));
      expect(tester.takeException(), isNull);
    });

    testWidgets('campo focado responde a Enter abrindo painel correspondente', (
      tester,
    ) async {
      await pumpApp(tester);
      final pageField = find.text('Página 1 de 3');

      Focus.of(tester.element(pageField)).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(find.byType(OutlinePanel), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('indicador "modificado" dispara salvamento ao ser clicado', (
      tester,
    ) async {
      final h = await pumpApp(tester);
      h.kit.emitState('.uno:ModifiedStatus', 'true');
      await tester.pump();

      await tester.tap(find.text('modificado'));
      await tester.pumpAndSettle();

      expect(h.kit.saved, isNotEmpty);
      expect(tester.takeException(), isNull);
    });
  });
}
