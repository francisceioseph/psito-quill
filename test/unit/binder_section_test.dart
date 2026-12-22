// A altura das seções de baixo da sanfona do fichário (D-116).
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ui/organisms/binder_section.dart';

void main() {
  test('Dado lugar de sobra, então cada seção leva o que pede', () {
    expect(binderSectionHeights([40, 120, 40], 400), [40, 120, 40]);
  });

  test(
    'Dado pouco lugar, então as pequenas levam tudo e a grande, o resto',
    () {
      expect(binderSectionHeights([40, 400, 40], 200), [40, 120, 40]);
    },
  );

  test('Dadas duas grandes, então dividem igual', () {
    expect(binderSectionHeights([300, 400], 200), [100, 100]);
  });

  test('Dado um lugar negativo, então nenhuma seção tem altura', () {
    expect(binderSectionHeights([40, 40], -10), [0, 0]);
  });

  test('Dado pouco lugar e um mínimo, então a seção aberta mostra ao menos '
      'ele, e nunca mais do que pede (D-119)', () {
    expect(binderSectionHeights([200, 40], 20, least: 80), [80, 40]);
  });
}
