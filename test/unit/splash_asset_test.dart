// A janelinha de inicialização nativa (D-108) lê o ícone dos assets do
// Flutter, ao lado do executável. Se o arquivo sair do `pubspec.yaml` ou
// mudar de tamanho, ela some em silêncio: este teste segura isso.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const icon = 'assets/icon/org.psito.quill-128.png';

  test('o ícone da janelinha está nos assets e tem 128 × 128', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('- $icon'));
    final png = File(icon).readAsBytesSync();
    // O IHDR: a largura e a altura, de 4 bytes cada, a partir do byte 16.
    final data = ByteData.sublistView(png);
    expect(data.getUint32(16), 128);
    expect(data.getUint32(20), 128);
  });

  test('a janelinha não aparece nas medições nem nos testes', () {
    final src = File('linux/runner/splash.cc').readAsStringSync();
    expect(src, contains('"--bench"'));
    expect(src, contains('PSITO_QUILL_TESTE_SEM_FOCO'));
    expect(src, contains('gtk_window_set_accept_focus(w, FALSE)'));
  });
}
