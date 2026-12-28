// A tela Plugins, o menu e a paleta (Fase 5, Etapa 3, D-122), no app com o
// motor e o processo do plugin de mentira.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/commands/command_registry.dart';
import 'package:psito_quill/src/plugins/plugin_manager.dart';
import 'package:psito_quill/src/sync/phone_service.dart';
import 'package:psito_quill/src/ui/atoms/w_segmented.dart';
import 'package:psito_quill/src/ui/atoms/w_switch.dart';
import 'package:psito_quill/src/ui/molecules/w_dialog.dart';
import 'package:psito_quill/src/ui/organisms/document_view.dart';
import 'package:psito_quill/src/ui/organisms/plugins_view.dart';
import 'package:psito_quill/src/ui/organisms/preferences_view.dart';

import '../support/clickables.dart';
import '../support/fake_plugin_process.dart';
import '../support/harness.dart';
import '../support/plugin_stub.dart';
import '../support/screens.dart' show fakeAi;
import '../support/real_fonts.dart';

void main() {
  // As larguras das abas e dos menus são as das letras.
  setUpAll(loadRealFonts);
  late Harness h;
  late PluginManager plugins;
  final opened = <FakePluginProcess>[];

  setUp(opened.clear);
  tearDown(() {
    plugins.dispose();
    h.dispose();
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    String theme = 'claro',
    void Function(FakePluginProcess p, String id)? onCommand,
  }) async {
    tester.view
      ..physicalSize = const Size(1500, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    h = Harness();
    h.settings
      ..useTheme(theme)
      ..inspector = false;
    h.workspace.plugins = plugins = pluginManager(
      h,
      opened: opened,
      onCommand: onCommand,
    );
    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
      ),
    );
    h.doc.open('/a.odt');
    await tester.pumpAndSettle();
  }

  CommandRegistry commands(WidgetTester tester) =>
      tester.widget<DocumentView>(find.byType(DocumentView)).commands;

  String origin({
    String name = 'Contador de falas',
    Object? api = 1,
    Object? id = 'eu.contar',
  }) => writePlugin(
    Directory('${h.dir.path}/origem'),
    manifestJson(
      id: id,
      name: name,
      api: api,
      permissions: ['livro:ler', 'exportar'],
    ),
  );

  void installOn() {
    final files = plugins.inspect(origin());
    plugins
      ..install(files)
      ..enable(files);
  }

  Finder inDialog(String text) =>
      find.descendant(of: find.byType(WDialog), matching: find.text(text));

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> openScreen(WidgetTester tester) async {
    commands(tester).run('ferramentas.plugins');
    await tester.pumpAndSettle();
    expect(find.byType(PluginsView), findsOneWidget);
  }

  testWidgets('Instalar, ligar, usar, ver a mensagem e remover', (
    tester,
  ) async {
    await pumpApp(
      tester,
      onCommand: (p, id) => p
        ..say('contei 12')
        ..finish(),
    );
    final registry = commands(tester);
    await openScreen(tester);
    expect(find.text('Nenhum plugin instalado.'), findsOneWidget);

    h.dialogs.directoryAnswer = origin();
    await tap(tester, find.text('Instalar de uma pasta…'));
    expect(inDialog('Instalar “Contador de falas”?'), findsOneWidget);
    expect(
      inDialog('• Ler todos os capítulos, as notas e as metas do livro'),
      findsOneWidget,
    );
    expect(plugins.plugins, isEmpty, reason: 'nada antes do sim');
    await tap(tester, inDialog('Instalar'));
    expect(plugins.plugins.single.on, isFalse);
    expect(registry.pluginCommandIds, isEmpty);

    await tap(tester, find.byType(WSwitch));
    expect(registry.pluginCommandIds, ['plugin:eu.contar/contar']);
    expect(opened, isEmpty, reason: 'ligado e parado não tem processo');

    registry.run('plugin:eu.contar/contar');
    await tester.pumpAndSettle();
    expect(find.text('contei 12'), findsOneWidget);

    await tap(tester, find.byTooltip('Remover “Contador de falas”'));
    await tap(tester, inDialog('Remover'));
    expect(registry.pluginCommandIds, isEmpty);
    expect(opened.single.killed, isTrue);
    expect(find.text('Nenhum plugin instalado.'), findsOneWidget);
  });

  testWidgets('Desistir na janela das permissões não instala', (tester) async {
    await pumpApp(tester);
    await openScreen(tester);
    h.dialogs.directoryAnswer = origin();
    await tap(tester, find.text('Instalar de uma pasta…'));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(plugins.plugins, isEmpty);
  });

  testWidgets('Dado um manifesto ruim ou um id repetido, Quando instalo, Então '
      'a tela recusa e diz o motivo', (tester) async {
    await pumpApp(tester);
    installOn();
    await openScreen(tester);
    Future<void> refuses(String folder, String reason) async {
      h.dialogs.directoryAnswer = folder;
      await tap(tester, find.text('Instalar de uma pasta…'));
      expect(find.byType(WDialog), findsNothing);
      expect(find.textContaining(reason), findsOneWidget);
    }

    await refuses(origin(), 'já está em uso');
    await refuses(origin(api: 2), 'outra versão do Quill');
    await refuses(origin(id: '../fora'), 'um id que não vale');
    await refuses(h.dir.path, 'não tem um plugin');
    expect(plugins.plugins, hasLength(1));
  });

  testWidgets('Dado que os arquivos mudaram, Então ele está desligado, e ligar '
      'pergunta de novo', (tester) async {
    await pumpApp(tester);
    installOn();
    final lua = File('${plugins.store.folderOf('eu.contar').path}/plugin.lua')
      ..writeAsStringSync('outro');
    commands(tester).run('plugin:eu.contar/contar');
    await tester.pumpAndSettle();
    expect(opened, isEmpty, reason: 'o código novo não rodou');
    expect(find.textContaining('foi desligado'), findsOneWidget);
    expect(commands(tester).pluginCommandIds, isEmpty);

    await openScreen(tester);
    await tap(tester, find.byType(WSwitch));
    expect(find.textContaining('mudou. Ligar assim mesmo?'), findsOneWidget);
    await tap(tester, inDialog('Cancelar'));
    expect(plugins.plugins.single.on, isFalse);
    await tap(tester, find.byType(WSwitch));
    await tap(tester, inDialog('Ligar'));
    expect(plugins.plugins.single.on, isTrue);
    expect(lua.readAsStringSync(), 'outro');
  });

  testWidgets('Dado um atalho escolhido para um comando de plugin, Quando '
      'desligo e ligo, Então o atalho continua', (tester) async {
    await pumpApp(tester);
    installOn();
    const id = 'plugin:eu.contar/contar';
    h.settings.customShortcuts = {
      id: encodeActivator(
        const SingleActivator(LogicalKeyboardKey.f8, control: true),
      ),
    };
    await tester.pumpAndSettle();
    final registry = commands(tester);
    expect(registry.shortcutLabelOf(id), 'Ctrl+F8');
    plugins.disable('eu.contar');
    await tester.pumpAndSettle();
    expect(registry[id], isNull);
    plugins.enable(plugins.current('eu.contar'));
    await tester.pumpAndSettle();
    expect(registry.shortcutLabelOf(id), 'Ctrl+F8');
  });

  testWidgets('A faixa: o menu Plugins ganha e perde os comandos', (
    tester,
  ) async {
    var runs = 0;
    await pumpApp(
      tester,
      onCommand: (p, _) {
        runs++;
        p.finish();
      },
    );
    await tap(tester, find.text('Revisão'));
    await tap(tester, find.text('Plugins'));
    expect(find.text('Gerenciar plugins…'), findsOneWidget);
    expect(find.text('Contar as falas'), findsNothing);
    await tap(tester, find.text('Plugins'));

    installOn();
    await tester.pumpAndSettle();
    await tap(tester, find.text('Plugins'));
    await tap(tester, find.text('Contar as falas'));
    expect(runs, 1);
    plugins.disable('eu.contar');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Plugins'));
    expect(find.text('Contar as falas'), findsNothing);
  });

  testWidgets('O Clássico: o menu Plugins tem os mesmos comandos', (
    tester,
  ) async {
    await pumpApp(tester, theme: 'classico97');
    installOn();
    await tester.pumpAndSettle();
    await tap(tester, find.text('Plugins'));
    expect(find.text('Contar as falas'), findsOneWidget);
    await tap(tester, find.text('Gerenciar plugins…'));
    expect(find.byType(PluginsView), findsOneWidget);
  });

  testWidgets('A paleta acha o comando pelo nome e pelo menu', (tester) async {
    await pumpApp(tester);
    installOn();
    await tester.pumpAndSettle();
    commands(tester).run('exibir.paleta');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).last, 'plugins falas');
    await tester.pumpAndSettle();
    expect(find.text('Contar as falas'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
  });

  testWidgets('A janela de um plugin diz de quem é, e o Enter de quem estava '
      'escrevendo não responde por ela', (tester) async {
    final answers = <Object?>[];
    await pumpApp(
      tester,
      onCommand: (p, _) => unawaited(() async {
        answers.add(
          await p.ask('ui.perguntar', {
            'texto': 'Apagar tudo?',
            'botoes': ['Sim', 'Não'],
          }),
        );
        p.finish();
      }()),
    );
    installOn();
    commands(tester).run('plugin:eu.contar/contar');
    await tester.pumpAndSettle();
    expect(inDialog('Plugin: Contador de falas'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(answers, isEmpty);
    await tap(tester, inDialog('Não'));
    expect(answers, [2]);
    plugins.disable('eu.contar');
  });

  testWidgets('Um erro do plugin avisa na barra, e o texto segue', (
    tester,
  ) async {
    await pumpApp(tester, onCommand: (p, _) => p.finish('t.lua:3: quebrou'));
    installOn();
    commands(tester).run('plugin:eu.contar/contar');
    await tester.pumpAndSettle();
    expect(find.textContaining('parou com um erro'), findsOneWidget);
    await openScreen(tester);
    expect(find.text('t.lua:3: quebrou'), findsOneWidget);
    expect(opened.single.killed, isFalse, reason: 'um erro não o mata');
    plugins.disable('eu.contar');
  });

  testWidgets('Numa janela de 1366, nenhuma aba das Preferências sai cortada', (
    tester,
  ) async {
    await pumpApp(tester);
    // Com o telefone e a IA também: é a fileira mais cheia.
    fakeAi(h);
    h.workspace.phone = PhoneService(
      Directory('${h.dir.path}/telefone'),
      announce: false,
    );
    addTearDown(h.workspace.phone!.dispose);
    tester.view.physicalSize = const Size(1366, 768);
    await openScreen(tester);
    final tabs = find.descendant(
      of: find.byType(WSegmented<PreferencesSection>),
      matching: find.byType(RichText),
    );
    expect(tabs, findsNWidgets(PreferencesSection.values.length));
    for (final p in tester.renderObjectList<RenderParagraph>(tabs)) {
      expect(
        p.getMaxIntrinsicWidth(double.infinity),
        lessThanOrEqualTo(p.size.width + 0.5),
        reason: p.text.toPlainText(),
      );
    }
  });

  testWidgets('A tela: tudo o que se clica tem nome, tamanho e a mão', (
    tester,
  ) async {
    for (final theme in ['claro', 'classico97']) {
      await pumpApp(tester, theme: theme);
      installOn();
      await openScreen(tester);
      final handle = tester.ensureSemantics();
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      final view = clickablesOn(tester);
      expect(
        view.map((c) => c.label),
        containsAll(['Remover “Contador de falas”', 'Instalar de uma pasta…']),
      );
      expect(view.where((c) => c.wrong), isEmpty);
      handle.dispose();
      if (theme == 'claro') {
        await tester.pumpWidget(const SizedBox());
        plugins.dispose();
        h.dispose();
      }
    }
  });
}
