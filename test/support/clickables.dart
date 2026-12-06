// Os clicáveis de uma tela e o cursor que cada um mostra (C9.3). O clicável é
// o que o leitor de tela diz que se toca; o cursor é o que o Flutter escolheria
// com o mouse no centro dele (o primeiro do caminho do toque que não passa a
// vez), sem mover mouse nenhum: o passar do mouse abriria submenus no meio da
// conta.
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ui/organisms/document_view.dart';

import 'widget_origin.dart';

class Clickable {
  Clickable(this.label, this.origin, this.cursor, {required this.enabled});
  final String label, origin;
  final MouseCursor cursor;
  final bool enabled;

  bool get wrong => enabled
      ? cursor != SystemMouseCursors.click
      : cursor == SystemMouseCursors.click;

  @override
  String toString() =>
      '${enabled ? '' : '(desligado) '}"$label" $origin: ${_name(cursor)}';
}

String _name(MouseCursor c) => c is SystemMouseCursor ? c.kind : '$c';

/// O cursor no ponto [at], pela mesma regra do MouseTracker.
MouseCursor cursorAt(WidgetTester tester, Offset at) {
  for (final entry in tester.hitTestOnBinding(at).path) {
    final target = entry.target;
    if (target is MouseTrackerAnnotation) {
      final cursor = (target as MouseTrackerAnnotation).cursor;
      if (cursor != MouseCursor.defer) return cursor;
    }
  }
  return SystemMouseCursors.basic;
}

/// Os clicáveis à vista, sem as exceções: a área do documento e os campos de
/// texto (o cursor deles é o de texto) e a cortina de um diálogo.
List<Clickable> clickablesOn(WidgetTester tester) {
  final screen = Offset.zero & tester.view.physicalSize;
  final document = [
    for (final e in find.byType(DocumentView).evaluate())
      tester.getRect(find.byElementPredicate((x) => x == e)),
  ];
  // Um botão do Material aninha dois nós de toque no mesmo lugar: conta um.
  final found = <(String, int, int), Clickable>{};
  void visit(SemanticsNode node, Matrix4 parent) {
    final transform = node.transform == null
        ? parent
        : parent.multiplied(node.transform!);
    final data = node.getSemanticsData();
    final flags = data.flagsCollection;
    if (data.hasAction(SemanticsAction.tap) &&
        !flags.isTextField &&
        !flags.isHidden) {
      final rect = MatrixUtils.transformRect(transform, node.rect);
      final centre = rect.center;
      final curtain = rect.size == screen.size;
      final page = document.any((d) => d.contains(centre) && rect.height > 200);
      if (screen.contains(centre) &&
          !curtain &&
          !page &&
          _reaches(tester, centre, node)) {
        final label = (data.label.isEmpty ? data.tooltip : data.label)
            .replaceAll('\n', ' ');
        found[(label, centre.dx.round(), centre.dy.round())] = Clickable(
          label,
          originAt(tester, centre),
          cursorAt(tester, centre),
          enabled: flags.isEnabled != Tristate.isFalse,
        );
      }
    }
    node.visitChildren((child) {
      visit(child, transform);
      return true;
    });
  }

  final root = tester
      .binding
      .renderViews
      .first
      .owner!
      .semanticsOwner!
      .rootSemanticsNode!;
  visit(root, Matrix4.identity());
  return found.values.toList();
}

/// Se o mouse em [at] alcança [node]: um menu aberto cobre o que está por
/// baixo, e o coberto não conta.
bool _reaches(WidgetTester tester, Offset at, SemanticsNode node) {
  for (final hit in tester.hitTestOnBinding(at).path) {
    var render = hit.target;
    while (render is RenderObject) {
      if (render.debugSemantics == node) return true;
      final parent = render.parent;
      if (parent == null) break;
      render = parent;
    }
    // Basta o caminho do primeiro desenho: os de cima são os pais dele.
    if (hit.target is RenderObject) return false;
  }
  return false;
}

/// Os `GestureDetector` que se tocam e não mostram a mão, mesmo os que o
/// leitor de tela não vê (a seta do fichário). Fora a área do documento.
List<String> gesturesWithoutHand(WidgetTester tester) {
  final screen = Offset.zero & tester.view.physicalSize;
  final found = <String>{};
  final detectors = find.byWidgetPredicate(
    (w) => w is GestureDetector && w.onTap != null,
  );
  for (final e in detectors.evaluate()) {
    final inDocument = e.findAncestorWidgetOfExactType<DocumentView>() != null;
    final render = e.renderObject;
    if (!createdInQuill(e) ||
        inDocument ||
        render is! RenderBox ||
        !render.hasSize) {
      continue;
    }
    final centre = render.localToGlobal(render.size.center(Offset.zero));
    if (!screen.contains(centre)) {
      continue;
    }
    // Só o que o mouse alcança: o que está coberto não conta.
    if (!tester.hitTestOnBinding(centre).path.any((h) => h.target == render) &&
        !_under(tester, centre, render)) {
      continue;
    }
    final cursor = cursorAt(tester, centre);
    if (cursor != SystemMouseCursors.click) {
      found.add('${originOf(e)}: ${_name(cursor)}');
    }
  }
  return found.toList();
}

/// Se algo dentro de [render] recebe o toque em [at].
bool _under(WidgetTester tester, Offset at, RenderObject render) {
  for (final hit in tester.hitTestOnBinding(at).path) {
    var node = hit.target;
    while (node is RenderObject) {
      if (node == render) return true;
      final parent = node.parent;
      if (parent == null) break;
      node = parent;
    }
  }
  return false;
}
