// "arquivo.dart:linha" do widget do Quill que desenhou algo na tela, para os
// inventários dizerem onde mexer.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A origem do que está no ponto [at].
String originAt(WidgetTester tester, Offset at) {
  for (final entry in tester.hitTestOnBinding(at).path) {
    final target = entry.target;
    if (target is RenderObject) return originOfRender(target);
  }
  return '?';
}

String originOfRender(RenderObject render) {
  final creator = render.debugCreator;
  if (creator is! DebugCreator) return '?';
  return originOf(creator.element);
}

/// Sobe do [element] até o primeiro widget criado num arquivo do Quill; um
/// átomo diz também quem o usou.
String originOf(Element element) {
  final chain = <String>[];
  bool take(Element e) {
    final at = _createdAt(e);
    if (at != null) chain.add(at);
    return chain.length < 2 || chain.last.startsWith('atoms/');
  }

  if (take(element)) element.visitAncestorElements(take);
  return chain.isEmpty ? '?' : chain.toSet().join(' < ');
}

/// Se o próprio widget de [element] foi escrito no Quill (e não é um de dentro
/// do Material).
bool createdInQuill(Element element) => _createdAt(element) != null;

String? _createdAt(Element e) {
  final json = e.toDiagnosticsNode().toJsonMap(
    InspectorSerializationDelegate(service: WidgetInspectorService.instance),
  );
  final at = json['creationLocation'] as Map<String, Object?>?;
  final file = at?['file'] as String?;
  const ui = '/psito-quill/lib/src/ui/';
  if (file == null || !file.contains(ui)) return null;
  return '${file.split(ui).last}:${at!['line']}';
}
