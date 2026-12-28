import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/l10n/gen/app_localizations.dart';
import 'package:psito_quill/src/commands/command_registry.dart';
import 'package:psito_quill/src/commands/commands_document.dart';
import 'package:psito_quill/src/commands/commands_view.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/organisms/engine_context_menu.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../support/harness.dart';

void main() {
  Command cmd(String id, VoidCallback run, {bool Function()? canRun}) =>
      Command(
        id: id,
        label: id,
        icon: Symbols.circle_rounded,
        run: run,
        canRun: canRun,
        shortcuts: const {
          ShortcutScheme.wordPt: SingleActivator(
            LogicalKeyboardKey.keyN,
            control: true,
          ),
          ShortcutScheme.wordEn: SingleActivator(
            LogicalKeyboardKey.keyB,
            control: true,
          ),
        },
      );

  test('um id só por comando', () {
    final r = CommandRegistry()..register(cmd('a', () {}));
    expect(() => r.register(cmd('a', () {})), throwsArgumentError);
  });

  test('run respeita o canRun', () {
    var ran = 0;
    var allowed = false;
    final r = CommandRegistry()
      ..register(cmd('a', () => ran++, canRun: () => allowed));
    expect(r.run('a'), isFalse);
    allowed = true;
    expect(r.run('a'), isTrue);
    expect(ran, 1);
    expect(r.run('nao-existe'), isFalse);
  });

  test('o atalho segue o jogo escolhido', () {
    final r = CommandRegistry()..register(cmd('negrito', () {}));
    expect(r.shortcutOf('negrito')!.trigger, LogicalKeyboardKey.keyN);
    r.scheme = ShortcutScheme.wordEn;
    expect(r.shortcutOf('negrito')!.trigger, LogicalKeyboardKey.keyB);
  });

  testWidgets('match encontra o comando pela tecla', (tester) async {
    final r = CommandRegistry()..register(cmd('negrito', () {}));
    final keyboard = HardwareKeyboard.instance;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    const n = KeyDownEvent(
      physicalKey: PhysicalKeyboardKey.keyN,
      logicalKey: LogicalKeyboardKey.keyN,
      timeStamp: Duration.zero,
    );
    expect(r.match(n, keyboard)?.id, 'negrito');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(r.match(n, keyboard), isNull);
  });

  test('trocar o jogo avisa a faixa (as dicas mudam)', () {
    final r = CommandRegistry()..register(cmd('negrito', () {}));
    var n = 0;
    r.addListener(() => n++);
    expect(r.shortcutLabelOf('negrito'), 'Ctrl+N');
    r.scheme = ShortcutScheme.wordEn;
    expect(n, 1);
    expect(r.shortcutLabelOf('negrito'), 'Ctrl+B');
    expect(r.tooltipOf('negrito'), 'negrito (Ctrl+B)');
    r.dispose();
  });

  group('os comandos do editor', () {
    late Harness h;
    late CommandRegistry r;
    setUp(() {
      h = Harness();
      r = CommandRegistry();
      registerEditorCommands(
        r,
        doc: h.doc,
        workspace: h.workspace,
        l10n: lookupAppLocalizations(const Locale('pt')),
      );
    });
    tearDown(() {
      r.dispose();
      h.dispose();
    });

    for (final scheme in ShortcutScheme.values) {
      test('nenhum atalho repetido no jogo ${scheme.name}', () {
        final seen = <String, String>{};
        for (final c in r.all) {
          final a = c.shortcuts[scheme];
          if (a == null) continue;
          final key = '${a.control}${a.alt}${a.shift}${a.trigger.keyId}';
          expect(
            seen[key],
            isNull,
            reason: '${c.id} e ${seen[key]} têm o mesmo atalho',
          );
          seen[key] = c.id;
        }
      });
    }

    test('o colar sem formatação (M2) é o Ctrl+Shift+V nos dois jogos, '
        'e só com o documento editável', () {
      for (final scheme in ShortcutScheme.values) {
        final a = r[CommandIds.pastePlain]!.shortcuts[scheme]!;
        expect(
          (a.trigger, a.control, a.shift, a.alt),
          (LogicalKeyboardKey.keyV, true, true, false),
          reason: scheme.name,
        );
      }
      expect(r[CommandIds.pastePlain]!.enabled, isFalse);
      h.doc.open('/a.odt');
      expect(r[CommandIds.pastePlain]!.enabled, isTrue);
    });

    test('o menu de contexto tem as outras formas depois do colar', () {
      final ids = contextEntries(
        const [],
        lookupAppLocalizations(const Locale('pt')),
        inTable: false,
        onImage: false,
      ).whereType<CommandEntry>().map((e) => e.id).toList();
      expect(
        [CommandIds.pasteMerged, CommandIds.pastePlain].map(ids.indexOf),
        [1, 2].map((n) => ids.indexOf(CommandIds.paste) + n),
      );
    });

    test('os atalhos do Word em português', () {
      String? s(String id) {
        r.scheme = ShortcutScheme.wordPt;
        return r.shortcutLabelOf(id);
      }

      expect(s(CommandIds.bold), 'Ctrl+N');
      expect(s(CommandIds.italic), 'Ctrl+I');
      expect(s(CommandIds.underline), 'Ctrl+S');
      expect(s(CommandIds.save), 'Ctrl+B');
      expect(s(CommandIds.open), 'Ctrl+A');
      expect(s(CommandIds.newDocument), 'Ctrl+O');
      expect(s(CommandIds.selectAll), 'Ctrl+T');
      expect(s(CommandIds.redo), 'Ctrl+R');
      expect(s(CommandIds.saveAs), 'F12');
      expect(s(CommandIds.heading1), 'Ctrl+Alt+1');
    });

    test('sem documento, os comandos de edição ficam desligados', () {
      expect(r[CommandIds.bold]!.enabled, isFalse);
      expect(r[CommandIds.paste]!.enabled, isFalse);
      expect(
        r[CommandIds.newDocument]!.enabled,
        isTrue,
        reason: 'o motor está ligado',
      );
    });

    test('Título 1 aplica o estilo pelo nome do LibreOffice', () {
      h.doc.open('/a.odt');
      r.run(CommandIds.heading1);
      expect(h.kit.unoCommands.last, '.uno:StyleApply');
      expect(h.kit.unoArgs.last, contains('"Heading 1"'));
    });
  });

  group('as teclas do zoom e da interface (B3)', () {
    late Harness h;
    late CommandRegistry r;
    late Settings settings;
    setUp(() {
      h = Harness();
      settings = Settings(null);
      r = CommandRegistry();
      final l10n = lookupAppLocalizations(const Locale('pt'));
      registerEditorCommands(r, doc: h.doc, workspace: h.workspace, l10n: l10n);
      registerViewCommands(
        r,
        doc: h.doc,
        view: _NoView(),
        l10n: l10n,
        settings: settings,
      );
      h.doc.open('/a.odt');
    });
    tearDown(() {
      r.dispose();
      settings.dispose();
      h.dispose();
    });

    KeyDownEvent down(
      LogicalKeyboardKey logical,
      PhysicalKeyboardKey physical,
    ) => KeyDownEvent(
      physicalKey: physical,
      logicalKey: logical,
      timeStamp: Duration.zero,
    );

    Future<String?> press(
      WidgetTester tester,
      LogicalKeyboardKey logical,
      PhysicalKeyboardKey physical, {
      bool shift = false,
      bool alt = false,
    }) async {
      final mods = [
        LogicalKeyboardKey.controlLeft,
        if (shift) LogicalKeyboardKey.shiftLeft,
        if (alt) LogicalKeyboardKey.altLeft,
      ];
      for (final m in mods) {
        await tester.sendKeyDownEvent(m);
      }
      final id = r
          .match(down(logical, physical), HardwareKeyboard.instance)
          ?.id;
      for (final m in mods.reversed) {
        await tester.sendKeyUpEvent(m);
      }
      return id;
    }

    testWidgets('Dado o jogo pt, quando aperto Ctrl+Shift+= (o "+" do ABNT2), '
        'então roda o "Aumentar o zoom"', (tester) async {
      final id = await press(
        tester,
        LogicalKeyboardKey.equal,
        PhysicalKeyboardKey.equal,
        shift: true,
      );
      expect(id, CommandIds.zoomIn);
    });

    testWidgets('No GTK o Shift+= chega como o "+" (logicalKey add): também '
        'aumenta o zoom', (tester) async {
      final id = await press(
        tester,
        LogicalKeyboardKey.add,
        PhysicalKeyboardKey.equal,
        shift: true,
      );
      expect(id, CommandIds.zoomIn);
    });

    testWidgets('Quando aperto Ctrl+numpadAdd, Ctrl+numpadSubtract e '
        'Ctrl+numpad0, então rodam o aumentar, o diminuir e o 100 %', (
      tester,
    ) async {
      expect(
        await press(
          tester,
          LogicalKeyboardKey.numpadAdd,
          PhysicalKeyboardKey.numpadAdd,
        ),
        CommandIds.zoomIn,
      );
      expect(
        await press(
          tester,
          LogicalKeyboardKey.numpadSubtract,
          PhysicalKeyboardKey.numpadSubtract,
        ),
        CommandIds.zoomOut,
      );
      expect(
        await press(
          tester,
          LogicalKeyboardKey.numpad0,
          PhysicalKeyboardKey.numpad0,
        ),
        CommandIds.zoomReset,
      );
    });

    testWidgets('Dado o "Aumentar o zoom" com um atalho escolhido pela '
        'pessoa, quando aperto Ctrl+Shift+=, então ele não roda', (
      tester,
    ) async {
      r.overrides = {
        CommandIds.zoomIn: const SingleActivator(
          LogicalKeyboardKey.keyZ,
          control: true,
          alt: true,
        ),
      };
      expect(
        await press(
          tester,
          LogicalKeyboardKey.equal,
          PhysicalKeyboardKey.equal,
          shift: true,
        ),
        isNull,
      );
    });

    test('Dado um comando com o atalho Ctrl+=, quando escolho Ctrl+Shift+= '
        'para outro comando, então o conflito aparece', () {
      final c = r.commandWithShortcut(
        const SingleActivator(
          LogicalKeyboardKey.equal,
          control: true,
          shift: true,
        ),
        except: CommandIds.bold,
      );
      expect(c?.id, CommandIds.zoomIn);
      final n = r.commandWithShortcut(
        const SingleActivator(LogicalKeyboardKey.numpad0, control: true),
      );
      expect(n?.id, CommandIds.zoomReset);
    });

    test('variantsOf: o "+" e o "-" ganham as do teclado numérico, o 0 também, '
        'e as outras teclas nenhuma', () {
      String show(List<SingleActivator> l) =>
          l.map((a) => '${a.shift ? "S" : ""}${a.trigger.keyLabel}').join(',');
      const ctrlEq = SingleActivator(LogicalKeyboardKey.equal, control: true);
      expect(variantsOf(ctrlEq).map((a) => a.trigger), [
        LogicalKeyboardKey.equal,
        LogicalKeyboardKey.add,
        LogicalKeyboardKey.numpadAdd,
      ], reason: show(variantsOf(ctrlEq)));
      expect(variantsOf(ctrlEq).first.shift, isTrue);
      expect(variantsOf(ctrlEq)[1].shift, isTrue);
      expect(
        variantsOf(
          const SingleActivator(LogicalKeyboardKey.minus, control: true),
        ).map((a) => a.trigger),
        [LogicalKeyboardKey.numpadSubtract],
      );
      expect(
        variantsOf(
          const SingleActivator(LogicalKeyboardKey.digit0, control: true),
        ).map((a) => a.trigger),
        [LogicalKeyboardKey.numpad0],
      );
      expect(
        variantsOf(
          const SingleActivator(LogicalKeyboardKey.keyN, control: true),
        ),
        isEmpty,
      );
      // Com o Shift já apertado no atalho, o "=" não ganha o "+": não há
      // outro teclado em que ele seja a mesma tecla.
      expect(
        variantsOf(
          const SingleActivator(
            LogicalKeyboardKey.equal,
            control: true,
            shift: true,
          ),
        ),
        isEmpty,
      );
    });

    testWidgets('Quando aperto Ctrl+Alt+= duas vezes, então o uiScale vai a '
        '1,2; quando aperto Ctrl+Alt+- dez vezes, então ele para em 0,8, e '
        'o zoom da página não muda', (tester) async {
      final zoom = h.doc.zoom;
      for (var i = 0; i < 2; i++) {
        expect(
          await press(
            tester,
            LogicalKeyboardKey.equal,
            PhysicalKeyboardKey.equal,
            alt: true,
          ),
          ViewCommandIds.uiBigger,
        );
        r.run(ViewCommandIds.uiBigger);
      }
      expect(settings.uiScale, closeTo(1.2, 1e-9));
      for (var i = 0; i < 10; i++) {
        r.run(ViewCommandIds.uiSmaller);
      }
      expect(settings.uiScale, closeTo(0.8, 1e-9));
      expect(h.doc.zoom, zoom);
      r.run(ViewCommandIds.uiNormal);
      expect(settings.uiScale, 1.0);
      expect(r.shortcutOf(ViewCommandIds.uiNormal), isNull);
    });

    testWidgets('Quando aperto Ctrl+Alt+0, então roda o "Corpo de texto", e '
        'a interface não muda', (tester) async {
      final id = await press(
        tester,
        LogicalKeyboardKey.digit0,
        PhysicalKeyboardKey.digit0,
        alt: true,
      );
      expect(id, CommandIds.bodyText);
      expect(settings.uiScale, 1.0);
    });
  });
}

/// Os comandos só pedem; estes testes não chegam a chamar a tela.
class _NoView implements EditorViewActions {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
