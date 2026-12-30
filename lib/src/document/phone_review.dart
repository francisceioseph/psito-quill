// As sugestões que a pessoa decidiu no telefone, e os comentários que ela pôs lá
// (D-161). Quem decide no arquivo é o motor, num ao lado, e quem confere é ele
// também: o que se aceitou tem de dar o mesmo texto que aceitar tudo daria, o
// que se rejeitou, o mesmo que rejeitar tudo, e as outras sugestões continuam a
// esperar, iguais.
import 'dart:isolate';

import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/odt_zip.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_book/review.dart';

import '../ai/ai_pending.dart' show changesBeside;
import '../kit/lok/quill_macros.dart';
import 'chapter_swap.dart' show NotNow;
import 'engine_bench.dart';
import 'suggestions.dart';

/// Decide [wanted] no capítulo da bancada. O resultado fica no `last` dela, e
/// `lost` são as que não se pôde decidir; as que não esperam mais (o computador
/// já as decidiu) ficam caladas, a não ser que tragam um texto.
Future<({bool changed, List<ReviewChange> lost})> decideReviews(
  EngineBench bench,
  List<ReviewChange> wanted,
) async {
  final base = await bench.saved();
  if (base == null) throw const NotNow();
  final here = await _keysOf(base);
  if (here == null) throw const NotNow();
  final lost = <ReviewChange>[], todo = <ReviewChange>[];
  final once = <ReviewKey>{};
  for (final r in wanted) {
    if (!once.add(r.at)) continue;
    if (here.contains(r.at)) {
      todo.add(r);
    } else if (r.verdict == Verdict.edit ||
        here.any((k) => _one(k) == _one(r.at))) {
      // Uma igual a ela já foi decidida aqui, e não se sabe qual sobrou.
      lost.add(r);
    }
  }
  var at = base;
  final done = <ReviewKey>[];
  // Uma que falha não segura as outras: a metade dela se tenta de novo.
  Future<void> go(List<ReviewChange> some) async {
    if (some.isEmpty) return;
    final to = await _attempt(bench, at, some, done);
    if (to != null) {
      at = to;
      done.addAll([for (final r in some) r.at]);
    } else if (some.length == 1) {
      lost.add(some.single);
    } else {
      final half = some.length ~/ 2;
      await go(some.sublist(0, half));
      await go(some.sublist(half));
    }
  }

  await go([
    for (final r in todo)
      if (r.verdict != Verdict.edit) r,
  ]);
  // O texto que a pessoa pôs no lugar se confere um a um.
  for (final r in todo) {
    if (r.verdict == Verdict.edit) await go([r]);
  }
  bench.last = at;
  return (changed: done.isNotEmpty, lost: lost);
}

Future<String?> _attempt(
  EngineBench bench,
  String base,
  List<ReviewChange> some,
  List<ReviewKey> done,
) async {
  var at = base;
  final before = [...done];
  for (final yes in [true, false]) {
    final part = [
      for (final r in some)
        if ((r.verdict != Verdict.reject) == yes) r,
    ];
    if (part.isEmpty) continue;
    final plan = await _plan(at, part, before);
    if (plan == null) return null;
    final to = await bench.run(
      quillMacro('Revisar', [MacroOps(plan.ops)]),
      on: at,
    );
    if (to == null) return null;
    final all = yes ? EngineBench.acceptAll : EngineBench.rejectAll;
    final want = await bench.all(at, all);
    final got = want == null ? null : await bench.all(to, all);
    if (got == null ||
        !await _kept(
          at,
          to,
          want!,
          got,
          plan.gone,
          part.length == 1 && part.single.verdict == Verdict.edit
              ? (was: part.single.at.now, now: part.single.text)
              : null,
        )) {
      return null;
    }
    at = to;
    before.addAll([for (final r in part) r.at]);
  }
  return at;
}

Future<Set<ReviewKey>?> _keysOf(String path) => Isolate.run(() {
  final xml = readOdtContent(path);
  return xml == null ? null : {for (final s in suggestionsOn(xml)) s.key};
});

/// A chave sem a vez dela: a mesma para todas as iguais.
ReviewKey _one(ReviewKey k) => (
  kind: k.kind,
  author: k.author,
  date: k.date,
  was: k.was,
  now: k.now,
  nth: 1,
  of: 1,
);

/// A chave [k] depois de decididas as [done]: as iguais a ela que já foram não
/// contam mais.
ReviewKey keyAfter(ReviewKey k, Iterable<ReviewKey> done) {
  final same = done.where((d) => _one(d) == _one(k));
  return (
    kind: k.kind,
    author: k.author,
    date: k.date,
    was: k.was,
    now: k.now,
    nth: k.nth - same.where((d) => d.nth < k.nth).length,
    of: k.of - same.length,
  );
}

/// As linhas da macro `Revisar`, do maior número para o menor.
Future<({String ops, Set<int> gone})?> _plan(
  String path,
  List<ReviewChange> part,
  List<ReviewKey> done,
) => Isolate.run(() {
  final xml = readOdtContent(path);
  if (xml == null) return null;
  final all = {for (final s in suggestionsOn(xml)) s.key: s};
  final ops = <(int, String)>[];
  for (final r in part) {
    final s = all[keyAfter(r.at, done)];
    if (s == null || r.verdict == Verdict.edit && !s.editable) return null;
    for (final c in s.item.changes) {
      ops.add((
        c.index,
        switch (r.verdict) {
          Verdict.reject => 'R;${c.index}',
          Verdict.edit when c.kind == TrackedChangeKind.insert =>
            'E;${c.index};${basicHex(r.text)}',
          _ => 'A;${c.index}',
        },
      ));
    }
  }
  ops.sort((a, b) => b.$1 - a.$1);
  return (
    ops: [for (final o in ops) o.$2].join('|'),
    gone: {for (final o in ops) o.$1},
  );
});

/// [after] é [before] sem as alterações [gone], e tudo decidido de uma vez nos
/// dois ([want] e [got]) dá o mesmo texto. Com [edit], menos num parágrafo, em
/// que um texto está no lugar do outro.
Future<bool> _kept(
  String before,
  String after,
  String want,
  String got,
  Set<int> gone,
  ({String was, String now})? edit,
) => Isolate.run(() {
  final [x, y, a, b] = [
    for (final p in [before, after, want, got]) readOdtContent(p),
  ];
  if (x == null || y == null || a == null || b == null) return false;
  final had = keepsakes(a), has = keepsakes(b);
  if (has.comments != had.comments || !has.marks.containsAll(had.marks)) {
    return false;
  }
  if (_said(changesBeside(x, gone)) != _said(changesBeside(y))) return false;
  final m = withoutRemarks(a), n = withoutRemarks(b);
  return edit == null
      ? rejectsTo(m, n)
      : editedTo(m, n, edit.was.trim(), edit.now.trim());
});

String _said(List<String> changes) => changes.join('\u0000');

/// [got] é [want] com [now] no lugar de um [was], num parágrafo só.
bool editedTo(ParaDoc want, ParaDoc got, String was, String now) {
  if (want.paras.length != got.paras.length) return false;
  final differ = [
    for (final (i, p) in want.paras.indexed)
      if (p.text != got.paras[i].text ||
          p.locked && p.lockedKey != got.paras[i].lockedKey)
        i,
  ];
  if (differ.isEmpty) return was == now && rejectsTo(want, got);
  if (differ.length > 1) return false;
  final i = differ.single;
  ParaDoc less(ParaDoc d) => ParaDoc(
    [...d.paras]..removeAt(i),
    [...d.signatures]..removeAt(i),
    tracked: d.tracked,
  );
  final p = want.paras[i], g = got.paras[i];
  if (p.locked != g.locked || !p.locked && p.style != g.style) return false;
  // A lista das alterações traz os espaços juntos.
  String plain(String s) => s.replaceAll(RegExp(r'\s+'), ' ');
  final text = plain(p.text), out = plain(g.text), old = plain(was);
  if (old.isEmpty) return false;
  for (var k = text.indexOf(old); k >= 0; k = text.indexOf(old, k + 1)) {
    if (text.replaceRange(k, k + old.length, plain(now)) == out) {
      return rejectsTo(less(want), less(got));
    }
  }
  return false;
}

// -------------------------------------------------- os comentários novos --

/// Põe os comentários [wanted] em [on]. null: o motor não pôs, ou mudou mais do
/// que isso. `lost` são os que não acharam o lugar.
Future<({String? path, List<CommentChange> lost})> putComments(
  EngineBench bench,
  List<CommentChange> wanted, {
  required String on,
  required String author,
}) async {
  final (:ops, :lost) = await _places(on, wanted);
  if (ops.isEmpty) return (path: null, lost: lost);
  final to = await bench.run(
    quillMacro('Comentar', [MacroText(author), MacroOps(ops)]),
    on: on,
  );
  final put = [
    for (final c in wanted)
      if (!lost.contains(c)) c,
  ];
  return to != null && await _onlyPut(on, to, put)
      ? (path: to, lost: lost)
      : (path: null, lost: wanted);
}

Future<({String ops, List<CommentChange> lost})> _places(
  String path,
  List<CommentChange> wanted,
) => Isolate.run(() {
  final xml = readOdtContent(path);
  if (xml == null) return (ops: '', lost: wanted);
  final doc = PendingDoc.parse(xml);
  final lost = <CommentChange>[];
  final out = <(int, int, String)>[];
  for (final c in wanted) {
    final at = c.anchor == null ? null : placeOf(doc, c.anchor!);
    if (at == null) {
      lost.add(c);
      continue;
    }
    final (:para, :start, :length) = at;
    out.add((
      para,
      start,
      '$para;$start;$length;${basicHex(c.text)};'
          '${c.when.replaceAll(RegExp(r'\D'), '')}',
    ));
  }
  // De trás para a frente: um não muda o lugar do outro.
  out.sort((a, b) => a.$1 != b.$1 ? b.$1 - a.$1 : b.$2 - a.$2);
  return (ops: [for (final o in out) o.$3].join('|'), lost: lost);
});

/// Onde o comentário vai no motor; com o tamanho 0, no parágrafo inteiro. O
/// parágrafo pode ter andado, e o texto dele, mudado: vale o igual mais perto,
/// o que ainda tem o trecho, ou o mais parecido.
({int para, int start, int length})? placeOf(PendingDoc doc, CommentAnchor a) {
  final paras = doc.doc.paras;
  int? near(bool Function(String text) fits) {
    int? best;
    for (final (i, p) in paras.indexed) {
      if (p.text.trim().isEmpty ||
          (p.lockedKey?.startsWith('table:') ?? false) ||
          !fits(p.text)) {
        continue;
      }
      if (best == null || (i - a.para).abs() < (best - a.para).abs()) best = i;
    }
    return best;
  }

  final quote = a.quote.trim();
  final i =
      near((t) => t == a.text) ??
      (quote.length < 8 ? null : near((t) => t.contains(quote))) ??
      near((t) => alike(a.text, t) >= 0.5);
  if (i == null) return null;
  final whole = (para: doc.engineFrom(i), start: 0, length: 0);
  final text = paras[i].text;
  if (quote.isEmpty || paras[i].locked || quote == text.trim()) return whole;
  int? at;
  for (var k = text.indexOf(quote); k >= 0; k = text.indexOf(quote, k + 1)) {
    if (at == null || (k - a.offset).abs() < (at - a.offset).abs()) at = k;
  }
  return at == null
      ? whole
      : doc.across(i, text.substring(0, at).runes.length, quote.runes.length) ??
            whole;
}

/// Quanto das palavras de um texto está no outro, de 0 a 1.
double alike(String a, String b) {
  Map<String, int> bag(String s) {
    final out = <String, int>{};
    for (final w in RegExp(r'[\p{L}\p{N}]+', unicode: true).allMatches(s)) {
      final k = w[0]!.toLowerCase();
      out[k] = (out[k] ?? 0) + 1;
    }
    return out;
  }

  int size(Map<String, int> m) => m.values.fold(0, (n, x) => n + x);
  final x = bag(a), y = bag(b);
  if (x.isEmpty || y.isEmpty) return 0;
  var both = 0;
  x.forEach((w, n) {
    final m = y[w] ?? 0;
    both += n < m ? n : m;
  });
  return 2 * both / (size(x) + size(y));
}

Future<bool> _onlyPut(String before, String after, List<CommentChange> put) =>
    Isolate.run(() {
      final a = readOdtContent(before), b = readOdtContent(after);
      if (a == null || b == null) return false;
      final now = parseThreads(b);
      return now.length == parseThreads(a).length + put.length &&
          put.every((c) => now.any((t) => commentDone(t, c))) &&
          _said(changesBeside(a)) == _said(changesBeside(b)) &&
          rejectsTo(withoutRemarks(a), withoutRemarks(b));
    });
