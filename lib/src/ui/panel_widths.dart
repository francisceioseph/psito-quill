// As regras da largura dos painéis (B1, D-104), em funções puras: a moldura
// que arrasta (`ResizableSide`), a `EditorPage` e o `Settings` perguntam aqui.
// Todas as medidas são lógicas, de dentro do `UiZoom`.
import 'dart:math' as math;

/// Os limites de um painel, o que a página guarda para si e os passos do
/// teclado (as setas, e as setas com o Shift).
const panelMin = 240.0;
const panelMax = 480.0;
const pageMin = 360.0;
const panelStep = 16.0;
const panelBigStep = 64.0;

/// Os painéis que têm largura própria. O nome vai para o `preferencias.json`;
/// o [standard] é a largura de quem nunca arrastou.
enum PanelId {
  fichario(280),
  notas(320),
  estrutura(280),
  localizar(320),
  estilos(280),
  comentarios(280),
  alteracoes(280),
  formatar(300),
  batidas(300),
  ficha(300);

  const PanelId(this.standard);

  final double standard;
}

/// A largura que cabe: entre o mínimo e o máximo, deixando [pageMin] para a
/// página numa janela de [window] em que [others] já está tomado (os trilhos e
/// o outro painel). Numa janela apertada, o mínimo do painel ganha do mínimo
/// da página.
double fitPanelWidth(
  double wanted, {
  required double window,
  required double others,
}) {
  final room = window - others - pageMin;
  return math.max(panelMin, math.min(wanted.clamp(panelMin, panelMax), room));
}

/// Um passo do teclado: [direction] é 1 (alarga) ou -1 (estreita).
double stepPanelWidth(double current, int direction, {bool big = false}) =>
    (current + direction * (big ? panelBigStep : panelStep))
        .clamp(panelMin, panelMax)
        .toDouble();
