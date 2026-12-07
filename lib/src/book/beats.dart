// As batidas de cada capítulo (Etapa 13, D-112): as regras, puras, sem tela
// nem disco. Quem muda e grava o `livro.json` é o BookController; quem mostra
// é o painel Batidas, o Roteiro, o cartão da cortiça e o fichário.
//
// Uma batida é um item curto do plano do capítulo ("A descida: 40 nós, sem
// Poeira"), com "feita". Elas moram no `BookNode.beats`, que já está na
// memória com o livro: nada de cópia à parte.
import 'book.dart';
import 'book_io.dart' show accentFold;

/// Quantas batidas estão feitas, de quantas; null numa parte e num
/// capítulo sem batidas (não há o que mostrar).
({int done, int total})? beatProgress(BookNode? node) {
  if (node == null || node.isPart || node.beats.isEmpty) return null;
  return (
    done: node.beats.where((b) => b.done).length,
    total: node.beats.length,
  );
}

/// "3/5", para o fichário, o cartão e a barra de estado; null sem batidas.
String? beatCountLabel(BookNode? node) {
  final p = beatProgress(node);
  return p == null ? null : '${p.done}/${p.total}';
}

/// Põe [text] no fim das batidas de [node]. Um texto vazio não entra.
/// Devolve se entrou.
bool addBeat(BookNode node, String text) {
  final t = text.trim();
  if (node.isPart || t.isEmpty) return false;
  node.beats.add(Beat(t));
  return true;
}

/// Marca ou desmarca a batida [i].
bool toggleBeat(BookNode node, int i) {
  if (i < 0 || i >= node.beats.length) return false;
  node.beats[i].done = !node.beats[i].done;
  return true;
}

/// Troca o texto da batida [i]. Vazio não apaga (quem apaga é o
/// [removeBeat]): devolve false e deixa como estava.
bool editBeat(BookNode node, int i, String text) {
  final t = text.trim();
  if (i < 0 || i >= node.beats.length || t.isEmpty) return false;
  if (node.beats[i].text == t) return false;
  node.beats[i].text = t;
  return true;
}

/// Tira a batida [i] e a devolve (para o "Desfazer" pô-la de volta com o
/// [insertBeat]); null fora da lista.
Beat? removeBeat(BookNode node, int i) {
  if (i < 0 || i >= node.beats.length) return null;
  return node.beats.removeAt(i);
}

/// Põe [beat] na posição [i] (presa às pontas).
void insertBeat(BookNode node, int i, Beat beat) {
  if (node.isPart) return;
  node.beats.insert(i.clamp(0, node.beats.length), beat);
}

/// Sobe ou desce a batida [i] uma posição (Alt+↑/↓, a alternativa ao
/// arrastar, WCAG 2.5.7). Devolve a posição nova (a mesma, nas pontas).
int nudgeBeat(BookNode node, int i, {required bool up}) {
  if (i < 0 || i >= node.beats.length) return i;
  final to = up ? i - 1 : i + 1;
  if (to < 0 || to >= node.beats.length) return i;
  final b = node.beats.removeAt(i);
  node.beats.insert(to, b);
  return to;
}

/// Move a batida [from] do capítulo [fromId] para a posição [to] do
/// capítulo [toId] (o Roteiro). No mesmo capítulo é reordenar, e [to] é o
/// índice na lista de antes de tirar (como o soltar de um arrastar). Vale
/// também para os rascunhos. false: um id que não é capítulo, ou fora da
/// lista; nada muda.
bool moveBeat(
  Book book, {
  required String fromId,
  required int from,
  required String toId,
  required int to,
}) {
  final src = book.findAny(fromId), dst = book.findAny(toId);
  if (src == null || dst == null || src.isPart || dst.isPart) return false;
  if (from < 0 || from >= src.beats.length) return false;
  final beat = src.beats.removeAt(from);
  var i = to;
  if (identical(src, dst) && from < i) i--;
  dst.beats.insert(i.clamp(0, dst.beats.length), beat);
  return true;
}

/// As batidas de um capítulo, lidas de um texto (o importador, D-115).
typedef BeatGroup = ({String title, int? number, List<Beat> beats});

final _heading = RegExp(r'^(#{1,6})\s+(.+?)\s*#*\s*$');
final _item = RegExp(r'^\s*(?:[-*+]|\d+[.)])\s+(?:\[( |x|X)\]\s+)?(.+?)\s*$');

/// "Cap 7 – O Poço", "Capítulo 7: O Poço", "7. O Poço": o número e o título.
final _numbered = RegExp(
  r'^(?:cap(?:[ií]tulo)?\.?\s*)?(\d+)\s*(?:[–—:.\-)]\s*)?(.*)$',
  caseSensitive: false,
);

/// Lê as batidas de um texto em Markdown simples (o importador): os títulos
/// viram capítulos, e os itens de lista embaixo de cada um viram batidas
/// (`- [x]` é uma batida feita). O nível dos capítulos é o menor nível de
/// título que tem uma lista logo embaixo: um "# Batidas do livro" no alto,
/// sem lista, não vira capítulo. Um título desse nível sem lista dá zero
/// batidas. O número sai do começo do título ("Cap 7 – O Poço" → 7, "O
/// Poço").
List<BeatGroup> parseBeats(String text) {
  final lines = text.replaceAll('\r\n', '\n').split('\n');
  // Os títulos (a linha, o nível, o texto) e se cada um tem lista embaixo.
  final heads = <({int line, int level, String text, bool hasList})>[];
  for (var i = 0; i < lines.length; i++) {
    final m = _heading.firstMatch(lines[i]);
    if (m == null) continue;
    var hasList = false;
    for (var k = i + 1; k < lines.length; k++) {
      if (_heading.hasMatch(lines[k])) break;
      if (_item.hasMatch(lines[k])) {
        hasList = true;
        break;
      }
    }
    heads.add((line: i, level: m[1]!.length, text: m[2]!, hasList: hasList));
  }
  final withList = heads.where((h) => h.hasList);
  if (withList.isEmpty) {
    return [];
  }
  final level = withList.map((h) => h.level).reduce((a, b) => a < b ? a : b);
  final out = <BeatGroup>[];
  for (var h = 0; h < heads.length; h++) {
    final head = heads[h];
    if (head.level != level) continue;
    // Até o próximo título do mesmo nível ou mais alto.
    var end = lines.length;
    for (var k = h + 1; k < heads.length; k++) {
      if (heads[k].level <= level) {
        end = heads[k].line;
        break;
      }
    }
    final beats = <Beat>[];
    for (var i = head.line + 1; i < end; i++) {
      final m = _item.firstMatch(lines[i]);
      if (m == null) continue;
      beats.add(Beat(m[2]!, done: (m[1] ?? ' ').toLowerCase() == 'x'));
    }
    final n = _numbered.firstMatch(head.text.trim());
    final number = n == null ? null : int.tryParse(n[1]!);
    final rest = n == null ? '' : n[2]!.trim();
    out.add((
      title: number != null && rest.isNotEmpty ? rest : head.text.trim(),
      number: number,
      beats: beats,
    ));
  }
  return out;
}

/// Uma coluna do Roteiro: o capítulo, a parte dele e as batidas que passam
/// no filtro (os índices na lista do capítulo, para mover a batida certa).
typedef RoteiroColumn = ({BookNode chapter, BookNode? part, List<int> beats});

/// As colunas do Roteiro (D-112): uma por capítulo do manuscrito, na ordem
/// do livro, com a parte. Com [filter] (sem acento nem maiúscula) ou
/// [onlyPending] ("Por fazer"), só as batidas que passam; e as colunas que
/// ficam vazias somem (sem filtro, um capítulo sem batidas aparece, para
/// receber uma arrastada).
List<RoteiroColumn> roteiroColumns(
  Book book, {
  String filter = '',
  bool onlyPending = false,
}) {
  final q = _fold(filter.trim());
  final filtering = q.isNotEmpty || onlyPending;
  final out = <RoteiroColumn>[];
  void column(BookNode c, BookNode? part) {
    final shown = [
      for (var i = 0; i < c.beats.length; i++)
        if ((!onlyPending || !c.beats[i].done) &&
            (q.isEmpty || _fold(c.beats[i].text).contains(q)))
          i,
    ];
    if (filtering && shown.isEmpty) return;
    out.add((chapter: c, part: part, beats: shown));
  }

  for (final n in book.nodes) {
    if (n.isPart) {
      for (final c in n.children) {
        column(c, n);
      }
    } else {
      column(n, null);
    }
  }
  return out;
}

String _fold(String s) {
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    b.write(accentFold[ch] ?? ch);
  }
  return b.toString();
}
