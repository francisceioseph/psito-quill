// O que ainda espera a pessoa num capítulo (D-159): as sugestões da IA e os
// comentários, lidos do documento, e não da memória, para valerem também
// depois de reabrir o Quill. Puro: quem retira é o `AiWriter`.
import 'dart:convert';

import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/review.dart';

import '../document/suggestions.dart';

/// Uma sugestão que espera, como a Revisão a mostra. O [id] sai do texto dela:
/// não muda quando as outras mudam.
typedef Waiting = ({String id, int? paragraph, ReviewItemOf<ReviewMark> item});

/// Um nome curto para [text] (FNV-1a), em hexadecimal.
String _short(String text) {
  var h = 0x811c9dc5;
  for (final b in utf8.encode(text)) {
    h = ((h ^ b) * 0x01000193) & 0xffffffff;
  }
  return h.toRadixString(16).padLeft(8, '0').substring(0, 6);
}

/// Dois iguais ganham um número.
class _Ids {
  final _seen = <String, int>{};
  String of(String text) {
    final id = _short(text.replaceAll(RegExp(r'\s+'), ' '));
    final n = _seen[id] = (_seen[id] ?? 0) + 1;
    return n == 1 ? id : '$id-$n';
  }
}

/// As sugestões das IAs que ainda esperam em [xml].
List<Waiting> waitingOn(String xml) {
  if (!xml.contains('<text:changed-region')) return const [];
  final all = changesOn(xml);
  final items = reviewItems([
    for (final (_, c) in all) c,
  ], parseReviewTexts(xml));
  final where = PendingDoc.parse(xml).where;
  final ids = _Ids();
  return [
    for (final item in items)
      if (isAiAuthor(item.author))
        (
          id: ids.of('${item.removed}|${item.added}|${item.date}'),
          paragraph: switch (where[all[item.id].$1]) {
            final at? => at + 1,
            _ => null,
          },
          item: item,
        ),
  ];
}

/// Uma conversa de um capítulo. [paragraph] é null num trecho apagado.
typedef Talk = ({String id, int? paragraph, BookThread thread});

List<Talk> talksOn(String source) {
  final xml = hideDeleted(source);
  final ids = _Ids();
  return [
    for (final t in parseThreads(xml))
      (
        id: ids.of(
          '${t.root.key.author}|${t.root.key.date}|${t.root.key.text}',
        ),
        paragraph: t.para < 0 ? null : t.para + 1,
        thread: t,
      ),
  ];
}

/// O que sobra igual depois de retirar: o tipo, o autor e o texto de cada
/// alteração, sem as [gone].
List<String> changesBeside(String xml, [Set<int> gone = const {}]) {
  final texts = parseReviewTexts(xml);
  return [
    for (final (i, (_, c)) in changesOn(xml).indexed)
      if (!gone.contains(i))
        '${c.kind.name}|${c.author}|${c.comment}|'
            '${i < texts.length ? '${texts[i].text}|${texts[i].tail}' : ''}',
  ]..sort();
}

// --------------------------------------------------------- só o que mudou --

/// O trecho de [was] e o de [now] que mudam, com um pouco do que há em volta.
(String, String) changedPart(String was, String now, {int around = 24}) {
  var a = 0;
  final most = was.length < now.length ? was.length : now.length;
  while (a < most && was[a] == now[a]) {
    a++;
  }
  var b = 0;
  while (b < most - a && was[was.length - 1 - b] == now[now.length - 1 - b]) {
    b++;
  }
  bool word(String s, int i) =>
      i >= 0 && i < s.length && !RegExp(r'\s').hasMatch(s[i]);
  // Palavras inteiras, e não meias.
  var from = a - around;
  if (from <= 0) {
    from = 0;
  } else {
    while (from > 0 && word(was, from - 1)) {
      from--;
    }
  }
  String cut(String s) {
    var to = s.length - b + around;
    if (to >= s.length) {
      to = s.length;
    } else {
      while (word(s, to)) {
        to++;
      }
    }
    return '${from > 0 ? '…' : ''}${s.substring(from, to)}'
        '${to < s.length ? '…' : ''}';
  }

  return (cut(was), cut(now));
}

// ------------------------------------------------------ a fala e a narração --

final _dash = RegExp(r'(?:^|(?<=\s))(?:[—–]|-(?=\s))');

/// Onde [text] é fala: só num parágrafo que começa com travessão, e cada um dos
/// seguintes a alterna com o inciso do narrador. É uma regra, e erra num
/// parágrafo mal pontuado.
List<(int, int)> speechIn(String text) {
  final dashes = [for (final m in _dash.allMatches(text)) m.start];
  if (dashes.isEmpty || text.substring(0, dashes.first).trim().isNotEmpty) {
    return const [];
  }
  return [
    for (var i = 0; i < dashes.length; i += 2)
      (dashes[i], i + 1 < dashes.length ? dashes[i + 1] : text.length),
  ];
}
