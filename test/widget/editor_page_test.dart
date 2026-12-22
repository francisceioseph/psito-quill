import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:psito_quill/src/kit/lok/quill_macros.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/commands/command_registry.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/kit/fake/fake_quill_kit.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill/src/ui/atoms/w_button.dart';
import 'package:psito_quill/src/ui/atoms/w_dropdown.dart';
import 'package:psito_quill/src/ui/molecules/style_card.dart';
import 'package:psito_quill/src/ui/molecules/font_picker.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import '../support/harness.dart';

void main() {
  Harness? current;

  Future<Harness> pumpApp(
    WidgetTester tester, {
    String path = '/livro/cap.docx',
    String? lockOwner,
    Locale locale = const Locale('pt', 'BR'),
    FakeQuillKit? fake,
    bool inspector = false,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    final h = current = Harness(kit: fake);
    // O painel Formatar repete os botões da faixa: fechar garante ocorrência única.
    h.settings.inspector = inspector;

    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
      ),
    );
    if (h.doc.kitStatus == KitStatus.ready) {
      h.doc.open(path, lockOwner: lockOwner);
    }
    await tester.pump();
    return h;
  }

  tearDown(() {
    current?.dispose();
    current = null;
  });

  Future<void> ctrl(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    addTearDown(() => tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft));
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
  }

  void typeIme(WidgetTester tester, String text) {
    tester.testTextInput.updateEditingValue(TextEditingValue(text: text));
  }

  testWidgets('o botão Negrito reflete e alterna o estado do motor', (
    tester,
  ) async {
    final h = await pumpApp(tester);
    final boldFinder = find.widgetWithIcon(
      WToggle,
      Symbols.format_bold_rounded,
    );

    expect(tester.widget<WToggle>(boldFinder).value, isFalse);

    await tester.tap(boldFinder);
    await tester.pump();

    expect(h.kit.unoCommands, contains('.uno:Bold'));
    expect(tester.widget<WToggle>(boldFinder).value, isTrue);
  });

  testWidgets('a aba Início exibe os grupos e ícones principais da faixa', (
    tester,
  ) async {
    await pumpApp(tester);

    for (final group in const [
      'Área de transferência',
      'Estilos',
      'Fonte',
      'Parágrafo',
    ]) {
      expect(find.text(group), findsWidgets, reason: group);
    }

    for (final icon in const [
      Symbols.save_rounded,
      Symbols.undo_rounded,
      Symbols.content_paste_rounded,
      Symbols.format_italic_rounded,
      Symbols.format_align_center_rounded,
    ]) {
      expect(find.byIcon(icon), findsOneWidget);
    }
  });

  testWidgets('a dica do botão exibe o atalho do esquema ativo', (
    tester,
  ) async {
    await pumpApp(tester);
    final bold = tester.widget<WToggle>(
      find.widgetWithIcon(WToggle, Symbols.format_bold_rounded),
    );
    expect(bold.tooltip, 'Negrito (Ctrl+N)');
  });

  testWidgets('Salvar grava o arquivo e exibe confirmação na barra de status', (
    tester,
  ) async {
    // Um ODT: o DOCX pergunta o formato antes (C2, o teste da janela).
    final h = await pumpApp(tester, path: '/livro/cap.odt');
    await tester.tap(find.widgetWithIcon(WButton, Symbols.save_rounded));
    await tester.pump();

    expect(h.kit.saved.single, ('/livro/cap.odt', 'odt'));
    expect(find.text('Salvo em /livro/cap.odt'), findsOneWidget);
  });

  testWidgets('documento novo solicita destino ao salvar e atualiza recentes', (
    tester,
  ) async {
    final h = await pumpApp(tester, path: '');
    h.dialogs.saveAnswer = '/livro/novo.odt';

    await ctrl(tester, LogicalKeyboardKey.keyB);
    await tester.pump();

    expect(h.dialogs.saves.single, 'Documento sem título.odt');
    expect(h.kit.saved.single, ('/livro/novo.odt', 'odt'));
    expect(h.recents.paths.first, '/livro/novo.odt');
  });

  testWidgets('Desfazer e Refazer acompanham o histórico do motor', (
    tester,
  ) async {
    final h = await pumpApp(tester);
    final undoFinder = find.widgetWithIcon(WButton, Symbols.undo_rounded);

    expect(tester.widget<WButton>(undoFinder).onPressed, isNull);

    typeIme(tester, 'olá');
    await tester.pump();
    expect(tester.widget<WButton>(undoFinder).onPressed, isNotNull);

    await ctrl(tester, LogicalKeyboardKey.keyZ);
    expect(h.kit.text, '');

    await ctrl(tester, LogicalKeyboardKey.keyR);
    expect(h.kit.text, 'olá');
  });

  testWidgets('copiar e colar respeita seleção e origem do clipboard', (
    tester,
  ) async {
    final h = await pumpApp(tester);
    h.kit.selectedText = 'palavra';

    // Sem seleção ativa, copiar não toma a área do sistema.
    await ctrl(tester, LogicalKeyboardKey.keyC);
    expect(h.kit.clipboardOwner, ClipboardOrigin.empty);

    h.kit.emit(const SelectionChanged([Rect.fromLTWH(0, 0, 100, 100)]));
    await ctrl(tester, LogicalKeyboardKey.keyC);
    expect(h.kit.clipboardOwner, ClipboardOrigin.quill);

    // Conteúdo copiado pelo próprio editor cola a seleção guardada no motor.
    await ctrl(tester, LogicalKeyboardKey.keyV);
    await tester.pump();
    expect(h.kit.unoCommands.last, quillMacro('Colar'));

    // Outro programa tomou a área: o texto dele.
    h.kit.setForeignClipboard(text: 'de fora');
    await ctrl(tester, LogicalKeyboardKey.keyV);
    await tester.pump();
    expect(h.kit.pasted, ['de fora']);
  });

  Future<void> ctrlShift(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
  }

  testWidgets('o Ctrl+Shift+V cola só o texto, nos dois jogos de atalhos', (
    tester,
  ) async {
    final h = await pumpApp(tester);
    h.kit.setForeignClipboard(text: 'de fora', rich: '<p><b>de fora</b></p>');
    await ctrlShift(tester, LogicalKeyboardKey.keyV);
    await tester.pump();
    expect(h.kit.pasted, ['de fora']);

    h.settings.shortcuts = ShortcutScheme.wordEn;
    await tester.pump();
    await ctrlShift(tester, LogicalKeyboardKey.keyV);
    await tester.pump();
    expect(h.kit.pasted, ['de fora', 'de fora']);
    expect(h.kit.pastedData, isEmpty, reason: 'nunca o HTML');
  });

  testWidgets('com o foco num campo de texto, o Ctrl+Shift+V fica com o '
      'campo', (tester) async {
    final h = await pumpApp(tester);
    h.kit.setForeignClipboard(text: 'de fora');
    await ctrl(tester, LogicalKeyboardKey.keyL); // o Localizar
    await tester.pumpAndSettle();
    final field = find.byType(EditableText).first;
    await tester.tap(field);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<EditableText>(),
      isNotNull,
      reason: 'o foco no campo',
    );
    await ctrlShift(tester, LogicalKeyboardKey.keyV);
    await tester.pump();
    expect(h.kit.pasted, isEmpty);
  });

  testWidgets('galeria de estilos aplica o estilo mapeado no motor', (
    tester,
  ) async {
    final h = await pumpApp(tester);
    await tester.tap(
      find
          .ancestor(of: find.text('Título 2'), matching: find.byType(StyleCard))
          .first,
    );
    await tester.pump();

    expect(h.kit.unoCommands.last, '.uno:StyleApply');
    expect(h.kit.unoArgs.last, contains('"Heading 2"'));
  });

  testWidgets('seletor de fonte e tamanho enviam parâmetros ao motor', (
    tester,
  ) async {
    final h = await pumpApp(tester);

    await tester.tap(find.byType(FontPicker));
    await tester.pumpAndSettle();
    expect(find.text('Noto Serif'), findsOneWidget);
    await tester.tap(find.text('Noto Serif'));
    await tester.pumpAndSettle();
    expect(h.kit.unoArgs.last, contains('"Noto Serif"'));

    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is WDropdown && w.label == 'Tamanho da fonte',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('10,5'));
    await tester.pumpAndSettle();

    expect(h.kit.unoCommands.last, '.uno:FontHeight');
    expect(h.kit.unoArgs.last, contains('10.5'));
  });

  testWidgets('barra de status atualiza página, palavras e zoom', (
    tester,
  ) async {
    final h = await pumpApp(tester);
    h.kit
      ..emitState('.uno:StatePageNumber', 'Página 2 de 30')
      ..emitState('.uno:StateWordCount', '21.069 palavras, 117.537 caracteres');
    await tester.pump();

    expect(find.text('Página 2 de 30'), findsOneWidget);
    expect(find.text('21.069 palavras'), findsOneWidget);
    expect(find.text('100 %'), findsOneWidget);

    await tester.tap(find.widgetWithIcon(WButton, Symbols.zoom_in_rounded));
    await tester.pump();
    expect(find.text('110 %'), findsOneWidget);
  });

  testWidgets('somente leitura bloqueia edição e permite salvar cópia', (
    tester,
  ) async {
    final h = await pumpApp(tester, lockOwner: 'Maria');

    expect(
      find.textContaining('Maria está com este arquivo aberto'),
      findsOneWidget,
    );
    expect(find.text('só leitura'), findsOneWidget);

    final bold = tester.widget<WToggle>(
      find.widgetWithIcon(WToggle, Symbols.format_bold_rounded),
    );
    expect(bold.onPressed, isNull);

    h.dialogs.saveAnswer = '/livro/copia.docx';
    await tester.tap(find.text('Salvar uma cópia…'));
    await tester.pumpAndSettle();

    expect(h.kit.saved.single.$1, '/livro/copia.docx');
    expect(h.kit.opened.last, '/livro/copia.docx');
    expect(h.doc.readOnly, isFalse);
  });

  testWidgets('título da janela indica arquivo ativo e estado modificado', (
    tester,
  ) async {
    final h = await pumpApp(tester);
    expect(h.window.titles.last, 'cap.docx — Psito Quill');

    typeIme(tester, 'x');
    await tester.pump();
    expect(h.window.titles.last, '• cap.docx — Psito Quill');
  });

  testWidgets(
    'Novo abre aba sem diálogo; fechar aba modificada confirma (D-054)',
    (tester) async {
      final h = await pumpApp(tester);
      typeIme(tester, 'texto');
      await tester.pump();

      await ctrl(tester, LogicalKeyboardKey.keyO);
      await tester.pumpAndSettle();
      expect(find.text('Salvar as alterações?'), findsNothing);
      expect(h.kit.opened, ['/livro/cap.docx', '']);

      h.doc.activateTab(h.doc.tabs.first);
      await tester.pumpAndSettle();

      await ctrl(tester, LogicalKeyboardKey.keyW);
      await tester.pumpAndSettle();
      expect(find.text('Salvar as alterações?'), findsOneWidget);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(h.doc.tabs, hasLength(2));

      await ctrl(tester, LogicalKeyboardKey.keyW);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Não salvar'));
      await tester.pumpAndSettle();

      expect(h.doc.tabs, hasLength(1));
      expect(h.doc.path, isNull);
      expect(h.kit.saved, isEmpty);
    },
  );

  testWidgets(
    'A janela de aviso: os três botões, o Esc cancela, e os nomes estão no '
    'leitor de tela',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final h = await pumpApp(tester, path: '/livro/cap.docx');
      // Ctrl+B é o Salvar no jogo do Word em português.
      await ctrl(tester, LogicalKeyboardKey.keyB);
      await tester.pumpAndSettle();

      expect(find.text('Salvar em DOCX?'), findsOneWidget);
      expect(find.text('Manter DOCX'), findsOneWidget);
      expect(find.text('Salvar em ODT…'), findsOneWidget);
      expect(find.text('Cancelar'), findsOneWidget);
      // O leitor de tela lê o título e o corpo como o nome da janela, e o
      // foco começa no botão principal.
      expect(
        find.bySemanticsLabel(
          RegExp(r'^Salvar em DOCX\?\n“cap\.docx” vai ser salvo em DOCX'),
        ),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(find.text('Manter DOCX')),
        isSemantics(label: 'Manter DOCX', isButton: true, isFocused: true),
      );
      expect(
        tester.getSemantics(find.text('Salvar em ODT…')),
        isSemantics(label: 'Salvar em ODT…', isButton: true),
      );
      expect(
        tester.getSemantics(find.text('Cancelar')),
        isSemantics(label: 'Cancelar', isButton: true),
      );

      // Esc cancela: não salva.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Salvar em DOCX?'), findsNothing);
      expect(h.kit.saved, isEmpty);

      // Manter: salva em DOCX, e o Ctrl+S seguinte não pergunta.
      await ctrl(tester, LogicalKeyboardKey.keyB);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Manter DOCX'));
      await tester.pumpAndSettle();
      expect(h.kit.saved.single, ('/livro/cap.docx', 'docx'));
      await ctrl(tester, LogicalKeyboardKey.keyB);
      await tester.pumpAndSettle();
      expect(find.text('Salvar em DOCX?'), findsNothing);
      expect(h.kit.saved, hasLength(2));

      // "Salvar em ODT…" abre o "Salvar como" com o nome em ODT.
      h.doc.open('/livro/outro.docx');
      await tester.pump();
      final salvou = h.workspace.save();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salvar em ODT…'));
      await tester.pumpAndSettle();
      expect(await salvou, isFalse, reason: 'o "Salvar como" falso cancela');
      expect(h.dialogs.saves, ['outro.odt']);
      semantics.dispose();
    },
  );

  testWidgets('painel Arquivo abre item recente e fecha com Esc', (
    tester,
  ) async {
    final h = await pumpApp(tester);
    final recent = h.file('capitulo-2.odt');
    h.recents.add(recent);

    await tester.tap(find.text('Arquivo'));
    await tester.pumpAndSettle();
    expect(find.text('Recentes'), findsOneWidget);

    await tester.tap(find.text('Recentes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('capitulo-2.odt'));
    await tester.pumpAndSettle();

    expect(h.kit.opened.last, recent);
    expect(find.text('Recentes'), findsNothing);

    await tester.tap(find.text('Arquivo'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Recentes'), findsNothing);
  });

  testWidgets('esquema de atalhos Word em inglês alterna Ctrl+B e Ctrl+S', (
    tester,
  ) async {
    final h = await pumpApp(tester, path: '/livro/cap.odt');

    await tester.tap(find.text('Arquivo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Preferências'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Atalhos de teclado'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Word em inglês'));
    await tester.pumpAndSettle();

    expect(h.settings.shortcuts, ShortcutScheme.wordEn);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    await ctrl(tester, LogicalKeyboardKey.keyB);
    expect(h.kit.unoCommands.last, '.uno:Bold');

    await ctrl(tester, LogicalKeyboardKey.keyS);
    expect(h.kit.saved, hasLength(1));
  });

  testWidgets('alternar para o tema escuro atualiza tema e preferências', (
    tester,
  ) async {
    final h = await pumpApp(tester);
    h.kit.unoCommands.clear();

    await tester.tap(find.widgetWithIcon(WToggle, Symbols.dark_mode_rounded));
    await tester.pumpAndSettle();

    expect(h.kit.unoCommands, ['.uno:ChangeTheme']);
    expect(
      (h.settings.themeFamily, h.settings.themeMode),
      ('moderno', QuillThemeMode.escuro),
    );
    final scaffold = Theme.of(tester.element(find.byType(Scaffold)));
    expect(scaffold.scaffoldBackgroundColor, escuro.colors.surface);
  });

  testWidgets('exibe mensagem de erro quando o arquivo falha ao abrir', (
    tester,
  ) async {
    await pumpApp(
      tester,
      fake: FakeQuillKit(openFails: true),
      path: '/livro/estragado.docx',
    );
    expect(
      find.textContaining('Não foi possível abrir estragado.docx'),
      findsWidgets,
    );
  });

  testWidgets('exibe aviso quando o motor falha ao iniciar', (tester) async {
    await pumpApp(tester, fake: FakeQuillKit(failStart: true));
    expect(find.textContaining('O motor não ligou'), findsWidgets);
  });

  testWidgets('localização em inglês traduz rótulos da interface', (
    tester,
  ) async {
    await pumpApp(tester, locale: const Locale('en'));
    final bold = tester.widget<WToggle>(
      find.widgetWithIcon(WToggle, Symbols.format_bold_rounded),
    );
    expect(bold.label, 'Bold');
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('ações e regiões principais possuem rótulo semântico', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var disposed = false;
    void disposeHandle() {
      if (!disposed) {
        disposed = true;
        handle.dispose();
      }
    }

    addTearDown(disposeHandle);

    await pumpApp(tester);

    for (final name in const [
      'Negrito',
      'Itálico',
      'Desfazer',
      'Colar',
      'Centralizar',
      'Fonte',
      'Tamanho da fonte',
      'Estilo Título 1',
      'Localizar',
      'Inserir',
      'Modo escuro',
      'Documento',
      'Arquivo',
      'Aumentar o zoom',
    ]) {
      expect(
        find.bySemanticsLabel(RegExp('^$name')),
        findsWidgets,
        reason: name,
      );
    }

    disposeHandle();
  });

  test('FakeQuillKit implementa a interface QuillKit', () {
    final QuillKit kit = FakeQuillKit();
    expect(kit.textureId(0), -1);
  });
}
