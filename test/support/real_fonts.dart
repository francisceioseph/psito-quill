// As fontes de verdade nos testes que medem texto. Por padrão o Flutter usa
// nos testes uma fonte em que cada letra é um quadrado, e "-1,25 cm" mediria
// o dobro. Aqui entram a Roboto (a dos temas modernos), que vem com o
// Flutter, e a Liberation Sans (a do Clássico 97), instalada com o
// LibreOffice.
import 'dart:io';

import 'package:flutter/services.dart';

Future<void> loadRealFonts() async {
  final flutter = Platform.environment['FLUTTER_ROOT']!;
  await _load('Roboto', [
    for (final w in ['Regular', 'Medium', 'Bold'])
      '$flutter/bin/cache/artifacts/material_fonts/Roboto-$w.ttf',
  ]);
  await _load('Liberation Sans', [
    for (final w in ['Regular', 'Bold'])
      '/usr/share/fonts/truetype/liberation/LiberationSans-$w.ttf',
  ]);
}

Future<void> _load(String family, List<String> paths) async {
  final loader = FontLoader(family);
  var found = false;
  for (final path in paths) {
    final file = File(path);
    if (!file.existsSync()) continue;
    found = true;
    loader.addFont(file.readAsBytes().then((b) => ByteData.sublistView(b)));
  }
  if (found) await loader.load();
}
