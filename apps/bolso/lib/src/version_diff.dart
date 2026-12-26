// O que muda entre o texto de agora e uma versão guardada (D-142): parágrafo a
// parágrafo e, num parágrafo mexido, palavra a palavra. Puro.
import 'dart:typed_data';

import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/paragraphs.dart';

/// Nos dois, só na versão guardada, ou só no texto de agora.
enum DiffKind { same, version, now }

typedef DiffPiece = ({DiffKind kind, String text});

/// Um parágrafo; igual nos dois se tudo nele é [DiffKind.same].
typedef DiffPara = List<DiffPiece>;

bool isSame(DiffPara p) => p.every((x) => x.kind == DiffKind.same);

/// A versão [old] comparada com [now], na ordem do texto.
List<DiffPara> diffVersion(List<Para> now, List<Para> old) {
  final map = alignParas(old, now), out = <DiffPara>[];
  void only(DiffKind kind, List<Para> all, int from, int to) {
    for (final p in all.getRange(from, to)) {
      if (p.text.trim().isNotEmpty) out.add([(kind: kind, text: p.text)]);
    }
  }

  // Um trecho mexido: cada parágrafo da versão com o primeiro de agora que se
  // parece com ele.
  void changed(int oldTo, int nowTo, int oldAt, int nowAt) {
    var o = oldAt, n = nowAt;
    for (var i = oldAt; i < oldTo; i++) {
      for (var k = n; k < nowTo && k < n + 50; k++) {
        if (!_alike(old[i].text, now[k].text)) continue;
        only(DiffKind.now, now, n, k);
        only(DiffKind.version, old, o, i);
        out.add(diffWords(now[k].text, old[i].text));
        o = i + 1;
        n = k + 1;
        break;
      }
    }
    only(DiffKind.now, now, n, nowTo);
    only(DiffKind.version, old, o, oldTo);
  }

  var o = 0, n = 0;
  for (var i = 0; i < old.length; i++) {
    if (map[i] < 0) continue;
    changed(i, map[i], o, n);
    o = i + 1;
    n = map[i] + 1;
    if (old[i].text.trim().isNotEmpty || now[map[i]].text.trim().isNotEmpty) {
      out.add(diffWords(now[map[i]].text, old[i].text));
    }
  }
  changed(old.length, now.length, o, n);
  return out;
}

/// Metade das palavras em comum.
bool _alike(String a, String b) {
  final x = a.split(' '), y = b.split(' ');
  if (a.trim().isEmpty || b.trim().isEmpty) return false;
  final left = <String, int>{};
  for (final w in x) {
    left[w] = (left[w] ?? 0) + 1;
  }
  var both = 0;
  for (final w in y) {
    final n = left[w] ?? 0;
    if (n == 0) continue;
    left[w] = n - 1;
    both++;
  }
  return both * 2 >= (x.length > y.length ? x.length : y.length);
}

/// Uma palavra com o espaço de depois: um trecho trocado sai inteiro.
final _word = RegExp(r'^\s+|\S+\s*');

/// Mais que isto, o parágrafo inteiro conta como trocado.
const _maxTable = 1000000;

bool _same(String a, String b) => a.trimRight() == b.trimRight();

DiffPara diffWords(String now, String old) {
  if (now == old) return [(kind: DiffKind.same, text: old)];
  final a = [for (final m in _word.allMatches(now)) m[0]!];
  final b = [for (final m in _word.allMatches(old)) m[0]!];
  final whole = [
    if (now.isNotEmpty) (kind: DiffKind.now, text: now),
    if (old.isNotEmpty) (kind: DiffKind.version, text: old),
  ];
  final w = b.length + 1;
  if ((a.length + 1) * w > _maxTable) return whole;
  final t = Int32List((a.length + 1) * w);
  for (var i = a.length - 1; i >= 0; i--) {
    for (var j = b.length - 1; j >= 0; j--) {
      final down = t[(i + 1) * w + j], right = t[i * w + j + 1];
      t[i * w + j] = _same(a[i], b[j])
          ? t[(i + 1) * w + j + 1] + 1
          : (down > right ? down : right);
    }
  }
  final out = <DiffPiece>[];
  // Num trecho trocado, primeiro o que sai e depois o que volta.
  final gone = StringBuffer(), back = StringBuffer(), both = StringBuffer();
  void changed() {
    if (gone.isNotEmpty) out.add((kind: DiffKind.now, text: '$gone'));
    if (back.isNotEmpty) out.add((kind: DiffKind.version, text: '$back'));
    gone.clear();
    back.clear();
  }

  void same() {
    if (both.isNotEmpty) out.add((kind: DiffKind.same, text: '$both'));
    both.clear();
  }

  var words = 0, i = 0, j = 0;
  while (i < a.length || j < b.length) {
    if (i < a.length && j < b.length && _same(a[i], b[j])) {
      changed();
      both.write(b[j]);
      words++;
      i++;
      j++;
    } else {
      same();
      if (j == b.length ||
          (i < a.length && t[(i + 1) * w + j] >= t[i * w + j + 1])) {
        gone.write(a[i++]);
      } else {
        back.write(b[j++]);
      }
    }
  }
  changed();
  same();
  // Quase nada em comum: um misto dos dois não se lê.
  final most = a.length > b.length ? a.length : b.length;
  return words * 3 < most ? whole : out;
}
