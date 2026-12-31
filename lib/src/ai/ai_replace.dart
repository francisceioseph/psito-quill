// Trocar uma sugestão que ainda espera por outra, numa operação só (D-164), em
// contas puras. A IA fala do texto que ela lê, já com a sugestão antiga; o motor
// retira a antiga, e o pedido passa a falar do que ficou no lugar.
//
// 1. [clashesOf] acha as sugestões dela em que os pedidos caem.
// 2. O motor as retira, numa cópia.
// 3. [rebase] traduz os pedidos para essa cópia.
import 'package:psito_quill_book/review.dart';

import '../document/suggestions.dart';

/// As sugestões que saem: as marcas do motor, os parágrafos em que elas estão, e
/// o motivo dos que só existem por causa delas.
typedef Clashes = ({
  List<int> gone,
  Set<int> touched,
  Map<int, String> born,
  int count,
});

/// Lança [SuggestionRefused] se um pedido não se acha no texto, ou se cai sobre
/// uma alteração que não é de uma IA.
Clashes clashesOf(String xml, PendingDoc doc, List<Suggestion> wanted) {
  final all = changesOn(xml);
  final items = reviewItems([
    for (final (_, c) in all) c,
  ], parseReviewTexts(xml));
  final itemOf = <String, ReviewItemOf<ReviewMark>>{
    for (final item in items)
      for (final c in item.changes) all[c.index].$1: item,
  };
  final paras = doc.doc.paras;
  final hit = <ReviewItemOf<ReviewMark>>{};
  for (final (n, s) in wanted.indexed) {
    Never refuse(RefusedWhy why) =>
        throw SuggestionRefused(s.at, why, which: n + 1);
    if (s is SuggestInsert) continue;
    final i = s.at - 1;
    // Os outros defeitos do pedido, quem diz é o plano.
    if (i < 0 || i >= paras.length || paras[i].locked) continue;
    final ids = <String>{};
    if (s case SuggestEdit(:final was, :final now)) {
      if (was.isEmpty) continue;
      final text = aiMarkup(paras[i].runs), at = text.indexOf(was);
      if (at < 0) refuse(RefusedWhy.notFound);
      if (text.indexOf(was, at + 1) >= 0) refuse(RefusedWhy.ambiguous);
      final next = aiRuns(text.replaceFirst(was, now));
      for (final h in wordHunks(paras[i].runs, next)) {
        ids.addAll(doc.waitingIn(i, h.start, h.length));
      }
    } else {
      final was = switch (s) {
        SuggestDelete(:final was) ||
        SuggestMove(:final was) ||
        SuggestRestyle(:final was) => was,
        _ => '',
      };
      if (!aiMarkup(paras[i].runs).contains(was)) refuse(RefusedWhy.notFound);
      ids.addAll(doc.waitingIn(i));
    }
    for (final id in ids) {
      final item = itemOf[id];
      if (item == null || !isAiAuthor(item.author)) refuse(RefusedWhy.pending);
      // O texto movido volta para outro lugar: aí são dois passos.
      if (item.kind == ReviewKind.move) refuse(RefusedWhy.replacing);
      hit.add(item);
    }
  }
  final touched = <int>{}, born = <int, String>{};
  final byId = {
    for (final item in hit)
      for (final c in item.changes) all[c.index].$1: item,
  };
  for (var i = 0; i < paras.length; i++) {
    final here = {for (final id in doc.waitingIn(i)) ?byId[id]};
    if (here.isEmpty) continue;
    touched.add(i);
    if (doc.allWaits(i) && here.first.kind == ReviewKind.insert) {
      final item = here.first;
      born[i] = [
        if (item.lot.isNotEmpty) '[${item.lot}]',
        if (item.comment.isNotEmpty) item.comment,
      ].join(' ');
    }
  }
  return (
    // De trás para a frente: um não muda o número do outro.
    gone: [
      for (final item in hit) ...[for (final c in item.changes) c.index],
    ]..sort((a, b) => b - a),
    touched: touched,
    born: born,
    count: hit.length,
  );
}

/// Os [wanted], que falam de [old], como pedidos sobre [now], a cópia já sem as
/// [clashes]. O [from] diz de qual pedido veio cada um (0: de nenhum).
({List<Suggestion> wanted, List<int> from}) rebase(
  PendingDoc old,
  PendingDoc now,
  Clashes clashes,
  List<Suggestion> wanted,
) {
  final a = old.doc.paras, b = now.doc.paras;
  Never lost(int n) => throw SuggestionRefused(
    n > 0 ? wanted[n - 1].at : wanted.first.at,
    RefusedWhy.replacing,
    which: n > 0 ? n : 1,
  );
  // Onde cada parágrafo ficou; null: saiu com a sugestão dele.
  final to = <int?>[];
  var next = 0;
  for (var i = 0; i < a.length; i++) {
    if (clashes.born.containsKey(i)) {
      to.add(null);
      continue;
    }
    if (next >= b.length ||
        (!clashes.touched.contains(i) &&
            (a[i].style != b[next].style ||
                aiMarkup(a[i].runs) != aiMarkup(b[next].runs)))) {
      lost(0);
    }
    to.add(next++);
  }
  if (next != b.length) lost(0);
  int above(int i) {
    for (var k = i; k >= 0; k--) {
      if (to[k] case final at?) return at + 1;
    }
    return 0;
  }

  final first = <(Suggestion, int)>[], rest = <(Suggestion, int)>[];
  // Os que entram de novo, pelo lugar deles no texto que a IA leu.
  final fresh = <(int, SuggestInsert, int)>[];
  final byPara = <int, List<int>>{};
  for (final (n, s) in wanted.indexed) {
    final i = s.at - 1;
    if (s is SuggestInsert) {
      if (i >= a.length) lost(n + 1);
      fresh.add((
        i,
        SuggestInsert(i < 0 ? 0 : above(i), s.text, s.style, why: s.why),
        n + 1,
      ));
    } else {
      if (i < 0 || i >= a.length) lost(n + 1);
      (byPara[i] ??= []).add(n);
    }
  }
  for (final i in clashes.born.keys) {
    byPara.putIfAbsent(i, () => const []);
  }
  for (final MapEntry(key: i, value: asked) in byPara.entries) {
    final at = to[i];
    if (at == null) {
      // Saiu inteiro: entra de novo, com o que se pediu dele.
      var text = aiMarkup(a[i].runs), style = a[i].style;
      final whys = <String>[];
      var out = false;
      for (final n in asked) {
        final s = wanted[n];
        whys.add(s.why);
        switch (s) {
          case SuggestEdit(:final was, :final now):
            if (!text.contains(was)) lost(n + 1);
            text = text.replaceFirst(was, now);
          case SuggestRestyle(style: final other):
            style = other;
          case SuggestDelete():
            out = true;
          default:
            lost(n + 1);
        }
      }
      if (out || text.trim().isEmpty) continue;
      fresh.add((
        i,
        SuggestInsert(
          above(i),
          text,
          style,
          why: asked.isEmpty ? clashes.born[i]! : joinedWhys(whys),
        ),
        asked.isEmpty ? 0 : asked.first + 1,
      ));
      continue;
    }
    final base = aiMarkup(b[at].runs), read = aiMarkup(a[i].runs);
    final moved = base != read;
    var text = read;
    final mixed = <int>[];
    for (final n in asked) {
      final s = wanted[n];
      final out = switch (s) {
        SuggestEdit(:final was, :final now) => () {
          // Longe do que saiu, vale como veio, com o motivo dele.
          final free =
              !moved ||
              (was.isNotEmpty &&
                  base.split(was).length == 2 &&
                  _clear(old, i, read, was, now));
          if (free) return SuggestEdit(at + 1, was, now, why: s.why);
          if (!text.contains(was)) lost(n + 1);
          text = text.replaceFirst(was, now);
          mixed.add(n);
          return null;
        }(),
        SuggestDelete() => SuggestDelete(at + 1, base, why: s.why),
        SuggestRestyle(:final style) =>
          b[at].style == style
              ? null
              : SuggestRestyle(at + 1, base, style, why: s.why),
        SuggestMove(to: final last, :final after) => () {
          final end = last - 1 < a.length ? to[last - 1] : null;
          if (end == null || after > a.length) lost(n + 1);
          return SuggestMove(
            at + 1,
            end + 1,
            after < 1 ? 0 : above(after - 1),
            base,
            why: s.why,
          );
        }(),
        SuggestInsert() => null,
      };
      if (out != null) rest.add((out, n + 1));
    }
    if (mixed.isNotEmpty && text != base) {
      // Os outros do mesmo parágrafo se acham no texto que este deixa.
      first.add((
        SuggestEdit(
          at + 1,
          base,
          text,
          why: joinedWhys([for (final n in mixed) wanted[n].why]),
        ),
        mixed.first + 1,
      ));
    }
  }
  fresh.sort((x, y) => x.$1 != y.$1 ? x.$1 - y.$1 : x.$3 - y.$3);
  final out = [...first, ...rest, for (final (_, s, n) in fresh) (s, n)];
  return (
    wanted: [for (final (s, _) in out) s],
    from: [for (final (_, n) in out) n],
  );
}

/// Trocar [was] por [now] no parágrafo [i] não encosta em nada que espera.
bool _clear(PendingDoc doc, int i, String read, String was, String now) =>
    wordHunks(
      doc.doc.paras[i].runs,
      aiRuns(read.replaceFirst(was, now)),
    ).every((h) => doc.waitingIn(i, h.start, h.length).isEmpty);
