// O menu Compartilhar (D-131): o mesmo no moderno e no Clássico.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/l10n/gen/app_localizations_pt.dart';
import 'package:psito_quill/src/ui/organisms/ribbon.dart';

import '../support/harness.dart';
import '../support/real_fonts.dart';
import '../support/screens.dart';

void main() {
  setUpAll(loadRealFonts);

  final l10n = AppLocalizationsPt();
  final items = [
    l10n.commandTakeToPhone,
    l10n.commandExportPdf,
    l10n.commandCompile,
    l10n.commandPrint,
  ];

  Screen screen(String name) =>
      inventoryScreens.firstWhere((s) => s.name == name);

  Future<ScreenDriver> open(
    WidgetTester tester,
    String name, {
    String theme = 'claro',
    Size size = const Size(1366, 768),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final h = Harness();
    addTearDown(h.dispose);
    return pumpScreen(tester, h, screen(name), theme: theme);
  }

  for (final theme in ['claro', 'classico97']) {
    testWidgets('Dado o tema $theme com um livro aberto, quando abro o '
        'Compartilhar, então ele tem os quatro jeitos, e o do telefone abre a '
        'janela', (tester) async {
      final d = await open(tester, 'menu Compartilhar', theme: theme);
      for (final i in items) {
        expect(find.text(i), findsOneWidget, reason: i);
      }
      await tester.tap(find.text(l10n.commandTakeToPhone));
      await d.settle();
      expect(find.textContaining('para o telefone'), findsOneWidget);
      expect(d.harness.workspace.phone!.sharedBooks, hasLength(1));
    });
  }

  testWidgets('Dada uma tela de 1366, então o nome Compartilhar aparece e as '
      'abas continuam cabendo; mais estreita, fica só o ícone', (tester) async {
    final d = await open(tester, 'editor');
    expect(find.text(l10n.menuShare), findsOneWidget);
    ScrollableState tabs() => tester.state<ScrollableState>(
      find
          .ancestor(
            of: find.text(l10n.ribbonView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(tabs().position.maxScrollExtent, 0);

    // Uma imagem traz a aba dela: o nome cede o lugar.
    d.harness.doc.insertImage('/fotos/capa.png');
    await d.settle();
    expect(find.text(l10n.ribbonImage), findsWidgets);
    expect(find.text(l10n.menuShare), findsNothing);
    expect(tabs().position.maxScrollExtent, 0);

    await tester.binding.setSurfaceSize(const Size(1200, 768));
    await tester.pump();
    expect(find.byType(Ribbon), findsOneWidget);
    expect(find.text(l10n.menuShare), findsNothing);
    expect(find.bySemanticsLabel(l10n.menuShare), findsOneWidget);
  });
}
