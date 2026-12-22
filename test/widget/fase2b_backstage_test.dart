// Os bastidores do Arquivo e a tela inicial (Etapa 7, passo 7, D-064).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/l10n/gen/app_localizations_pt.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/files/open_folder.dart';
import 'package:psito_quill/src/ui/organisms/file_panel.dart';
import 'package:psito_quill/src/ui/organisms/start_screen.dart';

import '../support/harness.dart';

void main() {
  Harness? current;

  Future<Harness> pumpApp(WidgetTester tester, {bool open = true}) async {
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
    if (open) {
      await h.workspace.openPath(h.file('capitulo-1.odt'));
      await tester.pump();
      await tester.pump();
    }
    return h;
  }

  tearDown(() {
    current?.dispose();
    current = null;
  });

  Future<void> pressCtrlW(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    addTearDown(() => tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft));
    await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  group('Formatação e painel Arquivo', () {
    test('formata tamanho de arquivo em bytes, KB e MB', () {
      final l10n = AppLocalizationsPt();
      expect(formatFileSize(900, l10n), '900 bytes');
      expect(formatFileSize(12 * 1024, l10n), '12 KB');
      expect(formatFileSize(1468006, l10n), '1,4 MB');
    });

    testWidgets(
      'com arquivo salvo, Arquivo abre em Informações e permite abrir pasta',
      (tester) async {
        final h = await pumpApp(tester);
        h.kit.emitState('.uno:StateWordCount', '250 palavras, 1400 caracteres');
        await tester.pump();

        await tester.tap(find.text('Arquivo'));
        await tester.pumpAndSettle();

        expect(find.byType(FilePanel), findsOneWidget);
        // Nas Informações e na barra de status.
        expect(find.text('capitulo-1.odt'), findsNWidgets(2));
        expect(find.text('Tamanho'), findsOneWidget);
        expect(find.text('1 bytes'), findsOneWidget);
        expect(find.text('250'), findsOneWidget);
        expect(find.text('1.400'), findsOneWidget);

        final openedFolders = <String>[];
        final previousOpenFolder = openFolder;
        openFolder = (dir) async => openedFolders.add(dir);
        addTearDown(() => openFolder = previousOpenFolder);

        await tester.tap(find.text('Abrir a pasta do arquivo'));
        expect(openedFolders, [h.dir.path]);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Recentes sinaliza arquivo inexistente e não abre item apagado',
      (tester) async {
        final h = await pumpApp(tester);
        const missingPath = '/nao/existe/velho.odt';
        h.recents.add(missingPath);

        await tester.tap(find.text('Arquivo'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Recentes'));
        await tester.pumpAndSettle();

        expect(find.text('Arquivos recentes'), findsOneWidget);
        expect(find.text('Não encontrado'), findsOneWidget);

        await tester.tap(find.text('velho.odt'));
        await tester.pumpAndSettle();

        expect(
          h.kit.opened.last,
          isNot(missingPath),
          reason: 'apagado, não abre',
        );
      },
    );

    testWidgets('Preferências alterna abertura inicial sem arquivo', (
      tester,
    ) async {
      final h = await pumpApp(tester);

      await tester.tap(find.text('Arquivo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Preferências'));
      await tester.pumpAndSettle();

      expect(h.settings.startScreen, isTrue);

      await tester.tap(find.text('Documento em branco'));
      await tester.pumpAndSettle();
      expect(h.settings.startScreen, isFalse);
    });
  });

  group('Tela inicial e atalhos de informação', () {
    testWidgets(
      'fechar a última aba exibe StartScreen; cartão abre novo documento',
      (tester) async {
        final h = await pumpApp(tester);

        await pressCtrlW(tester);

        expect(h.doc.tabs, isEmpty);
        expect(find.byType(StartScreen), findsOneWidget);
        expect(
          find.text('capitulo-1.odt'),
          findsOneWidget,
          reason: 'nos recentes',
        );

        await tester.tap(find.text('Documento em branco'));
        await tester.pump();
        await tester.pump();

        expect(h.doc.tabs, hasLength(1));
        expect(find.byType(StartScreen), findsNothing);
      },
    );

    testWidgets(
      '"Mais informações…" na contagem de palavras abre Informações',
      (tester) async {
        await pumpApp(tester);

        await tester.tap(find.textContaining('palavra'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mais informações…'));
        await tester.pumpAndSettle();

        expect(find.byType(FilePanel), findsOneWidget);
        expect(find.text('Tamanho'), findsOneWidget);
      },
    );
  });
}
