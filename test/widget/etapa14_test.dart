// O dia de quem escreve um livro longo (Etapa 14, D-119), no livro de 42
// capítulos: reabrir onde parou, achar o capítulo no fichário, andar pelos
// capítulos e as telas sem o que não serve nelas.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/book/book_places.dart';
import 'package:psito_quill/src/diagnostics/diagnostic_log.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill/src/ui/molecules/w_dialog.dart';
import 'package:psito_quill/src/ui/organisms/binder_panel.dart';
import 'package:psito_quill/src/ui/organisms/corkboard.dart';
import 'package:psito_quill/src/ui/organisms/inspector.dart';
import 'package:psito_quill/src/ui/organisms/preferences_view.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import '../support/harness.dart';
import '../support/writer_book.dart';
import 'beats_panel_test.dart' show commandsOf, pumpBookApp;
import 'helpers.dart';

void main() {
  Harness? current;
  tearDown(() {
    current?.dispose();
    current = null;
  });

  Future<Harness> open(WidgetTester tester, {String? at = 'c17'}) async {
    final h = current = await pumpBookApp(tester);
    h.workspace.places = BookPlaces(File('${h.dir.path}/lugares.json'));
    final dir = writeWriterBook(h.dir.path);
    if (at != null) h.workspace.places!.put(dir, (id: at, at: null));
    await tester.runAsync(() => h.workspace.openPath(dir));
    await tester.pumpAndSettle();
    return h;
  }

  String? chapter(Harness h) => h.workspace.book.docAt(h.doc.path)?.id;

  testWidgets('Dado o livro fechado no 17, quando o reabro, então volta ao 17 '
      'com o cursor no ponto', (tester) async {
    final h = await open(tester, at: null);
    expect(chapter(h), 'c1', reason: 'sem lugar guardado');
    h.workspace.openChapter(h.workspace.book.book!.findAny('c17')!);
    await tester.pumpAndSettle();
    h.kit.emit(const CursorMoved(Rect.fromLTWH(1500, 20000, 0, 300)));
    await tester.pump();
    final dir = h.workspace.book.dir!;
    await tester.runAsync(h.workspace.closeBook);
    await tester.pumpAndSettle();
    expect(h.workspace.places!.of(dir), (
      id: 'c17',
      at: const Offset(1500, 20150),
    ));
    h.kit.mice.clear();
    await tester.runAsync(() => h.workspace.openPath(dir));
    await tester.pumpAndSettle();
    expect(chapter(h), 'c17');
    expect(
      [for (final (_, x, y, _) in h.kit.mice) (x, y)],
      [(1500, 20150), (1500, 20150)],
    );
  });

  testWidgets('Dado um lugar num capítulo que sumiu, então abre o primeiro', (
    tester,
  ) async {
    final h = await open(tester, at: 'nao-existe');
    expect(chapter(h), 'c1');
  });

  testWidgets('Dado o 17 na tela, então o fichário o mostra; e o Alt+Page Down '
      'e o Alt+Page Up andam pelos capítulos', (tester) async {
    final h = await open(tester);
    expect(chapter(h), 'c17');
    Finder inBinder(String id) => find.descendant(
      of: find.byType(BinderPanel),
      matching: find.text(h.workspace.book.book!.findAny(id)!.title),
    );
    expect(inBinder('c17').hitTestable(), findsOneWidget);
    expect(inBinder('c1'), findsNothing);
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pumpAndSettle();
    }

    await press(LogicalKeyboardKey.pageDown);
    expect(chapter(h), 'c18');
    await press(LogicalKeyboardKey.pageUp);
    await press(LogicalKeyboardKey.pageUp);
    expect(chapter(h), 'c16');
    expect(inBinder('c16').hitTestable(), findsOneWidget);
  });

  testWidgets('Dada a cortiça, então ela abre no capítulo da tela, sem o '
      'Formatar ao lado, e ele volta com a página', (tester) async {
    final h = await open(tester);
    expect(find.byType(Inspector), findsOneWidget);
    commandsOf(tester).run('livro.cortica');
    await tester.pumpAndSettle();
    expect(find.byType(Inspector), findsNothing);
    expect(
      find
          .descendant(
            of: find.byType(Corkboard),
            matching: find.text(h.workspace.book.book!.findAny('c17')!.title),
          )
          .hitTestable(),
      findsOneWidget,
    );
    commandsOf(tester).run('livro.cortica');
    await tester.pumpAndSettle();
    expect(find.byType(Inspector), findsOneWidget);
  });

  testWidgets('Dadas as Batidas abertas, quando clico em Texto no trilho, '
      'então o Formatar aparece', (tester) async {
    await open(tester);
    commandsOf(tester).run('livro.batidas');
    await tester.pumpAndSettle();
    expect(find.byType(Inspector), findsNothing);
    await tester.tap(find.bySemanticsLabel('Texto').last);
    await tester.pumpAndSettle();
    expect(find.byType(Inspector), findsOneWidget);
  });

  testWidgets('Dado o Compilar, então o Esc o fecha', (tester) async {
    await open(tester);
    commandsOf(tester).run('livro.compilar');
    await tester.pumpAndSettle();
    expect(find.byType(WDialog), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(WDialog), findsNothing);
  });

  testWidgets('Dada a barra de status num livro, então ela diz o capítulo, e '
      'não o caminho', (tester) async {
    final h = await open(tester);
    expect(find.textContaining(h.workspace.book.dir!), findsNothing);
    final title = h.workspace.book.book!.findAny('c17')!.title;
    expect(find.text('Terra de Poeira — $title'), findsOneWidget);
  });

  testWidgets('Dadas as Preferências, então o registro de diagnóstico começa '
      'desligado, e o interruptor o liga', (tester) async {
    final h = current = Harness();
    expect(h.settings.diagnosticLog, isFalse);
    expect(diagnostics, isNull);
    tester.view
      ..physicalSize = const Size(1366, 768)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      themed(
        SingleChildScrollView(child: PreferencesView(settings: h.settings)),
        claro,
      ),
    );
    await tester.tap(find.text('Privacidade'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Registro de diagnóstico').first);
    await tester.pumpAndSettle();
    expect(h.settings.diagnosticLog, isTrue);
  });
}
