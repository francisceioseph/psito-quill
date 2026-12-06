// A paridade do Clássico 97 (C9.1, D-106): o que a faixa faz, o Clássico também
// faz, por um comando nos menus e barras ou por uma molécula comum.
@Tags(['vermelho'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/l10n/gen/app_localizations.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/commands/commands_view.dart';
import 'package:psito_quill/src/commands/menus.dart';
import 'package:psito_quill/src/kit/lok/quill_macros.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill/src/ui/molecules/measure_field.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import '../support/command_usage.dart';
import '../support/harness.dart';

/// O que só faz sentido na faixa, com o motivo.
const _ribbonOnly = {
  'exibir.recolherFaixa': 'o Clássico não tem faixa para recolher',
};

/// Os controles da faixa que chamam o `doc` direto (o anexo do plano): cada um
/// pede um comando alcançável no Clássico ou a mesma molécula na barra dele.
const _byCommand = {
  'o tamanho da página': 'layout.tamanhoPagina',
  'as margens': 'layout.margens',
  'a cor da página': 'layout.corPagina',
  'o tamanho da imagem': 'layout.tamanhoImagem',
};
const _byMolecule = {
  'o estilo do parágrafo': 'ParagraphStyleField',
  'a fonte': 'FontNameField',
  'o tamanho da fonte': 'FontSizeField',
  'a cor da fonte': 'FontColorButton',
  'o realce': 'HighlightButton',
  'o fundo do parágrafo': 'ParagraphBackgroundButton',
};

Finder _molecule(String name) =>
    find.byWidgetPredicate((w) => w.runtimeType.toString() == name);

void main() {
  Harness? current;
  tearDown(() {
    current?.dispose();
    current = null;
  });

  Future<Harness> pumpClassic(
    WidgetTester tester, {
    Size size = const Size(1500, 1000),
    double uiScale = 1,
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    final h = current = Harness();
    h.kit.bodyParagraphs = ['O gato.'];
    h.settings
      ..useTheme('classico97')
      ..inspector = false
      ..uiScale = uiScale;
    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
      ),
    );
    h.doc.open('/livro/cap.odt');
    await tester.pumpAndSettle();
    return h;
  }

  Future<void> insertImage(WidgetTester tester, Harness h) async {
    h.doc.insertImage('/fotos/capa.png');
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester, List<String> path) async {
    for (final label in path) {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }
  }

  testWidgets('Todo id de comando que a faixa monta está em editorMenus ou nas '
      'ClassicToolbars', (tester) async {
    final usage = await readCommandUsage(tester, current = Harness());

    final missing = [
      for (final id in usage.ribbon.difference(usage.classic))
        if (!_ribbonOnly.containsKey(id)) '$id (${usage.labelOf(id)})',
    ]..sort();
    expect(missing, isEmpty);
  });

  testWidgets(
    'Todo controle da faixa que chama o doc direto tem um comando com '
    'o mesmo efeito, ou um controle comum na barra do Clássico',
    (tester) async {
      final usage = await readCommandUsage(tester, current = Harness());

      final missing = [
        for (final MapEntry(key: control, value: id) in _byCommand.entries)
          if (!usage.classic.contains(id) ||
              usage.labelOf(id) == '(sem registro)')
            '$control: falta o comando $id no Clássico',
        // A última tela que a leitura montou são as barras do Clássico.
        for (final MapEntry(key: control, value: name) in _byMolecule.entries)
          if (_molecule(name).evaluate().isEmpty)
            '$control: falta a $name na barra do Clássico',
      ];
      expect(missing, isEmpty);
    },
  );

  testWidgets('No Clássico, o Formatar › Tamanho da imagem, com uma imagem '
      'escolhida, abre o diálogo, e mudar a largura com o cadeado muda o '
      'tamanho mantendo a proporção', (tester) async {
    final h = await pumpClassic(tester);
    await insertImage(tester, h);
    final image = h.doc.graphic!;
    h.kit.graphicDrags.clear();

    await openMenu(tester, ['Formatar']);
    await tester.tap(find.textContaining('Tamanho da imagem'));
    await tester.pumpAndSettle();
    final width = find.descendant(
      of: find.byType(MeasureField).first,
      matching: find.byType(TextField),
    );
    await tester.enterText(width, '5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    const cm = 1440 / 2.54;
    // Com o cadeado, a alça arrastada é a do canto.
    expect(h.kit.graphicDrags.first, (
      GraphicDrag.start,
      image.right.round(),
      image.bottom.round(),
    ));
    expect(h.kit.graphicDrags.last.$2, (image.left + 5 * cm).round());
  });

  testWidgets('No Clássico, sem imagem escolhida, o Formatar › Tamanho da '
      'imagem fica desligado', (tester) async {
    await pumpClassic(tester);

    await openMenu(tester, ['Formatar']);

    final item = find.ancestor(
      of: find.textContaining('Tamanho da imagem'),
      matching: find.byType(MenuItemButton),
    );
    expect(item, findsOneWidget);
    expect(tester.widget<MenuItemButton>(item).onPressed, isNull);
  });

  testWidgets('No Clássico, o Formatar › Página › Cor da página abre o '
      'diálogo, e escolher uma cor muda a cor da página', (tester) async {
    final h = await pumpClassic(tester);

    await openMenu(tester, ['Formatar']);
    if (find.text('Página').evaluate().isNotEmpty) {
      await openMenu(tester, ['Página']);
    }
    await tester.tap(find.textContaining('Cor da página'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Creme').last);
    await tester.pumpAndSettle();

    expect(h.kit.unoCommands, contains(quillMacro('CorPagina', [0xFFF5E0])));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
  });

  for (final (size, scale) in [
    (const Size(800, 600), 1.0),
    (const Size(1500, 1000), 2.0),
  ]) {
    testWidgets(
      'A barra de formatação do Clássico tem a fonte e o estilo com a '
      'prévia e as três cores, e cabe nos 26 px '
      '(${size.width.toInt()}×${size.height.toInt()}, '
      '${(scale * 100).toInt()} %)',
      (tester) async {
        await pumpClassic(tester, size: size, uiScale: scale);

        for (final name in _byMolecule.values) {
          final molecule = _molecule(name);
          expect(molecule, findsOneWidget, reason: name);
          expect(
            tester.getSize(molecule).height,
            lessThanOrEqualTo(classico97.density.control),
            reason: name,
          );
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  test('O Exibir do Clássico tem a largura, a página inteira, os três leiautes '
      'e a barra de estado', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    final view = editorMenus(l10n)
        .firstWhere((m) => m.title == l10n.menuView)
        .items;

    expect(
      view,
      containsAll([
        ViewCommandIds.fitWidth,
        ViewCommandIds.fitPage,
        ViewCommandIds.layoutSingle,
        ViewCommandIds.layoutMulti,
        ViewCommandIds.layoutBook,
        ViewCommandIds.statusBar,
      ]),
    );
  });
}
