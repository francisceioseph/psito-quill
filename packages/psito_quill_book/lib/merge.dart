// A junção do que o telefone mudou com o que o computador tem (D-132,
// D-133): três vias, sempre com a base de onde o telefone partiu. Puro: sem
// disco, sem motor e sem tela. Só o computador junta.
//
// A regra de fundo: nenhum texto escrito some em silêncio. Quando os dois
// mexeram no mesmo ponto, fica o do computador, e o do telefone volta num
// aviso.
import 'dart:typed_data';

import 'book.dart';
import 'paragraphs.dart';

/// O plano de um capítulo: o que o telefone muda no `livro.json`.
class NodePlan {
  const NodePlan({
    this.synopsis = '',
    this.status = ChapterStatus.draft,
    this.beats = const [],
  });

  NodePlan.of(BookNode n)
    : synopsis = n.synopsis,
      status = n.status,
      beats = [for (final b in n.beats) (id: b.id, text: b.text, done: b.done)];

  final String synopsis;
  final ChapterStatus status;
  final List<PlanBeat> beats;

  void applyTo(BookNode n) {
    n
      ..synopsis = synopsis
      ..status = status;
    n.beats
      ..clear()
      ..addAll([for (final b in beats) Beat(b.text, done: b.done, id: b.id)]);
  }

  NodePlan copyWith({
    String? synopsis,
    ChapterStatus? status,
    List<PlanBeat>? beats,
  }) => NodePlan(
    synopsis: synopsis ?? this.synopsis,
    status: status ?? this.status,
    beats: beats ?? this.beats,
  );

  bool sameAs(NodePlan o) =>
      synopsis == o.synopsis && status == o.status && sameList(beats, o.beats);

  Map<String, Object?> toJson() => {
    'sinopse': synopsis,
    'status': status.name,
    'batidas': [
      for (final b in beats) {'id': b.id, 'texto': b.text, 'feita': b.done},
    ],
  };

  /// Lança [FormatException] se não vale.
  static NodePlan fromJson(Object? j) {
    if (j case {
      'sinopse': final String synopsis,
      'status': final String status,
      'batidas': final List<Object?> beats,
    }) {
      final seen = <String>{};
      return NodePlan(
        synopsis: cleanText(synopsis),
        status:
            ChapterStatus.values.asNameMap()[status] ??
            (throw const FormatException('status')),
        beats: [
          for (final b in beats)
            if (b
                case {
                  'id': final String id,
                  'texto': final String text,
                  'feita': final bool done,
                }
                when id.isNotEmpty && id.length <= 64 && seen.add(id))
              (id: id, text: cleanText(text), done: done)
            else
              throw const FormatException('batida'),
        ],
      );
    }
    throw const FormatException('plano');
  }
}

typedef PlanBeat = ({String id, String text, bool done});

bool sameList<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

enum ConflictKind { synopsis, beat, text, deleted, comment, title, review }

/// O que o telefone escreveu e não entrou, para a pessoa copiar.
class Conflict {
  const Conflict(this.kind, this.title, this.text);
  final ConflictKind kind;

  /// O título do capítulo.
  final String title;
  final String text;

  Map<String, Object?> toJson() => {
    'tipo': kind.name,
    'titulo': title,
    'texto': text,
  };

  static Conflict? fromJson(Object? j) => switch (j) {
    {
      'tipo': final String kind,
      'titulo': final String title,
      'texto': final String text,
    } =>
      switch (ConflictKind.values.asNameMap()[kind]) {
        final k? => Conflict(k, title, text),
        null => null,
      },
    _ => null,
  };
}

/// Junta o plano de um capítulo. Os textos do telefone que perderam vêm em
/// `lost`.
({NodePlan plan, List<(ConflictKind, String)> lost}) mergePlan(
  NodePlan base,
  NodePlan phone,
  NodePlan computer,
) {
  final lost = <(ConflictKind, String)>[];
  var synopsis = computer.synopsis;
  if (phone.synopsis != base.synopsis && phone.synopsis != computer.synopsis) {
    if (computer.synopsis == base.synopsis) {
      synopsis = phone.synopsis;
    } else if (phone.synopsis.isNotEmpty) {
      lost.add((ConflictKind.synopsis, phone.synopsis));
    }
  }
  final status = phone.status != base.status && computer.status == base.status
      ? phone.status
      : computer.status;
  return (
    plan: NodePlan(
      synopsis: synopsis,
      status: status,
      beats: _mergeBeats(base.beats, phone.beats, computer.beats, lost),
    ),
    lost: lost,
  );
}

List<PlanBeat> _mergeBeats(
  List<PlanBeat> base,
  List<PlanBeat> phone,
  List<PlanBeat> computer,
  List<(ConflictKind, String)> lost,
) {
  Map<String, PlanBeat> byId(List<PlanBeat> l) => {for (final b in l) b.id: b};
  final b = byId(base), p = byId(phone), c = byId(computer);
  final kept = <String, PlanBeat>{};
  for (final id in {...c.keys, ...p.keys}) {
    final was = b[id], there = p[id], here = c[id];
    if (here == null) {
      if (was == null) {
        kept[id] = there!; // nova no telefone
      } else if (there!.text != was.text) {
        // Apagada aqui, reescrita lá.
        lost.add((ConflictKind.beat, there.text));
      }
    } else if (was == null) {
      kept[id] = here; // nova aqui, ou a do telefone que já entrou
    } else if (there == null) {
      if (here != was) kept[id] = here; // apagada lá, mexida aqui
    } else {
      var text = here.text;
      if (there.text != was.text && there.text != here.text) {
        if (here.text == was.text) {
          text = there.text;
        } else {
          lost.add((ConflictKind.beat, there.text));
        }
      }
      kept[id] = (
        id: id,
        text: text,
        done: there.done != was.done ? there.done : here.done,
      );
    }
  }
  // A ordem: a do telefone só se foi ele que a mudou, e só ele.
  List<String> ids(List<PlanBeat> l, Map<String, PlanBeat> other) => [
    for (final x in l)
      if (other.containsKey(x.id)) x.id,
  ];
  final phoneMoved = !sameList(ids(phone, b), ids(base, p));
  final computerMoved = !sameList(ids(computer, b), ids(base, c));
  final (lead, rest) = phoneMoved && !computerMoved
      ? (phone, computer)
      : (computer, phone);
  final order = [
    for (final x in lead)
      if (kept.containsKey(x.id)) x.id,
  ];
  // As que só o outro tem entram depois da vizinha de cima delas.
  String? above;
  for (final x in rest) {
    if (!kept.containsKey(x.id)) continue;
    if (!order.contains(x.id)) {
      order.insert(above == null ? 0 : order.indexOf(above) + 1, x.id);
    }
    above = x.id;
  }
  return [for (final id in order) kept[id]!];
}

// ------------------------------------------------------------- o texto --

/// Um parágrafo da versão do telefone: [origin] é o índice dele na base (null:
/// novo). Os da base aparecem na mesma ordem; o que falta foi apagado.
typedef EditedPara = ({int? origin, Para para});

/// O texto de um documento mexido no telefone.
class TextEdit {
  const TextEdit(this.base, this.now);
  final List<Para> base;
  final List<EditedPara> now;

  bool get isEmpty =>
      now.length == base.length &&
      [
        for (var i = 0; i < now.length; i++)
          now[i].origin == i && now[i].para == base[i],
      ].every((same) => same);

  List<Para> get paras => [for (final e in now) e.para];

  /// Um travado saiu: só dividir o capítulo faz isso (D-147), e se diz.
  bool get _cutsLocked {
    final here = {for (final e in now) ?e.origin};
    return [for (final (i, p) in base.indexed) p.locked && !here.contains(i)]
        .contains(true);
  }

  /// O computador precisa saber do D-147 para fazer isto.
  bool get needsFormats =>
      _cutsLocked ||
      base.any(_newMarks) ||
      now.any(
        (e) =>
            _newMarks(e.para) ||
            e.para.align !=
                (e.origin == null ? ParaAlign.style : base[e.origin!].align),
      );
  static bool _newMarks(Para p) => p.runs.any((r) => r.underline || r.strike);

  Map<String, Object?> toJson() => {
    'base': [for (final p in base) p.toJson()],
    if (_cutsLocked) 'corte': true,
    // Um igual ao da base vai só pelo número.
    'agora': [
      for (final (:origin, :para) in now)
        if (origin != null && para == base[origin])
          origin
        else
          {'de': ?origin, ...para.toJson()},
    ],
  };

  /// Lança [FormatException] se não vale: um travado mudou, sumiu ou nasceu,
  /// ou a ordem da base não se manteve.
  static TextEdit fromJson(Object? j) {
    const bad = FormatException('texto');
    if (j case {
      'base': final List<Object?> rawBase,
      'agora': final List<Object?> rawNow,
    }) {
      final base = [for (final p in rawBase) Para.fromJson(p)];
      final now = <EditedPara>[];
      var last = -1;
      final seen = <int>{};
      for (final e in rawNow) {
        final origin = e is int ? e : (e is Map ? e['de'] : throw bad);
        if (origin != null) {
          if (origin is! int || origin <= last || origin >= base.length) {
            throw bad;
          }
          last = origin;
          seen.add(origin);
        }
        final o = origin as int?;
        final para = e is int ? base[e] : Para.fromJson(e);
        if (para.locked && (o == null || para != base[o])) throw bad;
        if (o != null && base[o].locked && !para.locked) throw bad;
        now.add((origin: o, para: para));
      }
      for (var i = 0; i < base.length; i++) {
        if (base[i].locked && !seen.contains(i) && j['corte'] != true) {
          throw bad;
        }
      }
      return TextEdit(base, now);
    }
    throw bad;
  }
}

enum ParaOpKind { replace, insertAfter, delete }

/// Uma troca no documento do computador. [at] é o índice de antes de qualquer
/// troca; em [ParaOpKind.insertAfter], −1 é o começo.
typedef ParaOp = ({ParaOpKind kind, int at, Para? para});

/// O que fazer no documento do computador. [ops] vêm na ordem do texto;
/// [conflict]: algo do telefone ficou de fora.
class TextMerge {
  const TextMerge(this.ops, {required this.conflict});
  final List<ParaOp> ops;
  final bool conflict;

  /// O documento depois das [ops]: por parágrafo, o índice de antes (null se
  /// mudou ou é novo) e o que se espera ler. É a conferência.
  List<({int? from, Para para})> expected(List<Para> computer) {
    final replaced = <int, Para>{}, deleted = <int>{};
    final after = <int, List<Para>>{};
    for (final o in ops) {
      switch (o.kind) {
        case ParaOpKind.replace:
          replaced[o.at] = o.para!;
        case ParaOpKind.delete:
          deleted.add(o.at);
        case ParaOpKind.insertAfter:
          (after[o.at] ??= []).add(o.para!);
      }
    }
    return [
      for (var i = -1; i < computer.length; i++) ...[
        if (i >= 0 && !deleted.contains(i))
          (
            from: replaced.containsKey(i) ? null : i,
            para: replaced[i] ?? computer[i],
          ),
        for (final p in after[i] ?? const <Para>[]) (from: null, para: p),
      ],
    ];
  }
}

/// Um trecho contínuo mexido no telefone: os da base que saíram ou mudaram
/// (de [b0] a [b1], sem este) e o que ficou no lugar.
typedef _Hunk = ({int b0, int b1, List<EditedPara> now});

List<_Hunk> _hunksOf(TextEdit e) {
  final out = <_Hunk>[];
  var b = 0;
  var pending = <EditedPara>[];
  void flush(int until) {
    if (until > b || pending.isNotEmpty) {
      out.add((b0: b, b1: until, now: pending));
      pending = [];
    }
  }

  for (final p in e.now) {
    final o = p.origin;
    if (o != null && p.para == e.base[o]) {
      flush(o);
      b = o + 1;
    } else {
      pending.add(p);
    }
  }
  flush(e.base.length);
  return out;
}

/// Junta o que o telefone fez ([edit]) com o documento do computador.
TextMerge mergeText(TextEdit edit, List<Para> computer) {
  final base = edit.base;
  final map = _align(base, computer);
  final ops = <ParaOp>[];
  var conflict = false;
  bool exact(int i) => map[i] >= 0 && base[i] == computer[map[i]];
  // Os do computador que vieram da base: um texto igual ao do telefone que
  // já estava lá antes não é o dele.
  final known = List.filled(computer.length, false);
  for (var i = 0; i < base.length; i++) {
    if (exact(i)) known[map[i]] = true;
  }

  for (final h in _hunksOf(edit)) {
    final now = [for (final e in h.now) e.para];
    // O pedaço do computador entre os vizinhos que os dois conhecem.
    var lo = h.b0 - 1, hi = h.b1;
    while (lo >= 0 && map[lo] < 0) {
      lo--;
    }
    while (hi < base.length && map[hi] < 0) {
      hi++;
    }
    final from = lo < 0 ? 0 : map[lo] + 1;
    final to = hi >= base.length ? computer.length : map[hi];
    // O mesmo, só até um vizinho igual: um que casou só pelo tamanho pode ser
    // o próprio texto do telefone, que já entrou.
    var l = lo, u = hi;
    while (l >= 0 && !exact(l)) {
      l--;
    }
    while (u < base.length && !exact(u)) {
      u++;
    }
    final wideFrom = l < 0 ? 0 : map[l] + 1;
    final wideTo = u >= base.length ? computer.length : map[u];
    final fresh = h.b0 == h.b1;
    if ((now.isNotEmpty && _arrived(computer, known, wideFrom, wideTo, now)) ||
        (!fresh && _isAll(computer, from, to, now))) {
      continue;
    }

    if (fresh) {
      // Só texto novo: entra depois do que o computador pôs ali.
      for (final p in now) {
        ops.add((kind: ParaOpKind.insertAfter, at: to - 1, para: p));
      }
      continue;
    }
    final untouched = [
      for (var i = h.b0; i < h.b1; i++)
        exact(i) && (i == h.b0 || map[i] == map[i - 1] + 1),
    ].every((ok) => ok);
    final pairs =
        now.length == h.b1 - h.b0 &&
        [for (var k = 0; k < now.length; k++) h.now[k].origin == h.b0 + k]
            .every((ok) => ok);
    if (pairs) {
      // Só trocas: cada parágrafo se resolve sozinho.
      for (var k = 0; k < now.length; k++) {
        final i = h.b0 + k;
        if (_arrived(computer, known, wideFrom, wideTo, [now[k]])) continue;
        if (exact(i)) {
          ops.add((kind: ParaOpKind.replace, at: map[i], para: now[k]));
        } else {
          conflict = true;
        }
      }
    } else if (untouched) {
      _rewrite(h, map, ops);
    } else if (now.isNotEmpty) {
      // Dividir ou juntar não se aplica pela metade: ou tudo, ou nada.
      conflict = true;
    }
  }
  return TextMerge(ops, conflict: conflict);
}

bool _isAll(List<Para> computer, int from, int to, List<Para> now) =>
    now.isEmpty ? from >= to : sameList(computer.sublist(from, to), now);

/// O computador já tem [now] nesse pedaço, posto depois da base: o pacote
/// chegou duas vezes.
bool _arrived(
  List<Para> computer,
  List<bool> known,
  int from,
  int to,
  List<Para> now,
) {
  for (var i = from; i + now.length <= to; i++) {
    var same = true;
    for (var k = 0; same && k < now.length; k++) {
      same = !known[i + k] && computer[i + k] == now[k];
    }
    if (same) return true;
  }
  return false;
}

void _rewrite(_Hunk h, Int32List map, List<ParaOp> ops) {
  final kept = {for (final e in h.now) ?e.origin: e.para};
  // Os novos antes do primeiro que fica entram depois do vizinho de cima.
  var at = map[h.b0] - 1;
  final inserts = <int, List<Para>>{};
  for (final e in h.now) {
    if (e.origin case final o?) {
      at = map[o];
    } else {
      (inserts[at] ??= []).add(e.para);
    }
  }
  void insert(int at) {
    for (final p in inserts[at] ?? const <Para>[]) {
      ops.add((kind: ParaOpKind.insertAfter, at: at, para: p));
    }
  }

  insert(map[h.b0] - 1);
  for (var i = h.b0; i < h.b1; i++) {
    final p = kept[i];
    ops.add((
      kind: p == null ? ParaOpKind.delete : ParaOpKind.replace,
      at: map[i],
      para: p,
    ));
    insert(map[i]);
  }
}

/// Acima disto, a tabela do diff pesaria demais: o miolo inteiro conta como
/// mexido.
const _maxTable = 4000000;

/// Por parágrafo da base, o índice dele em [other]; −1 se saiu. Um trecho
/// mexido do mesmo tamanho nos dois casa um a um (o parágrafo mudou, mas é o
/// mesmo).
Int32List _align(List<Para> base, List<Para> other) {
  final map = Int32List(base.length)..fillRange(0, base.length, -1);
  var a = 0, z = 0;
  while (a < base.length && a < other.length && base[a] == other[a]) {
    map[a] = a;
    a++;
  }
  while (z < base.length - a &&
      z < other.length - a &&
      base[base.length - 1 - z] == other[other.length - 1 - z]) {
    map[base.length - 1 - z] = other.length - 1 - z;
    z++;
  }
  final n = base.length - a - z, m = other.length - a - z;
  if (n > 0 && m > 0 && n * m <= _maxTable) {
    // A maior sequência em comum, do fim para o começo.
    final w = m + 1;
    final t = Int32List((n + 1) * w);
    for (var i = n - 1; i >= 0; i--) {
      for (var j = m - 1; j >= 0; j--) {
        final down = t[(i + 1) * w + j], right = t[i * w + j + 1];
        t[i * w + j] = base[a + i] == other[a + j]
            ? t[(i + 1) * w + j + 1] + 1
            : (down > right ? down : right);
      }
    }
    for (var i = 0, j = 0; i < n && j < m;) {
      if (base[a + i] == other[a + j]) {
        map[a + i++] = a + j++;
      } else if (t[(i + 1) * w + j] >= t[i * w + j + 1]) {
        i++;
      } else {
        j++;
      }
    }
  }
  for (var i = 0; i < base.length;) {
    if (map[i] >= 0) {
      i++;
      continue;
    }
    var k = i;
    while (k < base.length && map[k] < 0) {
      k++;
    }
    final from = i == 0 ? 0 : map[i - 1] + 1;
    final to = k == base.length ? other.length : map[k];
    if (to - from == k - i) {
      for (var x = i; x < k; x++) {
        // Um travado não se troca por outra coisa.
        if (!base[x].locked && !other[from + x - i].locked) {
          map[x] = from + x - i;
        }
      }
    }
    i = k;
  }
  return map;
}

/// Onde cada parágrafo de [a] está em [b]; −1 se não está.
List<int> alignParas(List<Para> a, List<Para> b) => _align(a, b);

/// A versão inteira do telefone ([paras]) por cima do documento [computer],
/// sem junção: o que guarda o texto que perdeu num conflito. Um travado que
/// não está mais lá vira texto simples.
TextMerge overwriteText(List<Para> computer, List<Para> paras) {
  final map = _align(computer, paras);
  final origin = List<int?>.filled(paras.length, null);
  for (var i = 0; i < computer.length; i++) {
    if (map[i] >= 0) origin[map[i]] = i;
  }
  // Um documento vazio: o parágrafo dele vira o primeiro, sem sobrar um.
  if (computer.length == 1 &&
      !computer.first.locked &&
      map.first < 0 &&
      paras.isNotEmpty &&
      !paras.first.locked) {
    origin[0] = 0;
  }
  return mergeText(
    TextEdit(computer, [
      for (final (i, p) in paras.indexed)
        (
          origin: origin[i],
          para: p.locked && origin[i] == null
              ? Para('Text body', [ParaRun(p.text)])
              : p,
        ),
    ]),
    computer,
  );
}

/// O documento [got] saiu como a junção mandou: cada parágrafo é o esperado,
/// e os não tocados têm a mesma formatação de antes. [newDoc]: é o resto de um
/// capítulo dividido, e o primeiro dele não precisa mais da quebra de página.
bool cameOut(
  TextMerge merge,
  ParaDoc before,
  ParaDoc got, {
  bool newDoc = false,
}) {
  String look(String s, int i) => !newDoc || i > 0
      ? s
      : s
            .replaceAll(RegExp(r'fo:break-before=\w+(, )?'), '')
            .replaceAll(', ]', ']')
            .replaceAll('style:paragraph-properties[]', '');
  final want = merge.expected(before.paras);
  // Depois de uma seção ou de uma tabela, o motor sempre deixa um parágrafo
  // vazio no fim.
  final extra =
      got.paras.length == want.length + 1 &&
      !got.paras.last.locked &&
      got.paras.last.runs.isEmpty;
  if (got.paras.length != want.length && !extra) return false;
  for (final (i, w) in want.indexed) {
    if (w.para != got.paras[i]) return false;
    final from = w.from;
    if (from != null &&
        look(before.signatures[from], i) != look(got.signatures[i], i)) {
      return false;
    }
  }
  return true;
}
