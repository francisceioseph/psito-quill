// O inventário do bisel (Etapa 9 dos ajustes, Fase 1, C9.4). Monta os átomos
// de bisel numa variante escura falsa e MEDE quantos pixels saem #FFFFFF ou
// #C0C0C0, as cores claras do 97. Fica fora do ./test.sh:
//   flutter test --run-skipped --tags inventario
@Tags(['inventario'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../support/bevel_atoms.dart';
import '../support/inverted_theme.dart';
import '../support/real_fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  for (final MapEntry(key: name, value: atom) in bevelAtoms().entries) {
    testWidgets('Inventário do bisel: $name', (tester) async {
      final n = await classicWhitesOf(tester, atom, invertedClassic());
      // ignore: avoid_print
      print('BISEL|$name|${n.total} px|branco ${n.white}|#C0C0C0 ${n.silver}');
    });
  }
}
