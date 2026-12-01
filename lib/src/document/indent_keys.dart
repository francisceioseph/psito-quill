// O Tab, o Shift+Tab e o Backspace no começo do parágrafo (Etapa 7, M5,
// D-102): para onde vai a tecla, e o filtro barato que olha o x do cursor.
//
// No Word, o Tab no começo do parágrafo recua em vez de inserir uma
// tabulação, e o Backspace desfaz o recuo. A regra do recuo mora na macro
// `RecuoNoTab` / `RecuoNoBackspace` (que confere o começo do parágrafo e o
// que é "à mão"); aqui só se decide se vale a pena chamá-la: no meio do
// texto a tecla vai direto ao motor, sem macro (o Backspace é a tecla mais
// repetida depois das letras).
import 'dart:ui' show Rect;

import '../kit/quill_kit.dart' show RulerInfo;

/// As teclas que recuam.
enum IndentKey { tab, shiftTab, backspace }

/// Para onde vai a tecla: ela mesma, ou a macro que confere o começo do
/// parágrafo.
enum IndentRoute { key, macro }

IndentRoute indentRouteFor(
  IndentKey key, {
  required bool enabled, // a preferência
  required bool hasSelection,
  required bool inTable, // o Tab da tabela anda de célula
  required bool inList, // o Tab da lista muda o nível
  required bool caretAtFirstLine, // o cursor no x da primeira linha
}) => enabled && !hasSelection && !inTable && !inList && caretAtFirstLine
    ? IndentRoute.macro
    : IndentRoute.key;

/// O vão entre as páginas em 1/100 mm (os 284 twips), onde começa a página
/// quando o motor não diz o `pageOffset`.
const _pageGapMm100 = 501.0;

/// O x do cursor no da primeira linha do parágrafo, com 1 px de folga. É o
/// filtro barato: errar para a macro custa só uma macro (ela confere), e
/// errar para a tecla dá o comportamento de antes. Sem a régua do motor, não
/// sabe: false.
bool caretAtFirstLine({
  required Rect cursor,
  required RulerInfo? ruler,
  required double leftCm,
  required double firstLineCm,
  required double pxPerTwip,
}) {
  if (ruler == null || pxPerTwip <= 0) return false;
  const twipsPerMm100 = 1440 / 2540;
  final firstLineX =
      ((ruler.pageOffset ?? _pageGapMm100) +
          ruler.leftMargin +
          (leftCm + firstLineCm) * 1000) *
      twipsPerMm100;
  return (cursor.left - firstLineX).abs() <= 1 / pxPerTwip;
}
