// As regras puras da largura dos painéis (Etapa 8 dos ajustes, D-104).
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ui/panel_widths.dart';

void main() {
  test('fitPanelWidth: 300 numa janela larga dá 300; 600 dá 480; 100 dá 240; '
      '400 numa janela de 1000 com 84 tomados dá 400; numa janela de 683 '
      '(1366 em 200 %), com 84 tomados, dá 240 (o mínimo do painel ganha)', () {
    expect(fitPanelWidth(300, window: 3000, others: 84), 300);
    expect(fitPanelWidth(600, window: 3000, others: 84), 480);
    expect(fitPanelWidth(100, window: 3000, others: 84), 240);
    expect(fitPanelWidth(400, window: 1000, others: 84), 400);
    expect(fitPanelWidth(400, window: 683, others: 84), 240);
    // O teto da página: 1000 − 400 tomados − 360 = 240 < 300.
    expect(fitPanelWidth(480, window: 1100, others: 400), 340);
  });

  test('stepPanelWidth: 280 + 1 dá 296; com o Shift, 344; nunca sai de 240 a '
      '480', () {
    expect(stepPanelWidth(280, 1), 296);
    expect(stepPanelWidth(280, 1, big: true), 344);
    expect(stepPanelWidth(280, -1), 264);
    expect(stepPanelWidth(250, -1, big: true), 240);
    expect(stepPanelWidth(470, 1), 480);
  });

  test('a largura de quem nunca arrastou é a de antes desta etapa', () {
    expect(
      {for (final p in PanelId.values) p.name: p.standard},
      {
        'fichario': 280,
        'notas': 320,
        'estrutura': 280,
        'localizar': 320,
        'estilos': 280,
        'comentarios': 280,
        'alteracoes': 280,
        'formatar': 300,
        'batidas': 300,
        'ficha': 300,
      },
    );
  });
}
