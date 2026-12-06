// A auditoria de acessibilidade (Etapa 12, D-109): todo clicável do editor tem
// nome (WCAG 4.1.2) e alvo de 24 × 24 (2.5.8), nas quatro famílias de que o
// uso depende. A árvore de semântica é a mesma que o leitor de tela vê.
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';

import '../support/harness.dart';

Rect _global(SemanticsNode n) {
  var m = Matrix4.identity();
  for (SemanticsNode? cur = n; cur != null; cur = cur.parent) {
    if (cur.transform != null) m = cur.transform!.multiplied(m);
  }
  return MatrixUtils.transformRect(m, n.rect);
}

void main() {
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
