// As alterações da Revisão como a pessoa as lê (D-158), em contas puras: o
// motor dá cada pedaço com o trecho cortado ("Ele se ...arulho"); a cópia do
// documento tem o texto inteiro e diz o que foi movido. Aqui os dois casam, a
// exclusão e a inserção vizinhas viram uma troca, e as duas pontas de um texto
// movido viram uma alteração só.
import 'dart:ui';

import 'package:psito_quill_book/odf_text.dart' show odfAttrs, odfUnescape;

import '../kit/quill_kit.dart';

enum ReviewKind { insert, delete, swap, move, format, other }

/// O texto de uma alteração, lido da cópia. Um trecho grande fica só com o
/// começo ([text]) e o fim ([tail]): a lista não guarda o capítulo de novo.
class ReviewText {
  const ReviewText({
    required this.kind,
    this.text = '',
    this.tail = '',
    this.words = 0,
    this.moveId,
    this.touches = false,
  });

  static const limit = 400, tailLength = 24;

  final TrackedChangeKind kind;
  final String text, tail;
  final int words;

  /// O número do par de um texto movido (o LibreOffice o acha sozinho).
  final int? moveId;

  /// Começa onde a anterior acaba, sem nada entre as duas.
  final bool touches;

  bool get cut => text.length >= limit;
}

/// O que a pessoa decide de uma vez: um ou mais pedaços do motor.
class ReviewItem {
  ReviewItem({
    required this.kind,
    required this.changes,
    this.removed = '',
    this.added = '',
    this.words = 0,
  });

  final ReviewKind kind;

  /// Os pedaços, com o que a pessoa vai ver primeiro na frente.
  final List<TrackedChange> changes;

  /// O texto que sai e o que entra. Num movido e numa formatação, o [added] é
  /// o texto em questão.
  final String removed, added;

  /// As palavras do trecho maior; 0: não se sabe.
  final int words;

  TrackedChange get lead => changes.first;

  /// O número que o motor dá ao primeiro pedaço, que não muda com os outros.
  int get id => lead.index;
  String get author => lead.author;
  DateTime? get date => lead.date;

  /// "Atributos modificados": só na formatação e no que não tem tipo. Uma troca
  /// de estilo (D-159) são uma exclusão e uma inserção, e o motivo a diz.
  String get note =>
      (kind == ReviewKind.format || kind == ReviewKind.other) &&
          changes.length == 1
      ? lead.description
      : '';

  /// O nome do lote e o motivo: a IA pode juntar várias sugestões num nome
  /// (D-159), que vai no começo do motivo, "[artigos] falta o artigo".
  late final (String, String) _said = () {
    // O motor acrescenta uma quebra ao gravar.
    final all = lead.comment.trim();
    final m = isAiAuthor(author) ? _lot.firstMatch(all) : null;
    return m == null ? ('', all) : (m[1]!, all.substring(m.end).trim());
  }();
  static final _lot = RegExp(r'^\[([^\]\n]{1,40})\]');

  /// Vazio: não é de um lote.
  String get lot => _said.$1;
  String get comment => _said.$2;

  bool contains(Offset twips) =>
      changes.any((c) => c.range.any((r) => r.contains(twips)));
}

/// A linha em que [range] começa: o motor não a manda primeiro.
Rect? startOf(List<Rect> range) => range.isEmpty
    ? null
    : range.reduce(
        (a, b) => (a.top - b.top).abs() > 20
            ? (a.top < b.top ? a : b)
            : (a.left <= b.left ? a : b),
      );

Rect? _endOf(List<Rect> range) => range.isEmpty
    ? null
    : range.reduce(
        (a, b) => (a.top - b.top).abs() > 20
            ? (a.top > b.top ? a : b)
            : (a.right >= b.right ? a : b),
      );

// ------------------------------------------------------- a cópia --

final _region = RegExp(
  r'<text:changed-region\s([^>]*)>([\s\S]*?)</text:changed-region>',
);
final _moveId = RegExp(r'<loext:move-id>\s*(\d+)');
final _token = RegExp(
  r'<office:annotation[\s>][\s\S]*?</office:annotation>'
  r'|<text:note[\s>][\s\S]*?</text:note>'
  r'|<office:binary-data[\s\S]*?</office:binary-data>'
  r'|<(/?)([\w:.-]+)([^>]*)>|([^<]+)',
);

class _Buffer {
  final out = StringBuffer();
  var touches = false;
}

/// O texto de cada alteração da cópia, na ordem do documento (a do motor).
List<ReviewText> parseReviewTexts(String xml) {
  final from = xml.indexOf('<text:tracked-changes');
  final to = from < 0 ? -1 : xml.indexOf('</text:tracked-changes>', from);
  if (to < 0) return const [];
  final regions = [
    for (final m in _region.allMatches(xml.substring(from, to)))
      (id: odfAttrs(m[1]!)['text:id'] ?? '', body: m[2]!),
  ];
  if (regions.isEmpty) return const [];

  final done = <String, _Buffer>{}, open = <String, _Buffer>{};
  // Numa cópia que esconde as alterações, o texto apagado mora na região.
  final hidden = {
    for (final r in regions)
      if (r.body.contains('<text:deletion')) r.id: r.body,
  };
  var inside = 0, clean = false;
  void write(String s) {
    clean = false;
    for (final b in open.values) {
      b.out.write(s);
    }
  }

  void walk(String source, int start, int end) {
    for (final m in _token.allMatches(source, start)) {
      if (m.start >= end) break;
      final tag = m[2];
      if (tag == null) {
        final raw = m[4];
        if (raw != null && inside > 0) {
          write(odfUnescape(raw).replaceAll(RegExp(r'\s+'), ' '));
        }
        continue;
      }
      final closing = m[1]!.isNotEmpty, empty = m[3]!.endsWith('/');
      switch (tag) {
        case 'text:p' || 'text:h':
          if (closing) inside--;
          if (!closing && !empty) inside++;
          if (closing || empty) write('\n');
        case 'text:s':
          write(' ' * (int.tryParse(odfAttrs(m[3]!)['text:c'] ?? '') ?? 1));
        case 'text:tab' || 'text:line-break':
          write(' ');
        case 'text:change-start':
          open[odfAttrs(m[3]!)['text:change-id'] ?? ''] = _Buffer()
            ..touches = clean;
        case 'text:change-end':
          final id = odfAttrs(m[3]!)['text:change-id'] ?? '';
          if (open.remove(id) case final b?) done[id] = b;
          clean = true;
        case 'text:change':
          final id = odfAttrs(m[3]!)['text:change-id'] ?? '';
          final body = hidden[id];
          if (body == null) continue;
          final outer = Map.of(open), was = inside, touches = clean;
          open
            ..clear()
            ..[id] = _Buffer();
          inside = 0;
          final info = body.indexOf('</office:change-info>');
          walk(body, info < 0 ? 0 : info, body.length);
          final b = open[id]!;
          final text = b.out.toString();
          // O último parágrafo da região não acaba ali: é o pedaço da linha.
          done[id] = _Buffer()
            ..out.write(
              text.endsWith('\n') ? text.substring(0, text.length - 1) : text,
            )
            ..touches = touches;
          open
            ..clear()
            ..addAll(outer);
          inside = was;
          clean = true;
      }
    }
  }

  final end = xml.indexOf('</office:text>', to);
  walk(xml, to, end < 0 ? xml.length : end);

  return [
    for (final r in regions)
      () {
        final b = done[r.id] ?? open[r.id];
        final text = b?.out.toString() ?? '';
        return ReviewText(
          kind: r.body.contains('<text:insertion')
              ? TrackedChangeKind.insert
              : r.body.contains('<text:deletion')
              ? TrackedChangeKind.delete
              : TrackedChangeKind.format,
          text: text.length > ReviewText.limit
              ? text.substring(0, ReviewText.limit)
              : text,
          tail: text.length > ReviewText.tailLength
              ? text.substring(text.length - ReviewText.tailLength)
              : text,
          words: RegExp(r'\S+').allMatches(text).length,
          // O 0 e o 1 do LibreOffice não são um par.
          moveId: switch (int.tryParse(_moveId.firstMatch(r.body)?[1] ?? '')) {
            final n? when n > 1 => n,
            _ => null,
          },
          touches: b?.touches ?? false,
        );
      }(),
  ];
}

// ------------------------------------------- casar com o motor --

/// O trecho que o motor mostra em “aspas”; null: a descrição não tem um.
String? snippetOf(String description) {
  final a = description.indexOf('“'), b = description.lastIndexOf('”');
  return a < 0 || b <= a ? null : description.substring(a + 1, b);
}

String _tight(String s) => s.replaceAll(RegExp(r'\s+'), '');

bool _fits(TrackedChange c, ReviewText t) {
  if (c.kind != t.kind) return c.kind == TrackedChangeKind.other;
  final snippet = snippetOf(c.description);
  if (snippet == null) return true;
  final whole = _tight(t.text);
  if (_tight(snippet) == whole) return true;
  final dots = snippet.indexOf('...');
  return dots >= 0 &&
      whole.startsWith(_tight(snippet.substring(0, dots))) &&
      _tight(t.tail).endsWith(_tight(snippet.substring(dots + 3)));
}

/// O texto de cada alteração do motor; null: a cópia ainda não a tem.
List<ReviewText?> matchReviewTexts(
  List<TrackedChange> changes,
  List<ReviewText> texts,
) {
  final out = List<ReviewText?>.filled(changes.length, null);
  var next = 0;
  for (var i = 0; i < changes.length; i++) {
    for (var k = next; k < texts.length; k++) {
      if (!_fits(changes[i], texts[k])) continue;
      out[i] = texts[k];
      next = k + 1;
      break;
    }
  }
  return out;
}

/// Falta à cópia algum trecho que o motor cortou.
bool reviewNeedsCopy(List<TrackedChange> changes, List<ReviewText> texts) {
  final found = matchReviewTexts(changes, texts);
  for (var i = 0; i < changes.length; i++) {
    if (found[i] == null &&
        (snippetOf(changes[i].description)?.contains('...') ?? false)) {
      return true;
    }
  }
  return false;
}

bool _meets(TrackedChange a, TrackedChange b) {
  final end = _endOf(a.range), start = startOf(b.range);
  return end != null &&
      start != null &&
      (end.top - start.top).abs() <= 20 &&
      (end.right - start.left).abs() <= 30;
}

/// As alterações do motor, na ordem do texto, como a pessoa as decide.
/// Vários parágrafos movidos juntos são uma decisão só: o motor dá uma marca
/// por parágrafo e deixa à parte a quebra de linha que sobra.
List<ReviewItem> _joinMoves(
  List<TrackedChange> changes,
  List<ReviewText?> found,
  List<ReviewItem> items,
) {
  if (!items.any((r) => r.kind == ReviewKind.move)) return items;
  final place = {for (final (i, c) in changes.indexed) c.index: i};
  // A última marca desse tipo, na ordem do texto.
  int? at(ReviewItem r, TrackedChangeKind kind) {
    int? last;
    for (final c in r.changes) {
      final i = place[c.index]!;
      if (c.kind == kind && (last == null || i > last)) last = i;
    }
    return last;
  }

  bool follows(int? a, int? b) =>
      a != null && b == a + 1 && (found[b!]?.touches ?? false);
  bool same(ReviewItem a, ReviewItem b) =>
      a.lead.author == b.lead.author && a.comment == b.comment;
  bool blank(ReviewItem r) =>
      r.changes.length == 1 &&
      (r.kind == ReviewKind.delete || r.kind == ReviewKind.insert) &&
      r.words == 0 &&
      '${r.removed}${r.added}'.trim().isEmpty;
  ReviewItem join(ReviewItem move, ReviewItem more, {bool text = true}) =>
      ReviewItem(
        kind: ReviewKind.move,
        changes: [...move.changes, ...more.changes],
        added: text ? '${move.added.trimRight()}\n${more.added}' : move.added,
        words: move.words + (text ? more.words : 0),
      );

  final out = <ReviewItem>[];
  for (final r in items) {
    // Os que podem crescer com este: o par dele fica em outro lugar da lista.
    final k = out.lastIndexWhere(
      (m) =>
          same(m, r) &&
          (m.kind == ReviewKind.move
              ? r.kind == ReviewKind.move
                    ? TrackedChangeKind.values
                          .where(
                            (t) =>
                                t == TrackedChangeKind.insert ||
                                t == TrackedChangeKind.delete,
                          )
                          .every((t) => follows(at(m, t), at(r, t)))
                    : blank(r) &&
                          follows(at(m, r.lead.kind), place[r.lead.index])
              : r.kind == ReviewKind.move &&
                    blank(m) &&
                    r.changes.any(
                      (c) =>
                          c.kind == m.lead.kind &&
                          follows(place[m.lead.index], place[c.index]),
                    )),
    );
    if (k < 0) {
      out.add(r);
    } else if (out[k].kind == ReviewKind.move) {
      out[k] = join(out[k], r, text: r.kind == ReviewKind.move);
    } else {
      out[k] = join(r, out[k], text: false);
    }
  }
  return out;
}

int? _movedPair(List<TrackedChange> changes, List<ReviewText?> found, int i) {
  const ways = {TrackedChangeKind.insert, TrackedChangeKind.delete};
  final a = found[i], kind = changes[i].kind;
  if (a == null || a.words < 2 || !ways.contains(kind)) return null;
  for (var k = i + 1; k < changes.length; k++) {
    final b = found[k];
    if (b != null &&
        b.moveId == null &&
        changes[k].kind != kind &&
        ways.contains(changes[k].kind) &&
        changes[k].author == changes[i].author &&
        b.words == a.words &&
        b.text == a.text &&
        b.tail == a.tail) {
      return k;
    }
  }
  return null;
}

/// As marcas coladas que são uma decisão só (D-159), a partir da [i]: um texto
/// com um comentário no meio, que o motor apaga em pedaços; um parágrafo que sai
/// com as duas quebras e deixa uma; e o mesmo texto que sai e entra, com outro
/// estilo ou outra letra. null: é outro caso.
(ReviewItem, int)? _glued(
  List<TrackedChange> changes,
  List<ReviewText?> found,
  int i,
) {
  final a = changes[i];
  bool more(int k) =>
      k < changes.length &&
      (found[k]?.touches ?? false) &&
      changes[k].author == a.author &&
      changes[k].comment == a.comment;
  if (found[i] == null || !more(i + 1)) return null;
  final sides = {
    TrackedChangeKind.insert: <int>[],
    TrackedChangeKind.delete: <int>[],
  };
  var k = i;
  while (k == i || more(k)) {
    final side = sides[changes[k].kind];
    if (side == null) break;
    // A mesma ponta de novo, depois da outra: já é a alteração seguinte.
    if (side.isNotEmpty && side.last != k - 1) break;
    side.add(k);
    k++;
  }
  final gone = sides[TrackedChangeKind.delete]!;
  final put = sides[TrackedChangeKind.insert]!;
  if (gone.isEmpty || put.isEmpty) return null;
  String join(List<int> at) => [for (final n in at) found[n]!.text].join();
  int words(List<int> at) => at.fold(0, (sum, n) => sum + found[n]!.words);
  final out = join(gone), into = join(put);
  final plain = into.trim().isEmpty, same = out.trim() == into.trim();
  if (out.trim().isEmpty) return null;
  // Uma troca comum, de um pedaço por um, e um texto movido seguem o caminho de
  // sempre.
  if (!same &&
      (gone.length == 1 && !plain ||
          [...gone, ...put].any((n) => found[n]!.moveId != null))) {
    return null;
  }
  final all = [...gone, ...put]..sort();
  return (
    ReviewItem(
      kind: plain
          ? ReviewKind.delete
          : same
          ? ReviewKind.format
          : ReviewKind.swap,
      changes: [for (final n in all) changes[n]],
      removed: same ? '' : out,
      added: plain ? '' : into,
      words: plain ? words(gone) : words(put),
    ),
    k - i,
  );
}

List<ReviewItem> reviewItems(
  List<TrackedChange> changes,
  List<ReviewText> texts,
) {
  final found = matchReviewTexts(changes, texts);
  String textOf(int i) =>
      found[i]?.text ??
      (snippetOf(changes[i].description) ?? '').replaceFirst('...', '…');
  int wordsOf(int i) => found[i]?.words ?? 0;

  final out = <ReviewItem>[];
  final used = <int>{};
  for (var i = 0; i < changes.length; i++) {
    if (used.contains(i)) continue;
    final c = changes[i];
    if (_glued(changes, found, i) case (final item, final count)?
        when !Iterable.generate(count, (n) => i + n).any(used.contains)) {
      used.addAll(Iterable.generate(count, (n) => i + n));
      out.add(item);
      continue;
    }
    // O motor não reconhece o movimento de um parágrafo curto: o mesmo texto
    // sai de um lugar e entra em outro, da mesma pessoa.
    final pair = found[i]?.moveId == null
        ? _movedPair(changes, found, i)
        : null;
    if (found[i]?.moveId ?? pair case final move?) {
      final all = [
        if (pair != null) ...[
          i,
          pair,
        ] else
          for (var k = i; k < changes.length; k++)
            if (found[k]?.moveId == move) k,
      ];
      // O destino primeiro: é onde a pessoa lê o texto.
      final lead = all.firstWhere(
        (k) => changes[k].kind == TrackedChangeKind.insert,
        orElse: () => all.first,
      );
      used.addAll(all);
      out.add(
        ReviewItem(
          kind: ReviewKind.move,
          changes: [
            changes[lead],
            for (final k in all)
              if (k != lead) changes[k],
          ],
          added: textOf(lead),
          words: wordsOf(lead),
        ),
      );
      continue;
    }
    final k = i + 1;
    if (k < changes.length &&
        found[k]?.moveId == null &&
        c.author == changes[k].author &&
        {c.kind, changes[k].kind}.containsAll(const [
          TrackedChangeKind.insert,
          TrackedChangeKind.delete,
        ]) &&
        ((found[i] != null && (found[k]?.touches ?? false)) ||
            _meets(c, changes[k]))) {
      final out_ = c.kind == TrackedChangeKind.delete ? i : k;
      final in_ = out_ == i ? k : i;
      used.add(k);
      // O mesmo texto sai e entra: só a formatação muda. Um trecho curto não
      // espera a cópia.
      final same = textOf(out_) == textOf(in_) && !textOf(in_).contains('…');
      out.add(
        ReviewItem(
          kind: same ? ReviewKind.format : ReviewKind.swap,
          changes: [c, changes[k]],
          removed: same ? '' : textOf(out_),
          added: textOf(in_),
          words: wordsOf(in_) > wordsOf(out_) ? wordsOf(in_) : wordsOf(out_),
        ),
      );
      continue;
    }
    final gone = c.kind == TrackedChangeKind.delete;
    out.add(
      ReviewItem(
        kind: switch (c.kind) {
          TrackedChangeKind.insert => ReviewKind.insert,
          TrackedChangeKind.delete => ReviewKind.delete,
          TrackedChangeKind.format => ReviewKind.format,
          TrackedChangeKind.other => ReviewKind.other,
        },
        changes: [c],
        removed: gone ? textOf(i) : '',
        added: gone ? '' : textOf(i),
        words: wordsOf(i),
      ),
    );
  }
  return _joinMoves(changes, found, out);
}

/// O nome do programa como a pessoa o conhece: o aplicativo do Claude se
/// apresenta com o nome do conector ("local-agent-mode-psito-quill").
String aiProgramName(String program) {
  final p = program.toLowerCase();
  if (p.startsWith('claude-code')) return 'Claude Code';
  if (p.startsWith('local-agent-mode') || p.startsWith('claude-ai')) {
    return 'Claude';
  }
  return program;
}

final _aiAuthor = RegExp(r'^(?:IA|AI)(?: \(.*\))?$');

/// Quem assina é uma IA pelo Quill.
bool isAiAuthor(String author) => _aiAuthor.hasMatch(author);

/// O autor de uma sugestão assinada antes do [aiProgramName].
String reviewAuthor(String author) => author.replaceFirstMapped(
  RegExp(r'^(IA|AI) \((.+)\)$'),
  (m) => '${m[1]} (${aiProgramName(m[2]!)})',
);

/// Os lotes da lista, na ordem do texto, com as alterações de cada um.
Map<String, List<ReviewItem>> reviewLots(List<ReviewItem> items) {
  final out = <String, List<ReviewItem>>{};
  for (final r in items) {
    if (r.lot.isNotEmpty) (out[r.lot] ??= []).add(r);
  }
  return out;
}
