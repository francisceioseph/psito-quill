// O pacote do livro é Dart puro (D-121): o telefone o usa, e lá não há motor.
// Uma dependência do Flutter ou do app aqui quebraria isso em silêncio.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Dado o pacote psito_quill_book, quando olho os imports, então só há '
      'dart: (menos dart:ui e dart:ffi) e os arquivos dele', () {
    final files = Directory('packages/psito_quill_book/lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    expect(files, isNotEmpty);
    final directive = RegExp(
      r'''^(?:import|export)\s+['"]([^'"]+)['"]''',
      multiLine: true,
    );
    final allowed = RegExp(r'^(dart:(?!ui|ffi)[a-z_]+|[a-z_]+\.dart)$');
    final strange = [
      for (final f in files)
        for (final m in directive.allMatches(f.readAsStringSync()))
          if (!allowed.hasMatch(m[1]!)) '${f.path}: ${m[1]}',
    ];
    expect(strange, isEmpty);
  });
}
