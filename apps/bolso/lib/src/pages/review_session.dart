// A Revisão de um capítulo no telefone (D-161): os comentários e as sugestões
// numa fila só, na ordem do texto, qual está aberta, e o desfazer da última
// decisão. O que se decide mora no diário (`pending.dart`); aqui, só a vez.
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:psito_quill_book/chapter_text.dart';
import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/odt_zip.dart';
import 'package:psito_quill_book/review.dart';
import 'package:psito_quill_book/review_view.dart';

import '../pending.dart';
import 'page_item.dart';
import 'page_text.dart';

/// Uma coisa por rever. O [item] é o parágrafo dela; null se não tem um.
sealed class ReviewEntry {
  const ReviewEntry(this.item, this.offset);
  final PageItem? item;
  final int offset;

  /// Quem ela é na cópia do livro.
  Object get id;
}

class SuggestionEntry extends ReviewEntry {
  const SuggestionEntry(super.item, super.offset, this.suggestion);
  final BookSuggestion suggestion;
  @override
  ReviewKey get id => suggestion.key;
}

class TalkEntry extends ReviewEntry {
  const TalkEntry(super.item, super.offset, this.thread);

  /// A conversa com o que se fez aqui.
  final BookThread thread;
  @override
  CommentKey get id => thread.origin;
}

typedef _Decided = ({List<ReviewChange> reviews, List<CommentChange> comments});

class ReviewSession extends ChangeNotifier {
  ReviewSession(this.pending, this.folder, this.doc);
  final Pending pending;
  final String folder, doc;

  List<BookSuggestion> _suggestions = const [];
  List<BookThread> _threads = const [];
  Map<String, TrackedChangeKind> _kinds = const {};
  Map<String, ReviewKind> _looks = const {};
  Map<String, int> _paraOf = const {};
  List<PageItem> _items = const [];

  /// O parágrafo de cada conversa: ele muda de lugar ao se escrever.
  final _itemOf = <CommentKey, PageItem>{};

  /// O que se leu de novo do arquivo.
  void put(PageText read, List<PageItem> items) {
    _suggestions = read.suggestions;
    _paraOf = read.changesAt;
    _threads = read.threads;
    _items = items;
    _kinds = {
      for (final s in _suggestions)
        for (final (i, c) in s.item.changes.indexed) s.ids[i]: c.kind,
    };
    _looks = {
      for (final s in _suggestions)
        for (final id in s.ids) id: s.item.kind,
    };
    _itemOf
      ..clear()
      ..addEntries([
        for (final t in _threads)
          if (t.para >= 0 && t.para < items.length)
            MapEntry(t.origin, items[t.para]),
      ]);
    undo = null;
    refresh();
    if (_at != null && current == null) _at = null;
  }

  // -------------------------------------------------------------- a fila --

  /// O que espera, na ordem do texto, e as conversas já resolvidas.
  List<ReviewEntry> left = const [];
  List<TalkEntry> resolved = const [];

  Iterable<SuggestionEntry> get suggestions =>
      left.whereType<SuggestionEntry>();
  Iterable<TalkEntry> get talks => left.whereType<TalkEntry>();
  bool get isEmpty => left.isEmpty && resolved.isEmpty;

  /// As conversas abertas do parágrafo [x].
  List<BookThread> talksIn(PageItem x) => [
    for (final t in talks)
      if (identical(t.item, x)) t.thread,
  ];

  /// Refaz a fila com o que está no diário.
  void refresh() {
    final done = pending.verdictsOf(folder, doc);
    final place = {for (final (i, x) in _items.indexed) x: i};
    final open = <ReviewEntry>[], closed = <TalkEntry>[];
    for (final s in _suggestions) {
      if (done.containsKey(s.key)) continue;
      final (item, offset) = _placeOf(s);
      open.add(SuggestionEntry(item, offset, s));
    }
    for (final t in pending.commentsOver(folder, doc, _threads)) {
      final e = TalkEntry(_itemOf[t.origin] ?? _spotOf(t), t.offset, t);
      t.resolved ? closed.add(e) : open.add(e);
    }
    int compare(ReviewEntry a, ReviewEntry b) {
      // Sem lugar no texto, no fim.
      final x = place[a.item] ?? _items.length;
      final y = place[b.item] ?? _items.length;
      return x != y ? x - y : a.offset - b.offset;
    }

    // Com a ordem de antes entre duas no mesmo lugar.
    List<T> sorted<T extends ReviewEntry>(List<T> all) {
      final at = {for (final (i, e) in all.indexed) e: i};
      return all..sort((a, b) {
        final c = compare(a, b);
        return c != 0 ? c : at[a]! - at[b]!;
      });
    }

    left = sorted(open);
    resolved = sorted(closed);
  }

  (PageItem?, int) _placeOf(BookSuggestion s) {
    PageItem? first;
    for (final id in s.ids) {
      final p = _paraOf[id];
      if (p == null || p < 0 || p >= _items.length) continue;
      final x = _items[p];
      first ??= x;
      var at = 0;
      for (final b in x.raw) {
        for (final r in b.runs) {
          if (r.changes.contains(id)) return (x, at);
          if (!r.gone) at += r.text.length;
        }
      }
    }
    return (first, 0);
  }

  /// O parágrafo de um comentário nascido aqui: o mais perto que tem o trecho.
  PageItem? _spotOf(BookThread t) {
    if (t.para < 0 || _items.isEmpty) return null;
    PageItem? best;
    var far = _items.length + 1;
    for (final (i, x) in _items.indexed) {
      final d = (i - t.para).abs();
      if (d < far && (t.root.quote.isEmpty || x.kept.contains(t.root.quote))) {
        (best, far) = (x, d);
      }
    }
    return best ?? _items[t.para.clamp(0, _items.length - 1)];
  }

  // --------------------------------------------------------------- a vez --

  Object? _at;

  /// O que está no cartão, também uma conversa resolvida.
  ReviewEntry? get current => _at == null
      ? null
      : [...left, ...resolved].where((e) => e.id == _at).firstOrNull;

  /// O fim da fila: o cartão com o resumo.
  bool finished = false;
  bool get isOpen => finished || current != null;

  /// Sem as marcas: o texto como fica.
  bool get clean => _clean;
  bool _clean = false;
  set clean(bool v) {
    if (v == _clean) return;
    _clean = v;
    notifyListeners();
  }

  void open(ReviewEntry e) {
    _at = e.id;
    finished = false;
    undo = null;
    notifyListeners();
  }

  /// A aberta agora é [id]: um comentário daqui mudou de texto.
  void follow(Object id) {
    refresh();
    _at = id;
    notifyListeners();
  }

  void close() {
    if (!isOpen && undo == null) return;
    _at = null;
    finished = false;
    undo = null;
    notifyListeners();
  }

  void finish() {
    _at = null;
    finished = true;
    notifyListeners();
  }

  // ---------------------------------------------------------- as decisões --

  /// A última decisão, enquanto dá para voltar atrás.
  ({String say, _Decided was, _Decided then, Object? at})? undo;

  /// Faz [act] e passa à próxima; [say] é o que aconteceu.
  void decide(String say, VoidCallback act) {
    final was = pending.decidedNow(folder), at = _at;
    final i = left.indexWhere((e) => e.id == at);
    act();
    refresh();
    undo = (say: say, was: was, then: pending.decidedNow(folder), at: at);
    if (left.isEmpty) return finish();
    // A de antes saiu: a próxima está no lugar dela.
    final still = left.any((e) => e.id == at);
    if (!still) _at = left[i < 0 || i >= left.length ? 0 : i].id;
    finished = false;
    notifyListeners();
  }

  void verdict(
    Iterable<SuggestionEntry> all,
    Verdict v,
    String say, {
    String text = '',
  }) => decide(
    say,
    () => pending.putVerdict(
      folder,
      doc,
      [for (final e in all) e.id],
      v,
      text: text,
    ),
  );

  /// false: a decisão já foi para o computador.
  bool undoLast() {
    final u = undo;
    if (u == null) return true;
    undo = null;
    final ok = pending.undoTo(folder, u.was, u.then);
    refresh();
    if (ok) {
      _at = u.at;
      finished = false;
    }
    notifyListeners();
    return ok;
  }

  /// Quantas se aceitaram, se rejeitaram, e quantos comentários se resolveram e
  /// se apagaram, e o computador ainda não tem.
  ({int yes, int no, int resolved, int removed}) get sum {
    final all = pending.verdictsOf(folder, doc).values;
    final no = all.where((r) => r.verdict == Verdict.reject).length;
    final talks = pending.commentsIn(folder, doc);
    int n(CommentAction a) => talks.where((c) => c.action == a).length;
    return (
      yes: all.length - no,
      no: no,
      resolved: n(CommentAction.resolve),
      removed: n(CommentAction.remove),
    );
  }

  // -------------------------------------------------------------- o texto --

  /// Os blocos que o parágrafo [x] mostra agora.
  List<TextBlock> blocksOf(PageItem x) => _kinds.isEmpty
      ? x.raw
      : reviewedBlocks(x.raw, _decided, _kinds, marks: !clean);

  Decided get _decided {
    final done = pending.verdictsOf(folder, doc);
    return {
      for (final s in _suggestions)
        if (done[s.key] case final r?)
          for (final id in s.ids) id: (verdict: r.verdict, text: r.text),
    };
  }

  /// O que a marca [id] é para a pessoa.
  ReviewKind? kindOf(String id) => _looks[id];

  bool isCurrent(TextRun r) {
    final e = current;
    return e is SuggestionEntry && r.changes.any(e.suggestion.ids.contains);
  }

  SuggestionEntry? entryOf(TextRun r) => suggestions
      .where((e) => r.changes.any(e.suggestion.ids.contains))
      .firstOrNull;
}

/// O próximo capítulo com algo por rever, entre os [files] (os índices contam),
/// e quanto há nele. [seen] são as chaves já decididas de cada um.
Future<(int, int)?> nextToReview(
  List<String> files,
  List<Set<ReviewKey>> seen,
  List<Set<CommentKey>> closed,
) => Isolate.run(() {
  for (final (i, path) in files.indexed) {
    final String? xml;
    try {
      xml = readOdtContent(path);
    } on FileSystemException {
      continue;
    }
    if (xml == null) continue;
    final n =
        suggestionsOn(xml).where((s) => !seen[i].contains(s.key)).length +
        parseThreads(xml)
            .where((t) => !t.resolved && !closed[i].contains(t.origin))
            .length;
    if (n > 0) return (i, n);
  }
  return null;
});
