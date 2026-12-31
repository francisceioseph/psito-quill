// As mudanças que a IA sugere num capítulo (D-157), em contas puras: o que o
// parágrafo tem, o que ela quer, e as marcas que a macro `Sugerir` põe na
// Revisão. Só as palavras que mudaram entram, para a pessoa aceitar uma a uma.
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/odf_text.dart' show odfAttrs, odfParagraphText;
import 'package:psito_quill_book/paragraphs.dart';

import '../kit/lok/quill_macros.dart' show basicHex;

/// O texto do parágrafo não é o que a IA disse que era, ou não se muda.
class SuggestionRefused implements Exception {
  const SuggestionRefused(
    this.at,
    this.why, {
    this.which = 0,
    this.styles = const [],
    this.others = const [],
  });
  SuggestionRefused of(
    int which, [
    List<SuggestionRefused> others = const [],
  ]) =>
      SuggestionRefused(at, why, which: which, styles: styles, others: others);

  /// O pedido, a partir de 1; 0: não se sabe.
  final int which;

  /// As outras recusas da mesma chamada.
  final List<SuggestionRefused> others;

  /// Os que ela pode usar, se recusou por causa do estilo.
  final List<String> styles;

  /// O parágrafo, como a IA o conta (o primeiro é 1; 0 é o começo).
  final int at;
  final RefusedWhy why;
}

enum RefusedWhy {
  /// Não há esse parágrafo.
  missing,

  /// Tem uma nota, uma imagem, uma tabela ou uma lista.
  locked,

  /// O trecho encosta numa sugestão que a pessoa ainda não respondeu.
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

  /// O primeiro ou o último do capítulo, ao lado de um de outra cara: o ODT não
  /// guarda a volta.
  neighbours,

  /// O lugar para onde ele vai é dentro dele mesmo, ou onde já está.
  place,

  /// Tem um comentário aberto, que sairia com ele.
  comment,

  /// Um marcador (o alvo do sumário) não vai com o texto para outro lugar.
  marked,

  /// No lugar para onde ele vai, os parágrafos têm outra formatação.
  look,

  /// Já tem o estilo pedido.
  same,

  /// Não sobraria nenhum parágrafo.
  everything,

  /// A sugestão que espera não se troca por esta de uma vez (D-164).
  replacing,
}

/// Um pedido da IA. [at] é o parágrafo que ela leu; numa inclusão, o de cima.
sealed class Suggestion {
  const Suggestion(this.at, {this.why = ''});
  final int at;

  /// O motivo, numa linha, que fica na alteração (D-158).
  final String why;
}

/// Troca [was] por [now] no parágrafo, os dois como a IA lê o texto.
class SuggestEdit extends Suggestion {
  const SuggestEdit(super.at, this.was, this.now, {super.why});
  final String was, now;
}

class SuggestDelete extends Suggestion {
  const SuggestDelete(super.at, this.was, {super.why});
  final String was;
}

/// Um parágrafo novo por linha de [text].
class SuggestInsert extends Suggestion {
  const SuggestInsert(super.at, this.text, this.style, {super.why});
  final String text;

  /// null: o estilo mais comum do capítulo.
  final String? style;
}

/// Leva os parágrafos de [at] a [to], inteiros, para depois do [after].
class SuggestMove extends Suggestion {
  const SuggestMove(super.at, this.to, this.after, this.was, {super.why});
  final int to, after;

  /// O começo do primeiro, para conferir que é ele.
  final String was;
}

/// Só o estilo do parágrafo; [was] é o começo dele, para conferir (D-159).
class SuggestRestyle extends Suggestion {
  const SuggestRestyle(super.at, this.was, this.style, {super.why});
  final String was, style;
}

/// O que se sugeriu num parágrafo, para saber depois o que a pessoa decidiu.
typedef Asked = ({
  AskedKind kind,
  String was,
  String now,
  String above,
  String why,
});

enum AskedKind { edit, delete, insert, move, restyle }

/// Tira do corpo o texto que a Revisão marcou para sair: a cópia do motor (o
/// ODT plano) o deixa no lugar, e o arquivo ODT, só na lista das alterações.
String hideDeleted(String xml, {void Function(String id, String cut)? onCut}) {
  final list = xml.indexOf('<text:tracked-changes');
  final body = list < 0 ? -1 : xml.indexOf('</text:tracked-changes>', list);
  if (body < 0) return xml;
  final gone = {
    for (final m in PendingDoc._region.allMatches(xml.substring(list, body)))
      if (m[2]!.contains('<text:deletion'))
        ?RegExp(r'text:id="([^"]*)"').firstMatch(m[1]!)?[1],
  };
  if (gone.isEmpty) return xml;
  final out = StringBuffer();
  var at = 0;
  for (final m in PendingDoc._mark.allMatches(xml, body)) {
    if (m.start < at || m[1] != 'change-start' || !gone.contains(m[2])) {
      continue;
    }
    final close = RegExp(
      '<text:change-end\\s[^>]*?text:change-id="${RegExp.escape(m[2]!)}"[^>]*>',
    ).allMatches(xml, m.end).firstOrNull;
    if (close == null) continue;
    final cut = xml.substring(m.start, close.start);
    onCut?.call(m[2]!, cut);
    out
      ..write(xml.substring(at, m.start))
      ..write('<text:change text:change-id="${m[2]}"/>');
    at = close.end;
    // O que abre num lado do corte e fecha no outro continua a casar, e as
    // marcas das outras alterações ficam.
    final open = <String>[];
    String? first, last;
    for (final t in RegExp(
      r'<(/?)(text:(?:span|a|p|h|change|change-start|change-end))\b([^>]*)>',
    ).allMatches(cut)) {
      final name = t[2]!, end = t[1]!.isNotEmpty, empty = t[3]!.endsWith('/');
      if (name.startsWith('text:change')) {
        if (t.start > 0) out.write(t[0]);
      } else if (name == 'text:p' || name == 'text:h') {
        if (end) first ??= name;
        if (!end && !empty) last = name;
      } else if (end) {
        open.isEmpty ? out.write(t[0]) : open.removeLast();
      } else if (!empty) {
        open.add(t[0]!);
      }
    }
    open.forEach(out.write);
    if (first != null && last != null && first != last) {
      final end = xml.indexOf('</$last>', at);
      if (end >= 0) {
        // Um título junta-se ao parágrafo de baixo: quem fecha é o título. O
        // que há até lá não é outra exclusão, que não caberia no meio.
        out
          ..write(xml.substring(at, end))
          ..write('</$first>');
        at = end + '</$last>'.length;
      }
    }
  }
  return (out..write(xml.substring(at))).toString();
}

/// Os parágrafos inteiros que esperam para sair, na cópia ou no arquivo.
Set<String> deletedLines(String xml) {
  final out = <String>{};
  void read(String part) {
    for (final l in part.split(RegExp(r'</text:[ph]>|<text:[ph]\s[^>]*/>'))) {
      final text = odfParagraphText(l);
      if (text.trim().isNotEmpty) out.add(text);
    }
  }

  hideDeleted(xml, onCut: (_, cut) => read(cut));
  for (final m in PendingDoc._region.allMatches(xml)) {
    if (!m[2]!.contains('<text:deletion')) continue;
    read(m[2]!.replaceAll(PendingDoc._info, ''));
  }
  return out;
}

/// Um trecho do parágrafo no motor: o [para] é o de quem apaga nada (os
/// apagados também contam), e o [start] conta os comentários e o apagado.
/// [parts] são os tamanhos do texto, com um comentário entre cada dois.
typedef EnginePlace = ({int para, int start, List<int> parts});

extension on EnginePlace {
  int get length => parts.fold(parts.length - 1, (n, p) => n + p);
}

/// O que há num parágrafo além do texto.
class _Inside {
  /// Onde o texto visível está no motor: do caractere `at` em diante.
  final pieces = <({int at, int para, int offset, bool sure})>[];

  /// Os trechos por aceitar; os iguais (a, a) são um texto apagado.
  final waiting = <(int, int)>[];

  /// O id de cada um dos [waiting], na mesma ordem.
  final ids = <String>[];

  /// Uma alteração do vizinho, que só encosta neste parágrafo.
  bool above = false, below = false;
  final comments = <int>[];
}

/// Um capítulo que pode ter alterações por aceitar. Os índices de [doc] são os
/// do texto que se vê; os do motor contam também os parágrafos apagados.
class PendingDoc {
  PendingDoc._(
    this.doc,
    this.pending,
    this._first,
    this._last,
    this._inside,
    this._notes,
    this._marks,
    this._raw,
    this.where,
  );
  final ParaDoc doc;

  /// Os que têm uma alteração por aceitar.
  final List<bool> pending;

  /// O índice, no motor, do começo e do fim de cada parágrafo.
  final List<int> _first, _last;
  final List<_Inside> _inside;

  /// Os comentários de cada parágrafo, com as respostas, e se algum está
  /// aberto.
  final Map<int, ({int count, bool open})> _notes;

  /// Os parágrafos com um marcador.
  final Set<int> _marks;

  /// O estilo de cada um como está no arquivo; vazio se a marca de fim tem
  /// formatação própria.
  final List<String> _raw;

  /// O parágrafo de cada alteração, pelo id dela no arquivo.
  final Map<String, int> where;

  /// A quebra de [a] e a de [b] são trocáveis. Com outro estilo automático,
  /// mesmo que só no idioma, o motor não devolve a cara do que saiu.
  bool alike(int a, int b) => _raw[a].isNotEmpty && _raw[a] == _raw[b];

  bool hasOpenComment(int i) => _notes[i]?.open ?? false;
  int commentsIn(int i) => _notes[i]?.count ?? 0;
  bool hasMark(int i) => _marks.contains(i);

  /// Uma alteração do vizinho começa no fim deste ou acaba no começo.
  bool touched(int i) => _inside[i].above || _inside[i].below;

  /// Nada espera na ponta de [i]: o que há por aceitar no meio dele não encosta
  /// na quebra.
  bool freeStart(int i) =>
      !_inside[i].above && _inside[i].waiting.every((w) => w.$1 > 0);
  bool freeEnd(int i) {
    final length = doc.paras[i].text.runes.length;
    return !_inside[i].below && _inside[i].waiting.every((w) => w.$2 < length);
  }

  /// As alterações por aceitar do parágrafo [i], pelo id no arquivo; com um
  /// trecho, só as que encostam nele.
  Set<String> waitingIn(int i, [int? start, int length = 0]) => {
    for (final (k, w) in _inside[i].waiting.indexed)
      if (start == null || (start + length >= w.$1 && start <= w.$2))
        _inside[i].ids[k],
  };

  /// O parágrafo [i] inteiro espera, como um que acabou de entrar.
  bool allWaits(int i) {
    final length = doc.paras[i].text.runes.length;
    return _inside[i].waiting.any((w) => w.$1 == 0 && w.$2 == length);
  }

  /// Onde o motor conta o trecho do parágrafo [i]; null se ele encosta numa
  /// alteração por aceitar.
  EnginePlace? inEngine(int i, int start, int length) {
    final own = _inside[i], end = start + length;
    if (own.pieces.isEmpty ||
        own.waiting.any((w) => end >= w.$1 && start <= w.$2)) {
      return null;
    }
    // Texto só posto na beira se juntaria à alteração do vizinho.
    if (length == 0 &&
        ((own.above && start == 0) ||
            (own.below && start == doc.paras[i].text.runes.length))) {
      return null;
    }
    return _at(own, start, length);
  }

  EnginePlace? _at(_Inside own, int start, int length) {
    final from = own.pieces.lastWhere((p) => p.at <= start);
    if (!from.sure) return null;
    final cuts = [
      for (final c in own.comments)
        if (c > start && c < start + length) c,
    ];
    final parts = <int>[];
    var at = start;
    for (final c in cuts) {
      parts.add(c - at);
      at = c;
    }
    return (
      para: from.para,
      start: from.offset + start - from.at,
      parts: parts..add(start + length - at),
    );
  }

  /// O trecho do motor que vai de um lugar a outro, com o que há no meio. Para
  /// quem só marca, como um comentário; null: não cabe num parágrafo do motor.
  ({int para, int start, int length})? across(int i, int start, int length) {
    final own = _inside[i];
    if (own.pieces.isEmpty) return null;
    final from = own.pieces.lastWhere((p) => p.at <= start);
    final to = own.pieces.lastWhere((p) => p.at < start + length);
    if (!from.sure || !to.sure || from.para != to.para) return null;
    final a = from.offset + start - from.at;
    return (
      para: from.para,
      start: a,
      length: to.offset + start + length - to.at - a,
    );
  }

  /// O índice, no motor, do fim do parágrafo [i].
  int engineAt(int i) => i < 0 ? -1 : _last[i];
  int engineFrom(int i) => _first[i];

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
  static final _info = RegExp(
    r'<office:change-info(?:/>|>[\s\S]*?</office:change-info>)',
  );
  static final _emptyBlock = RegExp(r'<text:([ph])(\s[^>]*)?/>');
  static final _endBlock = RegExp(r'</text:[ph]>');
  static final _note = RegExp(
    r'<office:annotation\s[^>]*[^/>]>[\s\S]*?</office:annotation>',
  );

  /// O que ocupa no motor o mesmo que no texto lido.
  static final _odd = RegExp(
    r'<(?!/?(?:text:(?:p|h|span|a|s|tab|line-break|soft-page-break'
    r'|bookmark|bookmark-start|bookmark-end)|office:annotation-end)\b)',
  );

  /// Os tamanhos, no motor, de cada parágrafo de um texto apagado; −1: há nele
  /// algo que não se conta. [flat]: veio do meio do texto, e o último pedaço
  /// não fecha.
  static List<int> _blocks(String cut, {required bool flat}) {
    final parts = cut
        .replaceAll(_info, '')
        .replaceAll(_note, '\uFFFC')
        .replaceAllMapped(_emptyBlock, (m) => '<text:${m[1]}></text:${m[1]}>')
        .split(_endBlock);
    if (!flat && parts.length > 1) parts.removeLast();
    return [
      for (final p in parts)
        p.contains(_odd) ? -1 : odfParagraphText(p).runes.length,
    ];
  }

  factory PendingDoc.parse(String source) {
    final cuts = <String, List<int>>{};
    final xml = hideDeleted(
      source,
      // Sem a marca que o abre.
      onCut: (id, cut) =>
          cuts[id] = _blocks(cut.substring(cut.indexOf('>') + 1), flat: true),
    );
    final spans = <(int, int)>[];
    final marks = <int, List<ParaMark>>{};
    final doc = parseParagraphs(xml, spans: spans, marks: marks);
    final body = xml.indexOf('<office:text');
    for (final m in _region.allMatches(xml)) {
      final open = m[2]!.indexOf('<text:deletion');
      final id = RegExp(r'text:id="([^"]*)"').firstMatch(m[1]!)?[1];
      if (open < 0 || id == null || cuts.containsKey(id)) continue;
      final from = m[2]!.indexOf('>', open) + 1;
      final to = m[2]!.lastIndexOf('</text:deletion>');
      cuts[id] = to < from
          ? const [0]
          : _blocks(m[2]!.substring(from, to), flat: false);
    }
    final it =
        (body < 0
                ? const Iterable<RegExpMatch>.empty()
                : _mark.allMatches(xml, body))
            .iterator;
    var has = it.moveNext(), hidden = 0;
    final open = <String>{};
    // As marcas antes de [end]: true se havia alguma.
    bool take(int end) {
      var any = false;
      while (has && it.current.start < end) {
        any = true;
        final id = it.current[2]!;
        switch (it.current[1]) {
          case 'change-start':
            open.add(id);
          case 'change-end':
            open.remove(id);
          default:
            hidden += (cuts[id]?.length ?? 1) - 1;
        }
        has = it.moveNext();
      }
      return any;
    }

    final pending = <bool>[], first = <int>[], last = <int>[];
    final insides = <_Inside>[];
    final where = <String, int>{};
    final notes = <int, ({int count, bool open})>{};
    for (final (i, (start, stop)) in spans.indexed) {
      take(start);
      final p = doc.paras[i], before = {...open}, own = _Inside();
      var para = i + hidden;
      final any = take(stop);
      insides.add(own);
      last.add(i + hidden);
      if (_notesIn(xml.substring(start, stop)) case final n?) notes[i] = n;
      if (p.locked) {
        first.add(para);
        pending.add(before.isNotEmpty || any);
        continue;
      }
      final length = p.text.runes.length;
      var offset = 0, seen = 0, sure = true;
      final since = {for (final id in before) id: 0};
      void piece(int at) =>
          own.pieces.add((at: at, para: para, offset: offset, sure: sure));
      void span(
        String id,
        int a,
        int b, {
        required bool ends,
        required bool starts,
      }) {
        // Só a quebra: é do parágrafo do vizinho.
        if (a == b &&
            length > 0 &&
            (a == 0 && !starts || b == length && !ends)) {
          a == 0 ? own.above = true : own.below = true;
        } else {
          own.waiting.add((a, b));
          own.ids.add(id);
          where.putIfAbsent(id, () => i);
        }
      }

      piece(0);
      for (final (:at, :tag, :id) in marks[i] ?? const <ParaMark>[]) {
        offset += at - seen;
        seen = at;
        switch (tag) {
          case commentMark:
            own.comments.add(at);
            offset++;
          case 'text:change-start':
            since[id] = at;
            continue;
          case 'text:change-end':
            span(
              id,
              since.remove(id) ?? 0,
              at,
              starts: !before.contains(id),
              ends: true,
            );
            continue;
          default:
            where[id] = i;
            final gone = cuts[id] ?? const [-1];
            final edge = gone.length > 1 && length > 0;
            if (edge && at == length && gone.first == 0) {
              own.below = true;
              // O que se apagou vem depois deste.
              continue;
            }
            if (edge && at == 0 && gone.last == 0) {
              own.above = true;
            } else {
              own.waiting.add((at, at));
              own.ids.add(id);
            }
            if (gone.length > 1) {
              para += gone.length - 1;
              offset = 0;
              sure = true;
            }
            if (gone.last < 0) sure = false;
            offset += gone.last < 0 ? 0 : gone.last;
        }
        piece(at);
      }
      since.forEach(
        (id, a) =>
            span(id, a, length, starts: !before.contains(id), ends: false),
      );
      first.add(own.pieces.lastWhere((x) => x.at == 0).para);
      pending.add(own.waiting.isNotEmpty);
    }
    Set<int> having(String what) => {
      for (final (i, (start, stop)) in spans.indexed)
        if (xml.substring(start, stop).contains(what)) i,
    };
    return PendingDoc._(
      doc,
      pending,
      first,
      last,
      insides,
      notes,
      having('<text:bookmark'),
      [
        for (final (start, _) in spans)
          switch (odfAttrs(xml.substring(start, xml.indexOf('>', start)))) {
            {'loext:marker-style-name': _} => '',
            final a => a['text:style-name'] ?? 'Standard',
          },
      ],
      where,
    );
  }

  /// Os comentários de um parágrafo. Uma resposta segue o de cima.
  static ({int count, bool open})? _notesIn(String para) {
    final all = [
      for (final m in RegExp(r'<office:annotation\s([^>]*)>').allMatches(para))
        odfAttrs(m[1]!),
    ];
    if (all.isEmpty) return null;
    final done = {
      for (final a in all)
        if (a['loext:resolved'] == 'true') ?a['office:name'],
    };
    bool closed(Map<String, String> a) {
      for (var hops = 0; hops <= all.length; hops++) {
        if (a['loext:resolved'] == 'true' ||
            done.contains(a['loext:parent-name'])) {
          return true;
        }
        final up = all
            .where((b) => b['office:name'] == a['loext:parent-name'])
            .firstOrNull;
        if (up == null || a['loext:parent-name'] == null) return false;
        a = up;
      }
      return false;
    }

    return (count: all.length, open: !all.every(closed));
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

/// Só a marca de um espaço muda. Não se vê nem se lê: o [aiMarkup] a cola na
/// palavra, e um espaço em itálico no arquivo voltava como uma mudança vazia
/// (D-164). Ao lado de uma palavra que muda, ela vai junto.
bool _blank(Iterable<_Token> a, Iterable<_Token> b) {
  final text = a.map((t) => t.text).join();
  return text.trim().isEmpty && text == b.map((t) => t.text).join();
}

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
  parts.removeWhere(
    (p) => _blank(a.getRange(p.$1, p.$2), b.getRange(p.$3, p.$4)),
  );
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

final _lotOf = RegExp(r'^\[[^\]]*\] ?');

/// Os motivos diferentes numa linha só, com o nome do lote uma vez.
String joinedWhys(Iterable<String> whys) {
  final lot = whys.map((w) => _lotOf.firstMatch(w)?[0]).nonNulls.firstOrNull;
  final said = {
    for (final w in whys)
      if (w.replaceFirst(_lotOf, '') case final s when s.isNotEmpty) s,
  }.join('; ');
  return '${lot ?? ''}$said'.trim();
}

/// O que os [edits] mudam em [old], que passa a ser [now], cada pedaço com o
/// motivo só de quem o pediu (D-164).
List<(Hunk, String)> hunksOf(
  List<ParaRun> old,
  String now,
  List<SuggestEdit> edits,
) {
  final whole = wordHunks(old, aiRuns(now));
  if (edits.length == 1) return [for (final h in whole) (h, edits.first.why)];
  final from = aiMarkup(old);
  // Cada pedido sozinho; null: ele só se acha depois de outro.
  final own = [
    for (final e in edits)
      e.was.isEmpty || from.split(e.was).length != 2
          ? null
          : wordHunks(old, aiRuns(from.replaceFirst(e.was, e.now))),
  ];
  if (!own.contains(null)) {
    final all = [
      for (final (i, hunks) in own.indexed)
        for (final h in hunks!) (h, edits[i].why),
    ]..sort((a, b) => a.$1.start - b.$1.start);
    var apart = true;
    for (var i = 1; i < all.length; i++) {
      final up = all[i - 1].$1;
      if (up.start + up.length >= all[i].$1.start) apart = false;
    }
    List<Hunk> only(List<(Hunk, String)> l) => [for (final (h, _) in l) h];
    if (apart &&
        aiMarkup(withHunks(old, only(all))) ==
            aiMarkup(withHunks(old, whole))) {
      return all;
    }
  }
  // Os pedidos se misturam: cada pedaço leva os de quem encosta nele.
  return [
    for (final h in whole)
      (
        h,
        joinedWhys([
          for (final (i, e) in edits.indexed)
            if (own[i]?.any(
                  (o) =>
                      o.start <= h.start + h.length &&
                      h.start <= o.start + o.length,
                ) ??
                true)
              e.why,
        ]),
      ),
  ];
}

// ------------------------------------------------------------- o plano --

/// O que fazer no capítulo: [ops] para a macro, e [merge] para conferir o
/// texto depois de aceitar tudo.
typedef SuggestionPlan = ({
  String ops,
  TextMerge merge,
  int count,
  List<Asked> asked,

  /// Os comentários resolvidos que vão com os parágrafos apagados.
  int lost,
});

/// A quebra que sai com os parágrafos apagados.
enum _Side {
  above('c'),
  below('b'),
  both('d');

  const _Side(this.key);
  final String key;
}

/// O que a [run] recusa; com vários pedidos, cada um dos que não valem sozinhos.
T refusingAll<S, T>(List<S> wanted, T Function(List<S>) run) {
  try {
    return run(wanted);
  } on SuggestionRefused catch (first) {
    if (wanted.length == 1) rethrow;
    final all = <SuggestionRefused>[];
    for (final (i, w) in wanted.indexed) {
      try {
        run([w]);
      } on SuggestionRefused catch (e) {
        all.add(e.of(i + 1));
      }
    }
    // Um pedido só não vale ao lado de outro.
    if (all.every((e) => e.which != first.which)) all.insert(0, first);
    throw all.first.of(all.first.which, all.sublist(1));
  }
}

/// Lança [SuggestionRefused] se um pedido não vale: ou vão todos, ou nenhum.
///
/// [styles] são os outros estilos que o livro tem, além dos que o capítulo usa;
/// [stylesFrom], os endereços dos arquivos que têm o que falta neste.
/// Os nomes da formatação, na língua da pessoa.
typedef LookNames = ({
  String italic,
  String bold,
  String noItalic,
  String noBold,
});

/// O que muda num pedaço em que só a formatação muda ("→ itálico"); vazio: o
/// texto muda também.
String _looks(List<ParaRun> old, Hunk h, LookNames? names) {
  if (names == null) return '';
  final chars = [
    for (final r in old)
      for (final c in r.text.runes) (c, r.flags),
  ].sublist(h.start, h.start + h.length);
  final now = [
    for (final r in h.runs)
      for (final c in r.text.runes) (c, r.flags),
  ];
  if (chars.length != now.length) return '';
  var on = 0, off = 0;
  for (final (i, (c, was)) in chars.indexed) {
    if (c != now[i].$1) return '';
    on |= now[i].$2 & ~was;
    off |= was & ~now[i].$2;
  }
  final said = [
    if (on & ParaRun.italicFlag != 0) names.italic,
    if (on & ParaRun.boldFlag != 0) names.bold,
    if (off & ParaRun.italicFlag != 0) names.noItalic,
    if (off & ParaRun.boldFlag != 0) names.noBold,
  ];
  return said.isEmpty ? '' : '→ ${said.join(', ')}';
}

/// O motivo com a formatação na frente, depois do nome do lote.
String _withLook(String why, String look) {
  if (look.isEmpty) return why;
  final lot = RegExp(r'^\[[^\]]*\] ?').firstMatch(why)?[0] ?? '';
  final rest = why.substring(lot.length);
  return '$lot$look${rest.isEmpty ? '' : ' · $rest'}';
}

SuggestionPlan planSuggestions(
  PendingDoc doc,
  List<Suggestion> wanted, {
  Set<String> styles = const {},
  Iterable<String> stylesFrom = const [],
  LookNames? names,
}) {
  final paras = doc.doc.paras;
  final text = <int, String>{}; // o parágrafo trocado, como a IA o lê
  final edits = <int, List<SuggestEdit>>{}; // e os pedidos que o trocam
  final gone = <int>{};
  final added = <int, List<Para>>{};
  // O motivo de cada parágrafo mudado e de cada novo.
  final whys = <int, String>{};
  final newWhys = Map<Para, String>.identity();
  // Os que mudam só de estilo: a cópia entra, e o de antes sai.
  final restyled = <int, Para>{};
  final byOne = <int, int>{}; // o pedido que tira cada parágrafo
  var moved = 0, lost = 0;
  final asked = <Asked>[];
  String textAt(int i) => i < 0 ? '' : paras[i].text;
  final known = {
    ...styles,
    for (final p in paras)
      if (!p.locked) p.style,
  };
  for (final (n, s) in wanted.indexed) {
    Never refuse(RefusedWhy why, [int? at]) =>
        throw SuggestionRefused(at ?? s.at, why, which: n + 1);
    // Um parágrafo sai inteiro: nada pode esperar nele nem encostar.
    void leave(int k) {
      if (paras[k].locked && !doc.pending[k]) refuse(RefusedWhy.locked, k + 1);
      if (doc.pending[k] || doc.touched(k)) refuse(RefusedWhy.pending, k + 1);
      if (text.containsKey(k) || !gone.add(k)) refuse(RefusedWhy.twice, k + 1);
      if (doc.hasOpenComment(k)) refuse(RefusedWhy.comment, k + 1);
      byOne[k] = n + 1;
      lost += doc.commentsIn(k);
    }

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
        (edits[i] ??= []).add(s);
      case SuggestDelete(:final was):
        // Um vazio não tem um trecho a dizer: basta que esteja mesmo vazio.
        if (was.trim().isNotEmpty || paras[i].text.trim().isNotEmpty) {
          there(aiMarkup(paras[i].runs), was);
        }
        leave(i);
        whys[i] = s.why;
        asked.add((
          kind: AskedKind.delete,
          was: paras[i].text,
          now: '',
          above: textAt(i - 1),
          why: s.why,
        ));
      case SuggestMove(:final to, :final after, :final was):
        final last = to - 1, under = after - 1;
        if (last < i || last >= paras.length || under >= paras.length) {
          refuse(RefusedWhy.missing);
        }
        if (under < -1 || (under >= i - 1 && under <= last)) {
          refuse(RefusedWhy.place);
        }
        if (was.isEmpty || !aiMarkup(paras[i].runs).startsWith(was)) {
          refuse(RefusedWhy.notFound);
        }
        for (var k = i; k <= last; k++) {
          leave(k);
          if (doc.hasMark(k)) refuse(RefusedWhy.marked, k + 1);
          // O novo nasce com a formatação do vizinho, ou só com o estilo.
          final there = under < 0 ? 0 : under;
          if (doc.look(k) != doc.look(there) &&
              (paras[k].style == paras[there].style ||
                  !doc.look(k).contains('|[]|'))) {
            refuse(RefusedWhy.look, k + 1);
          }
          moved++;
          whys[k] = s.why;
          final copy = paras[k].withRuns(paras[k].runs);
          newWhys[copy] = s.why;
          asked.add((
            kind: AskedKind.move,
            was: paras[k].text,
            now: paras[k].text,
            above: k > i ? paras[k - 1].text : textAt(under),
            why: s.why,
          ));
          (added[under] ??= []).add(copy);
        }
      case SuggestRestyle(:final was, :final style):
        if (!known.contains(style)) refuse(RefusedWhy.style);
        if (was.isEmpty || !aiMarkup(paras[i].runs).startsWith(was)) {
          refuse(RefusedWhy.notFound);
        }
        if (paras[i].style == style) refuse(RefusedWhy.same);
        leave(i);
        if (doc.hasMark(i)) refuse(RefusedWhy.marked);
        moved++;
        whys[i] = s.why;
        final copy = restyled[i] = Para(style, paras[i].runs);
        newWhys[copy] = s.why;
        asked.add((
          kind: AskedKind.restyle,
          was: paras[i].text,
          now: style,
          above: '',
          why: s.why,
        ));
      case SuggestInsert(text: final lines, :final style):
        if (style != null && !known.contains(style)) refuse(RefusedWhy.style);
        for (final l in lines.split(RegExp(r'\r\n?|\n'))) {
          if (l.trim().isEmpty) continue;
          final p = Para(style ?? doc.commonStyle ?? 'Text body', aiRuns(l));
          (added[i] ??= []).add(p);
          newWhys[p] = s.why;
          asked.add((
            kind: AskedKind.insert,
            was: '',
            now: p.text,
            above: textAt(i),
            why: s.why,
          ));
        }
    }
  }
  if (gone.length == paras.length) {
    throw SuggestionRefused(gone.first + 1, RefusedWhy.everything);
  }
  // Os apagados seguidos saem juntos, com a quebra do lado de mesma cara. Entre
  // dois de outra, saem as duas quebras e entra uma: o ODT só guarda a cara do
  // que fica no meio (D-159). Um novo ao lado deles entra do outro lado: o
  // texto aceito é o mesmo, e as marcas não se misturam.
  bool still(int k) =>
      k >= 0 &&
      k < paras.length &&
      !(paras[k].lockedKey?.startsWith('table') ?? false);
  final runs = <int, ({int from, _Side side})>{}; // pelo último de cada um
  final movedTo = <int, int>{};
  for (var i = 0; i < paras.length; i++) {
    if (!gone.contains(i)) continue;
    final from = i;
    while (gone.contains(i + 1)) {
      i++;
    }
    final up = still(from - 1) && doc.freeEnd(from - 1);
    final down = still(i + 1) && doc.freeStart(i + 1);
    final _Side side;
    if (up && doc.alike(i, from - 1)) {
      side = _Side.above;
    } else if (down && doc.alike(from, i + 1)) {
      side = _Side.below;
    } else if (up && down) {
      side = _Side.both;
    } else if (up && doc.look(i) == doc.look(from - 1)) {
      side = _Side.above;
    } else if (down && doc.look(from) == doc.look(i + 1)) {
      side = _Side.below;
    } else {
      throw SuggestionRefused(
        from + 1,
        RefusedWhy.neighbours,
        which: byOne[from] ?? 0,
      );
    }
    runs[i] = (from: from, side: side);
    for (var k = from; k <= i; k++) {
      movedTo[k] = side == _Side.above ? i : from - 1;
    }
    if (side == _Side.above) movedTo[from - 1] = i;
  }
  final inserts = <int, List<Para>>{};
  for (var i = -1; i < paras.length; i++) {
    final here = [...?added[i], ?restyled[i + 1]];
    if (here.isNotEmpty) (inserts[movedTo[i] ?? i] ??= []).addAll(here);
  }
  final lines = <String>[];
  var said = '';
  // O motivo vale para as linhas seguintes, até outro.
  void because(String why) {
    if (why == said) return;
    said = why;
    lines.add('M;${basicHex(why)}');
  }

  for (final s in stylesFrom) {
    lines.add('S;${basicHex(s)}');
  }
  final ops = <ParaOp>[];
  for (var i = paras.length - 1; i >= -1; i--) {
    final engine = doc.engineAt(i);
    if (runs[i] case (:final from, :final side)) {
      because(
        [for (var k = from; k <= i; k++) ?whys[k]]
            .firstWhere((w) => w.isNotEmpty, orElse: () => ''),
      );
      lines.add('D;${doc.engineFrom(from)};$engine;${side.key}');
    }
    if (gone.contains(i)) {
      ops.add((kind: ParaOpKind.delete, at: i, para: null));
    } else if (text[i] case final now?) {
      final old = paras[i].runs;
      final pieces = hunksOf(old, now, edits[i]!);
      final hunks = [for (final p in pieces) p.$1];
      final next = withHunks(old, hunks);
      EnginePlace place(int at, int length) =>
          doc.inEngine(i, at, length) ??
          (throw SuggestionRefused(
            i + 1,
            RefusedWhy.pending,
            which:
                1 + wanted.indexWhere((w) => w is SuggestEdit && w.at == i + 1),
          ));
      for (final (at, length, marks) in _kept(old, hunks, next)) {
        final e = place(at, length);
        lines.add('F;${e.para};${e.start};${e.length};$marks');
      }
      for (final (h, why) in pieces.reversed) {
        because(_withLook(why, _looks(old, h, names)));
        final e = place(h.start, h.length);
        lines.add(
          'E;${e.para};${e.start};${e.parts.join(':')}'
          '${_runs(h.runs, from: h.ref)}',
        );
      }
      if (hunks.isNotEmpty) {
        ops.add((
          kind: ParaOpKind.replace,
          at: i,
          para: paras[i].withRuns(next),
        ));
        asked.add((
          kind: AskedKind.edit,
          // Com as marcas: a mudança pode ser só a formatação.
          was: aiMarkup(old),
          now: aiMarkup(next),
          above: textAt(i - 1),
          why: joinedWhys(edits[i]!.map((e) => e.why)),
        ));
      }
    }
    for (final p in inserts[i] ?? const <Para>[]) {
      because(newWhys[p] ?? '');
      lines.add('I;$engine;${basicHex(p.style)}${_runs(p.runs, from: 0)}');
      ops.add((kind: ParaOpKind.insertAfter, at: i, para: p));
    }
  }
  return (
    ops: lines.join('|'),
    merge: TextMerge(ops, conflict: false),
    // Um movido e uma troca de estilo são duas marcas e uma mudança só.
    count: ops.length - moved,
    asked: asked,
    lost: lost,
  );
}

/// O parágrafo que fica com uma marca só (todo em itálico) a passa, no ODT, ao
/// texto que sai dele: os trechos sem ela a dizem antes (início, tamanho, marcas).
List<(int, int, String)> _kept(
  List<ParaRun> old,
  List<Hunk> hunks,
  List<ParaRun> next,
) {
  if (next.length != 1 || next.first.flags == 0) return const [];
  final out = <(int, int, String)>[];
  var at = 0;
  for (final r in old) {
    final length = r.text.runes.length, lacks = next.first.flags & ~r.flags;
    if (lacks != 0 && hunks.any((h) => h.start < at + length)) {
      out.add((at, length, lacks.toRadixString(16)));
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

// ---------------------------------------------------------- os comentários --

/// Um comentário da IA no parágrafo [at]; em [quote], só no trecho.
typedef Remark = ({int at, String? quote, String text});

/// As linhas da macro `Comentar`. Nada do texto muda.
String planRemarks(PendingDoc doc, List<Remark> wanted) {
  final paras = doc.doc.paras;
  final out = <(int, int, String)>[];
  for (final (n, r) in wanted.indexed) {
    Never refuse(RefusedWhy why) =>
        throw SuggestionRefused(r.at, why, which: n + 1);
    final i = r.at - 1, quote = r.quote;
    if (i < 0 || i >= paras.length) refuse(RefusedWhy.missing);
    if (paras[i].text.trim().isEmpty) refuse(RefusedWhy.empty);
    var para = doc.engineFrom(i), start = 0, length = 0;
    if (paras[i].locked) {
      if (quote != null || paras[i].lockedKey!.startsWith('table:')) {
        refuse(RefusedWhy.locked);
      }
    } else if (quote != null) {
      final text = paras[i].text;
      final said = aiRuns(quote).map((r) => r.text).join();
      final at = said.isEmpty ? -1 : text.indexOf(said);
      if (at < 0) refuse(RefusedWhy.notFound);
      if (text.indexOf(said, at + 1) >= 0) refuse(RefusedWhy.ambiguous);
      final place = doc.across(
        i,
        text.substring(0, at).runes.length,
        said.runes.length,
      );
      if (place == null) refuse(RefusedWhy.pending);
      (:para, :start, :length) = place;
    }
    out.add((para, start, '$para;$start;$length;${basicHex(r.text)}'));
  }
  // De trás para a frente: um não muda o lugar do outro.
  out.sort((a, b) => a.$1 != b.$1 ? b.$1 - a.$1 : b.$2 - a.$2);
  return [for (final o in out) o.$3].join('|');
}

// ------------------------------------------------------- a conferência --

/// Os marcadores e os comentários de [xml], que a troca não pode perder. O
/// motor refaz os do sumário dele.
({Set<String> marks, int comments}) keepsakes(String xml) => (
  marks: {
    for (final m in RegExp(
      r'<text:bookmark(?:-start)?\s[^>]*?text:name="([^"]*)"',
    ).allMatches(xml))
      if (!m[1]!.startsWith('__RefHeading')) m[1]!,
  },
  comments: RegExp(r'<office:annotation\s').allMatches(xml).length,
);

final _note = RegExp(
  r'<office:annotation\s[^>]*[^/>]>[\s\S]*?</office:annotation>|<office:annotation-end\s[^>]*>',
);

/// O texto lido sem os comentários: pôr um não muda mais nada.
ParaDoc withoutRemarks(String xml) =>
    parseParagraphs(xml.replaceAll(_note, ''));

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
