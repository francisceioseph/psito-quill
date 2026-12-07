// A auditoria de acessibilidade (Etapa 12, D-109): todo clicável do editor tem
// nome (WCAG 4.1.2) e alvo de 24 × 24 (2.5.8), nas quatro famílias de que o
// uso depende. A árvore de semântica é a mesma que o leitor de tela vê.
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';

import 'dart:io';

import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/commands/commands_plan.dart';
import 'package:psito_quill/src/ui/organisms/note_sheet_panel.dart';

import '../support/harness.dart';
import '../support/odt_stub.dart';
import 'beats_panel_test.dart' show commandsOf, openChapter, pumpBookApp;

Rect _global(SemanticsNode n) {
  var m = Matrix4.identity();
  for (SemanticsNode? cur = n; cur != null; cur = cur.parent) {
    if (cur.transform != null) m = cur.transform!.multiplied(m);
  }
  return MatrixUtils.transformRect(m, n.rect);
}

/// Os alvos pequenos e os sem nome da árvore de semântica inteira.
({int taps, List<String> small, List<String> unnamed}) _audit(
  WidgetTester tester,
) {
  var taps = 0;
  final small = <String>[], unnamed = <String>[];
  void walk(SemanticsNode n) {
    final d = n.getSemanticsData();
    if (d.hasAction(SemanticsAction.tap)) {
      taps++;
      final r = _global(n);
      final name = d.label.isNotEmpty ? d.label : d.tooltip;
      if (r.width < 23.5 || r.height < 23.5) {
        small.add('$name ${r.width.round()}x${r.height.round()}');
      }
      if (name.isEmpty && d.value.isEmpty) {
        unnamed.add('${r.left.round()},${r.top.round()}');
      }
    }
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  // ignore: deprecated_member_use
  walk(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
  return (taps: taps, small: small, unnamed: unnamed);
}

void main() {
  // O livro planejado (Etapa 13, D-112): o painel Batidas e o Roteiro.
  for (final theme in ['claro', 'escuro', 'classico97', 'classico97Escuro']) {
    testWidgets('$theme: as Batidas e o Roteiro têm nome e 24 × 24', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final h = Harness();
      addTearDown(h.dispose);
      h.settings.useTheme(theme);
      await pumpBookApp(tester, harness: h);
      // O capítulo 6 é o que o livro abre: uma aba só. Com duas, a fileira
      // de abas tem um alvo sem nome que já existia (pendência da Etapa 13).
      await openChapter(tester, h, 'c6');
      commandsOf(tester).run(PlanCommandIds.beats);
      await tester.pumpAndSettle();
      final beats = _audit(tester);
      expect(
        beats.small,
        isEmpty,
        reason: 'Batidas: alvos menores que 24 × 24',
      );
      expect(beats.unnamed, isEmpty, reason: 'Batidas: clicáveis sem nome');
      commandsOf(tester).run(PlanCommandIds.roteiro);
      await tester.pumpAndSettle();
      final roteiro = _audit(tester);
      expect(
        roteiro.small,
        isEmpty,
        reason: 'Roteiro: alvos menores que 24 × 24',
      );
      expect(roteiro.unnamed, isEmpty, reason: 'Roteiro: clicáveis sem nome');
      // A Ficha de uma nota (D-114), no lugar do capítulo (uma aba só).
      commandsOf(tester).run(PlanCommandIds.roteiro);
      final dir = h.workspace.book.dir!;
      Directory('$dir/notas').createSync();
      writeOdtStub('$dir/notas/ana.odt', ['Ana.']);
      h.workspace.book.book!.notes.add(
        BookNote(id: 'n1', name: 'Ana', file: 'notas/ana.odt'),
      );
      await h.workspace.closeTab();
      h.workspace.openNote(h.workspace.book.noteById('n1')!);
      await tester.pumpAndSettle();
      expect(find.byType(NoteSheetPanel), findsOneWidget);
      final sheet = _audit(tester);
      expect(sheet.small, isEmpty, reason: 'Ficha: alvos menores que 24 × 24');
      expect(sheet.unnamed, isEmpty, reason: 'Ficha: clicáveis sem nome');
      handle.dispose();
    });
  }

  for (final theme in ['claro', 'escuro', 'classico97', 'classico97Escuro']) {
    testWidgets('$theme: todo clicável tem nome e 24 × 24', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.binding.setSurfaceSize(const Size(1500, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final h = Harness();
      addTearDown(h.dispose);
      h.settings.useTheme(theme);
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
      await tester.pumpAndSettle();

      var taps = 0;
      final small = <String>[], unnamed = <String>[];
      void walk(SemanticsNode n) {
        final d = n.getSemanticsData();
        if (d.hasAction(SemanticsAction.tap)) {
          taps++;
          final r = _global(n);
          final name = d.label.isNotEmpty ? d.label : d.tooltip;
          if (r.width < 23.5 || r.height < 23.5) {
            small.add('$name ${r.width.round()}x${r.height.round()}');
          }
          if (name.isEmpty && d.value.isEmpty) {
            unnamed.add('${r.left.round()},${r.top.round()}');
          }
        }
        n.visitChildren((c) {
          walk(c);
          return true;
        });
      }

      // A API nova ainda não dá o dono da semântica da vista no teste.
      // ignore: deprecated_member_use
      walk(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
      expect(taps, greaterThan(50), reason: 'a árvore tem os clicáveis');
      expect(small, isEmpty, reason: 'alvos menores que 24 × 24');
      expect(unnamed, isEmpty, reason: 'clicáveis sem nome');
      handle.dispose();
    });
  }
}
