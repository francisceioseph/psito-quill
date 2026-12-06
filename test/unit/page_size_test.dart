// A regra da casa para as páginas (Etapa 10): uma página que cresce sem limite
// vira o lugar onde cada etapa nova encosta o que precisa de um contexto.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _maxFileLines = 700;
const _maxMethodLines = 120;

void main() {
  final files = [
    for (final e in Directory('lib/src/ui/pages').listSync(recursive: true))
      if (e is File && e.path.endsWith('.dart')) e,
  ];

  test('Nenhum arquivo de lib/src/ui/pages passa de $_maxFileLines linhas', () {
    final big = {
      for (final f in files)
        if (f.readAsLinesSync().length > _maxFileLines)
          f.path: f.readAsLinesSync().length,
    };
    expect(big, isEmpty);
  });

  test(
    'Nenhum método de lib/src/ui/pages passa de $_maxMethodLines linhas',
    () {
      final big = <String, int>{};
      for (final f in files) {
        final lines = f.readAsLinesSync();
        // Um membro da classe começa com dois espaços e termina na linha antes
        // do próximo; o que passa disso é um método grande demais.
        var start = -1;
        String? name;
        void close(int end) {
          if (start >= 0 && end - start > _maxMethodLines) {
            big['${f.path}:$name'] = end - start;
          }
        }

        for (var i = 0; i < lines.length; i++) {
          final m = RegExp(r'^  [A-Za-z].*?(\w+)\(').firstMatch(lines[i]);
          if (m != null) {
            close(i);
            start = i;
            name = m.group(1);
          }
        }
        close(lines.length);
      }
      expect(big, isEmpty);
    },
  );
}
