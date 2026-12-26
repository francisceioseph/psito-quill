// A busca no livro inteiro (D-140), num isolate que vive enquanto a tela da
// busca está aberta: lê cada documento uma vez, guarda só o texto dos
// parágrafos e responde a cada letra digitada. O que se escreveu aqui vale no
// lugar da cópia.
import 'dart:async';
import 'dart:isolate';

import 'package:psito_quill_book/accents.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/paragraphs.dart';

import 'library.dart';

enum FindWhere { title, synopsis, beat, text }

/// Um documento do livro para buscar. [paras]: o texto daqui; sem ele, lê-se
/// [path].
typedef FindDoc = ({
  String id,
  String title,
  String? path,
  List<String>? paras,
  String synopsis,
  List<String> beats,
});

/// Um achado: o documento [doc], o parágrafo [para] (na busca pelo texto) e o
/// trecho [text], com a palavra de [start] a [end].
typedef FindHit = ({
  int doc,
  FindWhere where,
  int para,
  String text,
  int start,
  int end,
});

typedef FindResult = ({String query, List<FindHit> hits, int total});

/// Quantos achados voltam; os outros só se contam.
const maxHits = 200;

/// Sem acento e em minúsculas, uma letra por letra: o lugar do achado é o
/// mesmo no texto original.
String foldText(String s) {
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final c = s[i], low = c.toLowerCase();
    final one = low.length == 1 ? low : c;
    out.write(accentFold[one] ?? one);
  }
  return out.toString();
}

/// O pedaço de [text] em volta do achado, em palavras inteiras.
({String text, int start, int end}) snippetOf(String text, int at, int length) {
  const before = 32, after = 90;
  var from = at - before, to = at + length + after;
  if (from <= 0) {
    from = 0;
  } else {
    final space = text.indexOf(' ', from);
    from = space < 0 || space >= at ? from : space + 1;
  }
  if (to >= text.length) {
    to = text.length;
  } else {
    final space = text.lastIndexOf(' ', to);
    to = space <= at + length ? to : space;
  }
  final head = from > 0 ? '…' : '', tail = to < text.length ? '…' : '';
  return (
    text: '$head${text.substring(from, to)}$tail',
    start: at - from + head.length,
    end: at - from + head.length + length,
  );
}

/// Procura [query] em [docs], já lidos em [texts].
FindResult findIn(List<FindDoc> docs, List<List<String>> texts, String query) {
  final want = foldText(query.trim());
  final hits = <FindHit>[];
  var total = 0;
  void look(int doc, FindWhere where, int para, String text) {
    final folded = foldText(text);
    for (
      var at = folded.indexOf(want);
      at >= 0;
      at = folded.indexOf(want, at + want.length)
    ) {
      total++;
      if (hits.length < maxHits) {
        final s = snippetOf(text, at, want.length);
        hits.add((
          doc: doc,
          where: where,
          para: para,
          text: s.text,
          start: s.start,
          end: s.end,
        ));
      }
      // O título e a ficha contam uma vez.
      if (where != FindWhere.text) return;
    }
  }

  if (want.isNotEmpty) {
    for (final (i, d) in docs.indexed) {
      look(i, FindWhere.title, 0, d.title);
      look(i, FindWhere.synopsis, 0, d.synopsis);
      for (final b in d.beats) {
        look(i, FindWhere.beat, 0, b);
      }
      for (final (p, text) in texts[i].indexed) {
        look(i, FindWhere.text, p, text);
      }
    }
  }
  return (query: query, hits: hits, total: total);
}

/// Os documentos de [book] na ordem em que se leem: o manuscrito, os
/// rascunhos, a referência e as notas, com os nascidos aqui.
List<FindDoc> findDocs(Library library, String dir, Book book) {
  final folder = nameOf(dir), pending = library.pending;
  List<String>? here(String id) =>
      pending.textOf(folder, id)?.paras.map((p) => p.text).toList();
  String? pathOf(String? file) =>
      file == null || file.startsWith('/') || file.contains('..')
      ? null
      : '$dir/$file';
  FindDoc node(BookNode n) {
    final plan = pending.planOf(folder, n);
    return (
      id: n.id,
      title: n.title,
      path: pathOf(n.file),
      paras: here(n.id),
      synopsis: plan.synopsis,
      beats: [
        for (final b in plan.beats)
          b.text.replaceAll('[[', '').replaceAll(']]', ''),
      ],
    );
  }

  FindDoc loose(String id, String title, String? file) => (
    id: id,
    title: title,
    path: pathOf(file),
    paras: here(id),
    synopsis: '',
    beats: const [],
  );
  return [
    for (final c in book.chapters) node(c),
    for (final d in pending.draftsOf(folder))
      if (book.findAny(d.id) == null) loose(d.id, d.title, null),
    for (final d in book.drafts) node(d),
    for (final r in book.references) node(r),
    for (final n in pending.notesOf(folder))
      if (!book.notes.any((x) => x.id == n.id)) loose(n.id, n.name, null),
    for (final n in book.notes) loose(n.id, n.name, n.file),
  ];
}

class BookFinder {
  BookFinder(this.docs) {
    _answers.listen((m) {
      if (m is SendPort) {
        if (_closed) return m.send(null);
        _ask = m;
        _next();
      } else {
        final done = _busy;
        _busy = null;
        done?.complete(m as FindResult);
        _next();
      }
    });
    unawaited(
      Isolate.spawn(_serve, (docs, _answers.sendPort)).then<void>(
        (i) => _isolate = i,
        // Sem memória para outro isolate: a busca não responde, e o app segue.
        onError: (Object _) {},
      ),
    );
  }

  final List<FindDoc> docs;
  final _answers = ReceivePort();
  Isolate? _isolate;
  SendPort? _ask;
  Completer<FindResult>? _busy;
  (String, Completer<FindResult?>)? _wanted;
  bool _closed = false;

  /// Procura [query]. A última pergunta vale: a que ela atropela volta null.
  Future<FindResult?> find(String query) {
    _wanted?.$2.complete(null);
    final c = Completer<FindResult?>();
    _wanted = (query, c);
    _next();
    return c.future;
  }

  void _next() {
    final w = _wanted, ask = _ask;
    if (w == null || ask == null || _busy != null || _closed) return;
    _wanted = null;
    final b = _busy = Completer();
    ask.send(w.$1);
    unawaited(b.future.then(w.$2.complete));
  }

  void close() {
    _closed = true;
    _wanted?.$2.complete(null);
    _wanted = null;
    _answers.close();
    _isolate?.kill(priority: Isolate.immediate);
  }

  static void _serve((List<FindDoc>, SendPort) start) {
    final (docs, out) = start;
    final texts = [
      for (final d in docs)
        d.paras ??
            [
              if (d.path != null)
                for (final p
                    in readParagraphs(d.path!)?.paras ?? const <Para>[])
                  p.text,
            ],
    ];
    final asked = ReceivePort();
    asked.listen((q) {
      if (q is! String) return asked.close();
      out.send(findIn(docs, texts, q));
    });
    out.send(asked.sendPort);
  }
}
