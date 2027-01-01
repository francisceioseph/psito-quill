// A seção Integração com IA (D-155): o aviso, o "Entendi", os livros, o copiar,
// a lista da sessão e o sinal na barra.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ai/ai_broker.dart' show AiDeed;
import 'package:psito_quill/src/ai/ai_service.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/ui/molecules/notice_toast.dart';
import 'package:psito_quill/src/ui/organisms/ai_section.dart';
import 'package:psito_quill/src/ui/organisms/changes_panel.dart';
import 'package:psito_quill/src/ui/organisms/preferences_view.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import '../support/harness.dart';
import 'helpers.dart';

void main() {
  late Harness h;
  late AiService ai;
  late Directory session;
  final copied = <String>[];

  setUp(() {
    copied.clear();
    h = Harness();
    session = Directory.systemTemp.createTempSync('ia-');
    // Como a pasta da sessão de verdade: só desta conta.
    Process.runSync('chmod', ['700', session.path]);
    ai = AiService(
      File('${h.dir.path}/ia.json'),
      h.workspace,
      session: session,
    );
    h.workspace.ai = ai;
  });

  Future<void> real(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> done(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    unawaited(ai.setEnabled(false));
    await real(tester);
    ai.dispose();
    h.dispose();
    session.deleteSync(recursive: true);
  }

  Future<void> open(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1366, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      themed(
        SingleChildScrollView(
          child: PreferencesView(
            settings: h.settings,
            ai: ai,
            openBookDir: '/livros/Dustland.psitobook',
            onCopy: copied.add,
            initial: PreferencesSection.ai,
          ),
        ),
        claro,
      ),
    );
  }

  Finder toggle() => find.bySemanticsLabel('Ligar a integração com IA');

  testWidgets('Dado o aviso, quando não marco "Entendi", então ela não liga; '
      'marcado, liga, e o aviso continua na tela', (tester) async {
    await open(tester);
    expect(find.text('O seu texto pode sair deste computador'), findsOneWidget);
    expect(find.text('Dustland'), findsNothing);
    await tester.tap(toggle());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ligar'));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Ligar a integração com IA?'), findsOneWidget);
    expect(ai.enabled, isFalse);
    // Desistir não liga.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect((ai.enabled, ai.understood), (false, false));

    await tester.tap(toggle());
    await tester.pumpAndSettle();
    await tester.tap(
      find.text('Entendi que o texto pode sair deste computador'),
    );
    await tester.pump();
    await tester.tap(find.text('Ligar'));
    await tester.pumpAndSettle();
    await real(tester);
    expect((ai.enabled, ai.understood), (true, true));
    expect(find.text('O seu texto pode sair deste computador'), findsOneWidget);

    // O livro começa fora.
    expect(ai.canRead('/livros/Dustland.psitobook'), isFalse);
    await tester.tap(find.bySemanticsLabel('Dustland'));
    await tester.pumpAndSettle();
    expect(ai.canRead('/livros/Dustland.psitobook'), isTrue);

    await tester.tap(find.text('Copiar o comando do Claude Code'));
    await tester.tap(find.text('Copiar a configuração'));
    expect(copied.first, startsWith('claude mcp add --scope user psito-quill'));
    final config = jsonDecode(copied.last) as Map<String, Object?>;
    expect(config.toString(), contains('/lib/psito-quill-mcp'));

    // Religar não pergunta de novo.
    await tester.tap(toggle());
    await tester.pumpAndSettle();
    expect(ai.enabled, isFalse);
    await tester.tap(toggle());
    await tester.pumpAndSettle();
    expect(ai.enabled, isTrue);
    await done(tester);
  });

  testWidgets('Dado um livro liberado, quando deixo sugerir, então confirmo '
      'antes, e desligar a leitura leva a licença junto', (tester) async {
    await open(tester);
    await tester.runAsync(() => ai.setEnabled(true, understood: true));
    await real(tester);
    const dir = '/livros/Dustland.psitobook';
    Finder suggest() =>
        find.bySemanticsLabel('Deixar sugerir mudanças em “Dustland”');
    expect(suggest(), findsNothing);
    ai.setCanRead(dir, true);
    await tester.pumpAndSettle();
    await tester.tap(suggest());
    await tester.pumpAndSettle();
    expect(find.textContaining('sem você aceitar'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(ai.canSuggest(dir), isFalse);

    await tester.tap(suggest());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deixar sugerir'));
    await tester.pumpAndSettle();
    expect(ai.canSuggest(dir), isTrue);
    // Tirar não pergunta.
    await tester.tap(suggest());
    await tester.pumpAndSettle();
    expect(ai.canSuggest(dir), isFalse);
    await done(tester);
  });

  testWidgets('Dada uma sugestão, então o aviso diz onde, e "Ver" abre o '
      'painel Alterações', (tester) async {
    tester.view
      ..physicalSize = const Size(1600, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    h.kit.start();
    h.workspace.book.adopt(
      '${h.dir.path}/b.psitobook',
      Book(
        title: 'Terra',
        nodes: [
          BookNode(
            id: 'c1',
            kind: BookNodeKind.chapter,
            title: 'A poeira',
            file: 'capitulos/c1.odt',
          ),
        ],
      ),
    );
    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
        locale: const Locale('pt'),
      ),
    );
    h.doc.open('${h.dir.path}/b.psitobook/capitulos/c1.odt');
    await tester.pumpAndSettle();
    expect(ai.names!().author('Claude'), 'IA (Claude)');
    ai.onSuggested!((
      at: DateTime(2026, 12, 29),
      program: 'Claude',
      deed: AiDeed.suggest,
      where: 'A poeira',
      id: 'c1',
      count: 3,
    ));
    await tester.pumpAndSettle();
    expect(
      find.text('A IA sugeriu mudanças em 3 parágrafos de “A poeira”.'),
      findsOneWidget,
    );
    expect(find.byType(ChangesPanel), findsNothing);
    await tester.tap(find.text('Ver'));
    await tester.pumpAndSettle();
    expect(find.byType(ChangesPanel), findsOneWidget);
    await done(tester);
  });

  test('um caminho com aspas não escapa do comando', () {
    expect(
      claudeCodeCommand("/a b/d'x"),
      "claude mcp add --scope user psito-quill -- '/a b/d'\\''x'",
    );
  });

  testWidgets(
    'Dada uma IA que se conecta, então um aviso aparece e a barra diz '
    'enquanto ela está ligada; o clique abre a seção',
    (tester) async {
      tester.view
        ..physicalSize = const Size(1600, 1000)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      h.kit.start();
      await tester.pumpWidget(
        QuillApp(
          workspace: h.workspace,
          settings: h.settings,
          window: h.window,
          showMemory: false,
          locale: const Locale('pt'),
        ),
      );
      h.doc.open('');
      await tester.pumpAndSettle();
      expect(find.text('IA conectada: lendo'), findsNothing);

      final socket = await tester.runAsync(() async {
        await ai.setEnabled(true, understood: true);
        return Socket.connect(
          InternetAddress(
            '${session.path}/psito-quill/ia.sock',
            type: InternetAddressType.unix,
          ),
          0,
        );
      });
      await real(tester);
      expect(find.text('IA conectada: lendo'), findsOneWidget);
      expect(
        find.textContaining('Uma IA se conectou ao Quill'),
        findsOneWidget,
      );

      // O aviso sai sozinho, depois do tempo de quem tem um botão (D-168).
      await tester.pump(NoticeToast.staysToAct);
      await tester.pumpAndSettle();
      expect(find.textContaining('Uma IA se conectou ao Quill'), findsNothing);
      await tester.tap(find.text('IA conectada: lendo'));
      await tester.pumpAndSettle();
      expect(find.byType(AiSection), findsOneWidget);

      await tester.runAsync(() async => socket!.destroy());
      await real(tester);
      expect(ai.connected, isFalse);
      expect(find.text('IA conectada: lendo'), findsNothing);
      await done(tester);
    },
  );
}
