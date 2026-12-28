// As contas de quem escreve (D-150), sem tela nem estado: um lugar no texto, a
// palavra debaixo do dedo, o que o teclado mudou, o que se cola e a pontuação
// do livro.
import 'package:flutter/services.dart' show TextEditingValue;
import 'package:flutter/widgets.dart' show StringCharacters, immutable;
import 'package:psito_quill_book/paragraphs.dart';

/// Um lugar no texto: o parágrafo e a letra.
@immutable
class Pos implements Comparable<Pos> {
  const Pos(this.para, this.offset);
  final int para, offset;

  @override
  int compareTo(Pos other) =>
      para != other.para ? para - other.para : offset - other.offset;
  bool operator <(Pos other) => compareTo(other) < 0;
  @override
  bool operator ==(Object other) =>
      other is Pos && other.para == para && other.offset == offset;
  @override
  int get hashCode => Object.hash(para, offset);
  @override
  String toString() => '$para:$offset';
}

/// O pedaço de [runs] entre [from] e [to].
List<ParaRun> cutRuns(List<ParaRun> runs, int from, int to) {
  final out = <ParaRun>[];
  var at = 0;
  for (final r in runs) {
    final a = (from - at).clamp(0, r.text.length);
    final z = (to - at).clamp(0, r.text.length);
    if (a < z) out.add(ParaRun.of(r.text.substring(a, z), r.flags));
    at += r.text.length;
  }
  return out;
}

final _word = RegExp(
  r"[\p{L}\p{N}\p{M}_]+(?:['’\-][\p{L}\p{N}\p{M}_]+)*",
  unicode: true,
);

/// De onde a onde vai a palavra em [offset], com o hífen de "disse-lhe"; fora
/// de uma, a de antes, ou a seguinte. Sem palavras, o texto todo.
(int, int) wordIn(String text, int offset) {
  Match? found;
  for (final m in _word.allMatches(text)) {
    if (m.start > offset && found != null) break;
    found = m;
    if (m.end >= offset) break;
  }
  return (found?.start ?? 0, found?.end ?? text.length);
}

/// O lugar uma letra inteira antes de [offset]: um emoji tem várias unidades.
int letterBefore(String text, int offset) =>
    offset - text.substring(0, offset).characters.last.length;
int letterAfter(String text, int offset) =>
    offset + text.substring(offset).characters.first.length;

/// Quantas letras iguais há no começo e no fim de [old] e do texto de [v]. O
/// que está depois do cursor não mudou, e é isso que desempata as letras e as
/// quebras repetidas.
(int, int) sameEnds(String old, TextEditingValue v) {
  final now = v.text, s = v.selection;
  final short = old.length < now.length ? old.length : now.length;
  final most = s.isValid && s.isCollapsed
      ? (now.length - s.baseOffset).clamp(0, short)
      : short;
  var z = 0;
  while (z < most && old[old.length - 1 - z] == now[now.length - 1 - z]) {
    z++;
  }
  var a = 0;
  while (a < short - z && old[a] == now[a]) {
    a++;
  }
  return (a, z);
}

/// Um texto de vários parágrafos vindo de fora (D-146): os fins de linha de
/// outros sistemas, as linhas em branco entre os parágrafos e os espaços das
/// pontas não são do livro. Um Enter sozinho não é um colar, e fica.
String tidyPaste(String text, {required bool atStart, required bool atEnd}) {
  var t = text.replaceAll(RegExp('\r\n?|[\u2028\u2029\v\f]'), '\n');
  if (t.trim().isEmpty || !t.trim().contains('\n') && !t.contains('\n\n')) {
    return t;
  }
  t = t
      .replaceAll(RegExp('[\u200b\ufeff]'), '')
      .replaceAll(RegExp(r'[^\S\n]*\n\s*'), '\n');
  if (atStart) t = t.trimLeft();
  if (atEnd) t = t.trimRight();
  return t;
}

final _opens = RegExp(r'[\s(\[{—–«“‘/]');

/// Acabaram de escrever a letra antes de [offset]: quantas letras para trás
/// trocar, e por quê. As aspas retas, os hífens e os três pontos viram os do
/// livro.
(int, String)? smartSwap(String text, int offset) {
  final i = offset - 1;
  if (i < 0) return null;
  String back(int n) => i - n < 0 ? '' : text[i - n];
  final open = i == 0 || _opens.hasMatch(back(1));
  return switch (text[i]) {
    '"' => (1, open ? '“' : '”'),
    "'" => (1, open ? '‘' : '’'),
    '-' when back(1) == '-' && back(2) != '-' => (2, '—'),
    // O hífen e o espaço no começo do parágrafo: uma fala.
    ' ' when i == 1 && back(1) == '-' => (2, '— '),
    '.' when back(1) == '.' && back(2) == '.' && back(3) != '.' => (3, '…'),
    _ => null,
  };
}
