// As mudanças que a IA sugere num capítulo (D-157), em contas puras: o que o
// parágrafo tem, o que ela quer, e as marcas que a macro `Sugerir` põe na
// Revisão. Só as palavras que mudaram entram, para a pessoa aceitar uma a uma.
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/paragraphs.dart';

import '../kit/lok/quill_macros.dart' show basicHex;

/// O texto do parágrafo não é o que a IA disse que era, ou não se muda.
class SuggestionRefused implements Exception {
  const SuggestionRefused(this.at, this.why);

  /// O parágrafo, como a IA o conta (o primeiro é 1; 0 é o começo).
  final int at;
  final RefusedWhy why;
}

enum RefusedWhy {
  /// Não há esse parágrafo.
  missing,

  /// Tem uma nota, uma imagem, uma tabela ou uma lista.
  locked,

  /// Já tem uma sugestão que a pessoa ainda não respondeu.
  pending,

  /// O texto de antes não está nele.
  notFound,

  /// O texto de antes aparece mais de uma vez nele.
  ambiguous,

  /// Uma troca trouxe mais de um parágrafo.
  severalParagraphs,

  /// O estilo não é nenhum dos que o capítulo usa.
  style,

  /// Está vazio: o texto entra num parágrafo novo.
  empty,

  /// Trocado e apagado, ou apagado duas vezes.
  twice,

  /// Apagado entre dois de outra cara: o ODT não guarda as marcas.
  neighbours,

  /// Não sobraria nenhum parágrafo.
  everything,
}

/// Um pedido da IA. [at] é o parágrafo que ela leu; numa inclusão, o de cima.
sealed class Suggestion {
  const Suggestion(this.at);
  final int at;
}

/// Troca [was] por [now] no parágrafo, os dois como a IA lê o texto.
class SuggestEdit extends Suggestion {
  const SuggestEdit(super.at, this.was, this.now);
  final String was, now;
}

class SuggestDelete extends Suggestion {
  const SuggestDelete(super.at, this.was);
  final String was;
}

/// Um parágrafo novo por linha de [text].
class SuggestInsert extends Suggestion {
  const SuggestInsert(super.at, this.text, this.style);
  final String text;

  /// null: o estilo mais comum do capítulo.
  final String? style;
}

/// Um capítulo que pode ter alterações por aceitar. Os índices de [doc] são os
/// do texto que se vê; os do motor contam também os parágrafos apagados.
class PendingDoc {
  PendingDoc._(this.doc, this.pending, this._engine);
  final ParaDoc doc;

  /// Os que têm uma alteração por aceitar.
  final List<bool> pending;
  final List<int> _engine;

  /// O índice, no motor, do fim do parágrafo [i].
  int engineAt(int i) => i < 0 ? -1 : _engine[i];

  /// O estilo e a formatação do parágrafo [i], sem o texto.
  String look(int i) {
    final s = doc.signatures[i], end = s.indexOf('>');
    return end < 0 ? s : s.substring(0, end);
  }

  static final _mark = RegExp(
    r'<text:(change-start|change-end|change)\s[^>]*?text:change-id="([^"]*)"',
  );
  static final _region = RegExp(
    r'<text:changed-region\s([^>]*)>([\s\S]*?)</text:changed-region>',
  );
  static final _block = RegExp(r'<text:[ph][\s>/]');

  factory PendingDoc.parse(String xml) {
    final spans = <(int, int)>[];
    final doc = parseParagraphs(xml, spans: spans);
    final body = xml.indexOf('<office:text');
    final extra = <String, int>{};
    for (final m in _region.allMatches(xml)) {
      if (!m[2]!.contains('<text:deletion')) continue;
      final id = RegExp(r'text:id="([^"]*)"').firstMatch(m[1]!)?[1];
      final blocks = _block.allMatches(m[2]!).length;
      if (id != null && blocks > 1) extra[id] = blocks - 1;
    }
    final marks = body < 0
        ? const Iterable<RegExpMatch>.empty()
        : _mark.allMatches(xml, body);
    final it = marks.iterator;
    var has = it.moveNext(), open = 0, hidden = 0;
    // Uma marca antes de [end]: true se havia alguma.
    bool take(int end) {
      var any = false;
      while (has && it.current.start < end) {
        any = true;
        switch (it.current[1]) {
          case 'change-start':
            open++;
          case 'change-end':
            open--;
          default:
            hidden += extra[it.current[2]] ?? 0;
        }
        has = it.moveNext();
      }
      return any;
    }

    final pending = <bool>[], engine = <int>[], paras = <Para>[];
    for (final (i, (start, stop)) in spans.indexed) {
      take(start);
      final inside = open > 0, any = take(stop);
      pending.add(inside || any);
      engine.add(i + hidden);
      final p = doc.paras[i];
      // O do meio de uma inclusão não tem marca nenhuma nele.
      paras.add(
        inside && !p.locked ? Para.locked('alteração|${p.text}', p.text) : p,
      );
    }
    return PendingDoc._(
      ParaDoc(paras, doc.signatures, tracked: doc.tracked),
      pending,
      engine,
    );
  }

  /// O estilo que mais parágrafos têm; null num capítulo sem texto.
  String? get commonStyle => commonStyleOf(doc.paras);
}

String? commonStyleOf(List<Para> paras) {
  final uses = <String, int>{};
  for (final p in paras) {
    if (!p.locked) uses[p.style] = (uses[p.style] ?? 0) + 1;
  }
  return uses.isEmpty
      ? null
      : uses.entries.reduce((a, b) => b.value > a.value ? b : a).key;
}

// ------------------------------------------------- o texto como a IA o lê --

/// Os trechos com o negrito e o itálico do Markdown. Um asterisco do texto vai
/// com a barra, e uma quebra de linha dentro do parágrafo, como `\n`.
String aiMarkup(List<ParaRun> runs) {
  final out = StringBuffer();
  for (final r in runs) {
    final text = r.text
        .replaceAll(r'\', r'\\')
        .replaceAll('*', r'\*')
        .replaceAll('\n', r'\n');
    final mark = '${r.bold ? '**' : ''}${r.italic ? '*' : ''}';
    // A marca colada na palavra: o Markdown não a lê com um espaço dentro.
    final core = text.trim();
    if (mark.isEmpty || core.isEmpty) {
      out.write(text);
      continue;
    }
    final at = text.indexOf(core);
    out
      ..write(text.substring(0, at))
      ..write(mark)
      ..write(core)
      ..write(mark.split('').reversed.join())
      ..write(text.substring(at + core.length));
  }
  return out.toString();
}

/// A volta do [aiMarkup]. Uma marca que não fecha é um asterisco do texto.
List<ParaRun> aiRuns(String markup) {
  final tokens = <(String, bool)>[]; // o texto, e se é uma marca
  final text = StringBuffer();
  void flush() {
    if (text.isNotEmpty) tokens.add((text.toString(), false));
    text.clear();
  }

  for (var i = 0; i < markup.length; i++) {
    final c = markup[i];
    if (c == r'\' && i + 1 < markup.length) {
      final next = markup[i + 1];
      if (next == 'n' || next == '*' || next == r'\') {
        text.write(next == 'n' ? '\n' : next);
        i++;
        continue;
      }
    }
    if (c != '*') {
      text.write(c);
      continue;
    }
    flush();
    final two = i + 1 < markup.length && markup[i + 1] == '*';
    // Um `***` abre o negrito antes do itálico e fecha ao contrário.
    final three = two && i + 2 < markup.length && markup[i + 2] == '*';
    if (three) {
      tokens
        ..add(('**', true))
        ..add(('*', true));
      i += 2;
    } else if (two) {
      tokens.add(('**', true));
      i++;
    } else {
      tokens.add(('*', true));
    }
  }
  flush();
  final left = <String, int>{'*': 0, '**': 0};
  for (final (t, mark) in tokens) {
    if (mark) left[t] = left[t]! + 1;
  }
  final on = <String, bool>{'*': false, '**': false};
  final out = <ParaRun>[];
  for (final (t, mark) in tokens) {
    if (!mark) {
      out.add(ParaRun(cleanText(t), bold: on['**']!, italic: on['*']!));
      continue;
    }
    left[t] = left[t]! - 1;
    if (on[t]! || left[t]! > 0) {
      on[t] = !on[t]!;
    } else {
      out.add(ParaRun(t, bold: on['**']!, italic: on['*']!));
    }
  }
  return normalRuns(out);
}

// ------------------------------------------------------ as palavras trocadas --

/// Um pedaço do parágrafo que muda. [start] e [length] contam caracteres
/// Unicode, como o cursor do motor.
typedef Hunk = ({int start, int length, int ref, List<ParaRun> runs});

typedef _Token = ({String text, int flags});

final _word = RegExp(
  r"[\p{L}\p{N}\p{M}]+(?:['’-][\p{L}\p{N}\p{M}]+)*|\s+|.",
  unicode: true,
  dotAll: true,
);

List<_Token> _tokens(List<ParaRun> runs) => [
  for (final r in runs)
    for (final m in _word.allMatches(r.text)) (text: m[0]!, flags: r.flags),
];

/// A IA só vê o negrito e o itálico: o sublinhado e o riscado não contam.
const _seen = ParaRun.boldFlag | ParaRun.italicFlag;

bool _same(_Token a, _Token b) =>
    a.text == b.text && a.flags & _seen == b.flags & _seen;

/// O que muda de [old] para [now], por palavras.
List<Hunk> wordHunks(List<ParaRun> old, List<ParaRun> now) {
  final a = _tokens(old), b = _tokens(now);
  // Os pares iguais, na ordem.
  var head = 0;
  while (head < a.length && head < b.length && _same(a[head], b[head])) {
    head++;
  }
  var tail = 0;
  while (tail < a.length - head &&
      tail < b.length - head &&
      _same(a[a.length - 1 - tail], b[b.length - 1 - tail])) {
    tail++;
  }
  final n = a.length - head - tail, m = b.length - head - tail;
  if (n == 0 && m == 0) return const [];
  // Os pedaços diferentes: [de, até) em cada lado.
  var parts = <(int, int, int, int)>[];
  if (n == 0 || m == 0 || n * m > 4000000) {
    parts.add((head, head + n, head, head + m));
  } else {
    final w = m + 1, best = List<int>.filled((n + 1) * w, 0);
    for (var i = n - 1; i >= 0; i--) {
      for (var j = m - 1; j >= 0; j--) {
        best[i * w + j] = _same(a[head + i], b[head + j])
            ? best[(i + 1) * w + j + 1] + 1
            : best[(i + 1) * w + j] >= best[i * w + j + 1]
            ? best[(i + 1) * w + j]
            : best[i * w + j + 1];
      }
    }
    var i = 0, j = 0;
    while (i < n || j < m) {
      if (i < n && j < m && _same(a[head + i], b[head + j])) {
        i++;
        j++;
        continue;
      }
      final i0 = i, j0 = j;
      while ((i < n || j < m) &&
          !(i < n && j < m && _same(a[head + i], b[head + j]))) {
        if (j >= m || (i < n && best[(i + 1) * w + j] >= best[i * w + j + 1])) {
          i++;
        } else {
          j++;
        }
      }
      parts.add((head + i0, head + i, head + j0, head + j));
    }
  }
  // Duas trocas separadas só por um espaço ou uma vírgula são uma.
  final joined = <(int, int, int, int)>[];
  for (final p in parts) {
    if (joined.isNotEmpty) {
      final last = joined.last;
      final gap = a.sublist(last.$2, p.$1).map((t) => t.text).join();
      if (!gap.contains(RegExp(r'[\p{L}\p{N}]', unicode: true))) {
        joined.last = (last.$1, p.$2, last.$3, p.$4);
        continue;
      }
    }
    joined.add(p);
  }
  parts = joined;
  // Quase tudo mudou: palavras soltas salvas no meio só atrapalham a leitura.
  final changed = parts.fold(0, (s, p) => s + p.$2 - p.$1);
  if (parts.length > 2 && changed * 10 > a.length * 7) {
    parts = [(parts.first.$1, parts.last.$2, parts.first.$3, parts.last.$4)];
  }
  final at = <int>[0];
  for (final t in a) {
    at.add(at.last + t.text.runes.length);
  }
  final out = <Hunk>[];
  for (var (a0, a1, b0, b1) in parts) {
    // No começo do parágrafo não há um texto de antes para dar a cara.
    if (a0 == 0 && a1 == 0 && a.isNotEmpty && b1 < b.length) {
      a1++;
      b1++;
    }
    out.add((
      start: at[a0],
      length: at[a1] - at[a0],
      ref: a1 == 0 ? 0 : a[a1 - 1].flags,
      runs: _keeping(a.sublist(a0, a1), b.sublist(b0, b1)),
    ));
  }
  return out;
}

/// O texto novo; o sublinhado e o riscado de uma palavra que ficou voltam.
List<ParaRun> _keeping(List<_Token> old, List<_Token> now) {
  var from = 0;
  return normalRuns([
    for (final t in now)
      () {
        final at = old.indexWhere((o) => _same(o, t), from);
        if (at >= 0) from = at + 1;
        return ParaRun.of(t.text, at < 0 ? t.flags : old[at].flags);
      }(),
  ]);
}

/// [old] com os [hunks].
List<ParaRun> withHunks(List<ParaRun> old, List<Hunk> hunks) {
  final chars = [
    for (final r in old)
      for (final c in r.text.runes) ParaRun.of(String.fromCharCode(c), r.flags),
  ];
  final out = <ParaRun>[];
  var at = 0;
  for (final h in hunks) {
    out
      ..addAll(chars.getRange(at, h.start))
      ..addAll(h.runs);
    at = h.start + h.length;
  }
  return normalRuns(out..addAll(chars.getRange(at, chars.length)));
}

// ------------------------------------------------------------- o plano --

/// O que fazer no capítulo: [ops] para a macro, e [merge] para conferir o
/// texto depois de aceitar tudo.
typedef SuggestionPlan = ({String ops, TextMerge merge, int count});

/// Lança [SuggestionRefused] se um pedido não vale: ou vão todos, ou nenhum.
SuggestionPlan planSuggestions(PendingDoc doc, List<Suggestion> wanted) {
  final paras = doc.doc.paras;
  final text = <int, String>{}; // o parágrafo trocado, como a IA o lê
  final gone = <int>{};
  final added = <int, List<Para>>{};
  final styles = {
    for (final p in paras)
      if (!p.locked) p.style,
  };
  for (final s in wanted) {
    Never refuse(RefusedWhy why) => throw SuggestionRefused(s.at, why);
    final i = s.at - 1;
    if (i >= paras.length || (i < 0 && s is! SuggestInsert) || i < -1) {
      refuse(RefusedWhy.missing);
    }
    if (i >= 0 && paras[i].locked) {
      // Depois de um que só espera a resposta da pessoa, cabe um novo.
      if (!doc.pending[i]) refuse(RefusedWhy.locked);
      if (s is! SuggestInsert) refuse(RefusedWhy.pending);
    }
    void there(String now, String was) {
      final at = was.isEmpty ? -1 : now.indexOf(was);
      if (was.isEmpty ? now.isNotEmpty : at < 0) refuse(RefusedWhy.notFound);
      if (was.isNotEmpty && now.indexOf(was, at + 1) >= 0) {
        refuse(RefusedWhy.ambiguous);
      }
    }

    switch (s) {
      case SuggestEdit(:final was, :final now):
        if (gone.contains(i)) refuse(RefusedWhy.twice);
        if (now.contains(RegExp(r'[\r\n]'))) {
          refuse(RefusedWhy.severalParagraphs);
        }
        // Rejeitar o texto posto num vazio leva o parágrafo junto (a 24.2).
        if (paras[i].text.isEmpty) refuse(RefusedWhy.empty);
        final from = text[i] ?? aiMarkup(paras[i].runs);
        there(from, was);
        text[i] = was.isEmpty ? now : from.replaceFirst(was, now);
      case SuggestDelete(:final was):
        if (text.containsKey(i) || !gone.add(i)) refuse(RefusedWhy.twice);
        there(aiMarkup(paras[i].runs), was);
      case SuggestInsert(text: final lines, :final style):
        if (style != null && !styles.contains(style)) refuse(RefusedWhy.style);
        (added[i] ??= []).addAll([
          for (final l in lines.split(RegExp(r'\r\n?|\n')))
            if (l.trim().isNotEmpty)
              Para(style ?? doc.commonStyle ?? 'Text body', aiRuns(l)),
        ]);
    }
  }
  if (gone.length == paras.length) {
    throw SuggestionRefused(gone.first + 1, RefusedWhy.everything);
  }
  // Os apagados seguidos saem juntos, com a quebra do lado de mesma cara. Um
  // novo ao lado deles entra do outro lado: o texto aceito é o mesmo, e as
  // marcas não se misturam.
  final runs = <int, ({int from, bool above})>{}; // pelo último de cada um
  final movedTo = <int, int>{};
  for (var i = 0; i < paras.length; i++) {
    if (!gone.contains(i)) continue;
    final from = i;
    while (gone.contains(i + 1)) {
      i++;
    }
    final above = from > 0 && doc.look(i) == doc.look(from - 1);
    if (!above &&
        (i + 1 >= paras.length || doc.look(from) != doc.look(i + 1))) {
      throw SuggestionRefused(from + 1, RefusedWhy.neighbours);
    }
    runs[i] = (from: from, above: above);
    for (var k = from; k <= i; k++) {
      movedTo[k] = above ? i : from - 1;
    }
    if (above) movedTo[from - 1] = i;
  }
  final inserts = <int, List<Para>>{};
  for (final i in added.keys.toList()..sort()) {
    (inserts[movedTo[i] ?? i] ??= []).addAll(added[i]!);
  }
  final lines = <String>[];
  final ops = <ParaOp>[];
  for (var i = paras.length - 1; i >= -1; i--) {
    final engine = doc.engineAt(i);
    if (runs[i] case (:final from, :final above)) {
      lines.add('D;${doc.engineAt(from)};$engine;${above ? 'c' : 'b'}');
    }
    if (gone.contains(i)) {
      ops.add((kind: ParaOpKind.delete, at: i, para: null));
    } else if (text[i] case final now?) {
      final old = paras[i].runs, hunks = wordHunks(old, aiRuns(now));
      final next = withHunks(old, hunks);
      lines.addAll([
        for (final f in _kept(old, hunks, next)) 'F;$engine;$f',
        for (final h in hunks.reversed)
          'E;$engine;${h.start};${h.length}${_runs(h.runs, from: h.ref)}',
      ]);
      if (hunks.isNotEmpty) {
        ops.add((
          kind: ParaOpKind.replace,
          at: i,
          para: paras[i].withRuns(next),
        ));
      }
    }
    for (final p in inserts[i] ?? const <Para>[]) {
      lines.add('I;$engine;${basicHex(p.style)}${_runs(p.runs, from: 0)}');
      ops.add((kind: ParaOpKind.insertAfter, at: i, para: p));
    }
  }
  return (
    ops: lines.join('|'),
    merge: TextMerge(ops, conflict: false),
    count: ops.length,
  );
}

/// O parágrafo que fica com uma marca só (todo em itálico) a passa, no ODT, ao
/// texto que sai dele: os trechos sem ela a dizem antes ("início;tamanho;marcas").
List<String> _kept(List<ParaRun> old, List<Hunk> hunks, List<ParaRun> next) {
  if (next.length != 1 || next.first.flags == 0) return const [];
  final out = <String>[];
  var at = 0;
  for (final r in old) {
    final length = r.text.runes.length, lacks = next.first.flags & ~r.flags;
    if (lacks != 0 && hunks.any((h) => h.start < at + length)) {
      out.add('$at;$length;${lacks.toRadixString(16)}');
    }
    at += length;
  }
  return out;
}

/// Cada trecho diz as marcas que mudam em relação ao texto de antes dele: o
/// negrito de um título é do estilo, e ninguém mexe nele.
String _runs(List<ParaRun> runs, {required int from}) {
  final out = StringBuffer();
  var last = from;
  for (final r in runs) {
    out.write(
      ';${(r.flags ^ last).toRadixString(16)}${r.flags.toRadixString(16)}:'
      '${basicHex(r.text)}',
    );
    last = r.flags;
  }
  return out.toString();
}

// ------------------------------------------------------- a conferência --

/// Rejeitar tudo devolve [before]: o mesmo texto, com os mesmos estilos e a
/// mesma formatação. Só a marca de um espaço ou de uma vírgula na beira de um
/// trecho o ODT não guarda com precisão, e isso passa.
bool rejectsTo(ParaDoc before, ParaDoc got) {
  if (before.paras.length != got.paras.length) return false;
  for (final (i, p) in before.paras.indexed) {
    final g = got.paras[i];
    if (before.signatures[i] == got.signatures[i]) continue;
    if (p.locked || g.locked || p.style != g.style || p.align != g.align) {
      return false;
    }
    final a = before.signatures[i], b = got.signatures[i];
    if (a.substring(0, a.indexOf('>') + 1) !=
            b.substring(0, b.indexOf('>') + 1) ||
        !_sameLetters(p.runs, g.runs)) {
      return false;
    }
  }
  return true;
}

final _letter = RegExp(r'[\p{L}\p{N}]', unicode: true);

bool _sameLetters(List<ParaRun> a, List<ParaRun> b) {
  List<(int, int)> chars(List<ParaRun> runs) => [
    for (final r in runs)
      for (final c in r.text.runes) (c, r.flags),
  ];
  final x = chars(a), y = chars(b);
  if (x.length != y.length) return false;
  for (var i = 0; i < x.length; i++) {
    if (x[i].$1 != y[i].$1 ||
        (x[i].$2 != y[i].$2 &&
            _letter.hasMatch(String.fromCharCode(x[i].$1)))) {
      return false;
    }
  }
  return true;
}
