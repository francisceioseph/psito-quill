// A regra da casa dos componentes (Etapa 9 dos ajustes, C9.6, D-106): diálogo
// é WDialog, botão é um átomo. Lê o código, no molde do tokens_test.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// O que não se escreve fora dos átomos e das moléculas. O limite de palavra
/// deixa o WTextButton passar.
final _forbidden = RegExp(
  r'\b(AlertDialog|TextButton|FilledButton|OutlinedButton|ElevatedButton)'
  r'(\.\w+)?\(',
);

void main() {
  test('Nenhum AlertDialog, TextButton, FilledButton, OutlinedButton ou '
      'ElevatedButton fora de atoms/ e molecules/', () {
    final found = <String>[];
    for (final file in Directory('lib/src/ui').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final path = file.path.replaceAll('\\', '/');
      if (path.contains('/atoms/') || path.contains('/molecules/')) continue;
      if (path.contains('/tokens/')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final code = lines[i].split('//').first;
        if (_forbidden.hasMatch(code)) {
          found.add('$path:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(found, isEmpty, reason: '\n${found.join('\n')}');
  });

  test('Nenhum SnackBar: os avisos passam pelo NoticeCenter (D-168)', () {
    final found = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart'))
          if (RegExp(r'\b(SnackBar|ScaffoldMessenger)\b')
              .hasMatch(f.readAsStringSync()))
            f.path,
    ];
    expect(found, isEmpty);
  });
}
