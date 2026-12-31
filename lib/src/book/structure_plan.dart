// Um plano de reorganização do livro (D-165): os passos que alguém propôs, o
// livro que sai deles, e o que muda na árvore. Tudo puro: o plano se confere e
// se mostra sem tocar em nada; quem o aplica é o `structure_apply.dart`.
//
// Os passos valem na ordem, cada um sobre o livro que o anterior deixou. O que
// um passo cria ganha um apelido (`ref`), e os seguintes o usam como um id.
import 'dart:convert';
import 'dart:typed_data';

import 'beats.dart' show addBeat;
import 'book.dart';

enum PlanAction {
  move('mover'),
  newPart('criar_parte'),
  newChapter('criar_capitulo'),
  rename('renomear'),
  toDrafts('para_rascunhos'),
  split('partir'),
  merge('fundir'),
  dropPart('desfazer_parte');

  const PlanAction(this.key);
  final String key;
}

/// O passo [step] (a partir de 1) não vale. O [why] é para quem propôs.
class PlanRefused implements Exception {
  const PlanRefused(this.step, this.why);
  final int step;
  final String why;
}

class PlanStep {
  const PlanStep(
    this.action, {
    this.ids = const [],
    this.title = '',
    this.ref = '',
    this.after,
    this.before,
    this.part,
    this.beats = const [],
    this.synopsis = '',
    this.paragraph = 0,
    this.opening = '',
  });
  final PlanAction action;

  /// Os que o passo toca. Em [PlanAction.merge], o que fica e o que entra nele.
  final List<String> ids;
  final String title, ref, synopsis, opening;

  /// O lugar: depois ou antes de um, ou no fim de uma parte.
  final String? after, before, part;
  final List<String> beats;

  /// Em [PlanAction.split], o primeiro parágrafo do capítulo novo (a partir de
  /// 1), que começa por [opening].
  final int paragraph;

  static const maxSteps = 100, maxTitle = 200, maxBeats = 100, maxBeat = 500;

  /// Lança [PlanRefused].
  static List<PlanStep> parse(Object? list) {
    if (list is! List<Object?> || list.isEmpty || list.length > maxSteps) {
      throw const PlanRefused(0, '`passos` pede uma lista, de 1 a $maxSteps.');
    }
    return [for (final (i, j) in list.indexed) _one(i + 1, j)];
  }

  static PlanStep _one(int n, Object? j) {
    Never bad(String why) => throw PlanRefused(n, why);
    if (j is! Map<String, Object?>) bad('pede um objeto.');
    final action = PlanAction.values
        .where((a) => a.key == j['acao'])
        .firstOrNull;
    if (action == null) {
      bad(
        '`acao` pede ${[for (final a in PlanAction.values) '"${a.key}"'].join(', ')}.',
      );
    }
    String text(String key, [int max = maxTitle]) => switch (j[key]) {
      null => '',
      final String s when s.length <= max => planLine(s),
      _ => bad('`$key` pede um texto de até $max caracteres.'),
    };
    String? id(String key) => switch (j[key]) {
      null => null,
      final String s when s.isNotEmpty && s.length <= 100 => s,
      _ => bad('`$key` pede um id.'),
    };
    List<String> texts(String key, int max, int each) => switch (j[key]) {
      null => const [],
      final List<Object?> l
          when l.length <= max &&
              l.every((s) => s is String && s.trim().isNotEmpty) &&
              l.every((s) => (s! as String).length <= each) =>
        [for (final s in l) planLine(s! as String)],
      _ => bad('`$key` pede uma lista de até $max textos.'),
    };
    final chapters = texts('capitulos', 500, 100);
    final one = id('id') ?? id('capitulo');
    final after = id('depois_de'), before = id('antes_de'), part = id('parte');
    if ([after, before, part].nonNulls.length > 1) {
      bad('diga um lugar só: `depois_de`, `antes_de` ou `parte`.');
    }
    final title = text('titulo');
    final ids = <String>[?one, ...chapters];
    if (ids.toSet().length != ids.length) bad('um id aparece duas vezes.');
    final placed = after != null || before != null || part != null;
    switch (action) {
      case PlanAction.move:
        if (ids.isEmpty) bad('falta o `id` ou os `capitulos` a mover.');
        if (!placed) bad('falta o lugar: `depois_de`, `antes_de` ou `parte`.');
      case PlanAction.newPart || PlanAction.newChapter || PlanAction.rename:
        if (title.isEmpty) bad('falta o `titulo`.');
        if (action == PlanAction.rename && ids.length != 1) {
          bad('falta o `id` do que muda de nome.');
        }
        if (action == PlanAction.newPart && part != null) {
          bad('uma parte não fica dentro de outra.');
        }
      case PlanAction.toDrafts || PlanAction.dropPart:
        if (ids.length != 1) bad('falta o `id`, um só.');
      case PlanAction.split:
        if (ids.length != 1) bad('falta o `capitulo`, um só.');
        if (title.isEmpty) bad('falta o `titulo` do capítulo novo.');
        final at = j['paragrafo'];
        if (at is! int || at < 2) {
          bad('`paragrafo` pede o primeiro do capítulo novo, a partir de 2.');
        }
        if (text('antes', 500).isEmpty) {
          bad('falta o `antes`, o começo desse parágrafo.');
        }
      case PlanAction.merge:
        if (one == null || id('com') == null) {
          bad('faltam o `capitulo` e o `com`, o seguinte, que entra nele.');
        }
    }
    return PlanStep(
      action,
      ids: [...ids, if (action == PlanAction.merge) id('com')!],
      title: title,
      ref: text('ref', 100),
      after: after,
      before: before,
      part: part,
      beats: texts('batidas', maxBeats, maxBeat),
      synopsis: text('sinopse', 2000),
      paragraph: action == PlanAction.split ? j['paragrafo']! as int : 0,
      opening: text('antes', 500),
    );
  }
}

String planLine(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

/// O que o plano pede dos arquivos, na ordem: a árvore sozinha não basta.
sealed class PlanWork {
  const PlanWork(this.id);

  /// O capítulo novo, ou o que muda.
  final String id;
}

class CreateWork extends PlanWork {
  const CreateWork(super.id);
}

class SplitWork extends PlanWork {
  const SplitWork(super.id, this.fresh, this.step);

  /// O capítulo que nasce com o fim dele.
  final String fresh;
  final PlanStep step;
}

class MergeWork extends PlanWork {
  const MergeWork(super.id, this.gone);

  /// O que entra no fim dele e sai do livro.
  final String gone;
}

class DraftWork extends PlanWork {
  const DraftWork(super.id);
}

/// O livro depois do plano, e o trabalho nos arquivos. Os capítulos novos não
/// têm arquivo ainda.
typedef Planned = ({Book book, List<PlanWork> work});

Book cloneBook(Book b) =>
    Book.fromJson(jsonDecode(jsonEncode(b.toJson())) as Map<String, Object?>);

/// Os [steps] sobre uma cópia de [now]. O [newId] dá o id de cada nó novo, na
/// ordem dos passos. Lança [PlanRefused].
Planned planBook(
  Book now,
  List<PlanStep> steps, {
  required String Function(Book book) newId,
}) {
  final book = cloneBook(now);
  final refs = <String, String>{};
  final work = <PlanWork>[];
  // Vazio, ou com o texto mexido por este plano.
  final blank = <String>{}, changed = <String>{};
  for (final (i, s) in steps.indexed) {
    Never bad(String why) => throw PlanRefused(i + 1, why);
    BookNode node(String id) =>
        book.find(refs[id] ?? id)?.$1 ??
        bad(
          'nada no livro tem o id $id neste ponto do plano. Veja em '
          '`estrutura`.',
        );
    BookNode chapter(String id) {
      final n = node(id);
      return n.isPart ? bad('$id é uma parte, e não um capítulo.') : n;
    }

    void place(List<BookNode> nodes) {
      final target = switch ((s.after, s.before)) {
        (final String a, _) => node(a),
        (_, final String b) => node(b),
        _ => null,
      };
      if (target != null && nodes.contains(target)) {
        bad('o lugar é um dos que se movem.');
      }
      final part = s.part == null ? null : node(s.part!);
      if (part != null && !part.isPart) bad('${s.part} não é uma parte.');
      for (final n in nodes) {
        book.find(n.id)?.$2.remove(n);
      }
      final List<BookNode> list;
      final int at;
      if (target != null) {
        list = book.find(target.id)!.$2;
        at = list.indexOf(target) + (s.after != null ? 1 : 0);
      } else if (part != null) {
        list = part.children;
        at = list.length;
      } else {
        // O fim do livro: dentro da última parte, se ele acaba numa.
        final last = book.nodes.lastOrNull;
        list = nodes.any((n) => n.isPart) || last == null || !last.isPart
            ? book.nodes
            : last.children;
        at = list.length;
      }
      if (nodes.any((n) => n.isPart) && !identical(list, book.nodes)) {
        bad('uma parte não fica dentro de outra.');
      }
      list.insertAll(at, nodes);
    }

    BookNode born(BookNodeKind kind) {
      final n = BookNode(id: newId(book), kind: kind, title: s.title);
      if (s.ref.isNotEmpty) {
        if (refs.containsKey(s.ref) || book.findAny(s.ref) != null) {
          bad('o `ref` ${s.ref} já é de outro.');
        }
        refs[s.ref] = n.id;
      }
      return n;
    }

    switch (s.action) {
      case PlanAction.move:
        place([for (final id in s.ids) node(id)]);
      case PlanAction.newPart:
        final inside = [for (final id in s.ids) chapter(id)];
        final part = born(BookNodeKind.part);
        place([part]);
        for (final c in inside) {
          book.find(c.id)!.$2.remove(c);
        }
        part.children.addAll(inside);
      case PlanAction.newChapter:
        final c = born(BookNodeKind.chapter)..synopsis = s.synopsis;
        for (final b in s.beats) {
          addBeat(c, b);
        }
        place([c]);
        blank.add(c.id);
        work.add(CreateWork(c.id));
      case PlanAction.rename:
        node(s.ids.single).title = s.title;
      case PlanAction.toDrafts:
        final c = chapter(s.ids.single);
        if (blank.contains(c.id) || changed.contains(c.id)) {
          bad('este plano já mexeu no texto dele. Mande em outro plano.');
        }
        book.find(c.id)!.$2.remove(c);
        book.drafts.add(c);
        work.add(DraftWork(c.id));
      case PlanAction.split:
        final c = chapter(s.ids.single);
        if (blank.contains(c.id)) bad('ele está vazio.');
        final rest = born(BookNodeKind.chapter);
        final list = book.find(c.id)!.$2;
        list.insert(list.indexOf(c) + 1, rest);
        changed.addAll([c.id, rest.id]);
        work.add(SplitWork(c.id, rest.id, s));
      case PlanAction.merge:
        final into = chapter(s.ids.first), gone = chapter(s.ids.last);
        if (blank.contains(into.id) || blank.contains(gone.id)) {
          bad('um deles está vazio.');
        }
        final all = book.chapters.toList();
        if (all.indexOf(gone) != all.indexOf(into) + 1) {
          bad(
            'os dois não são vizinhos nessa ordem neste ponto do plano. Mova '
            'antes.',
          );
        }
        into
          ..beats.addAll(gone.beats)
          ..words += gone.words
          ..synopsis = [
            into.synopsis,
            gone.synopsis,
          ].where((t) => t.isNotEmpty).join('\n');
        book.find(gone.id)!.$2.remove(gone);
        changed.add(into.id);
        work.add(MergeWork(into.id, gone.id));
      case PlanAction.dropPart:
        final part = node(s.ids.single);
        if (!part.isPart) bad('${s.ids.single} não é uma parte.');
        final at = book.nodes.indexOf(part);
        book.nodes
          ..removeAt(at)
          ..insertAll(at, part.children);
    }
  }
  if (book.chapters.isEmpty) {
    throw PlanRefused(steps.length, 'o livro ficaria sem nenhum capítulo.');
  }
  return (book: book, work: work);
}

/// Uma linha da árvore: a parte, ou o capítulo com o número dele no livro.
typedef TreeLine = ({String id, String title, int? number, String? part});

List<TreeLine> treeLines(Book book) {
  final out = <TreeLine>[];
  var n = 0;
  for (final node in book.nodes) {
    out.add((
      id: node.id,
      title: node.title,
      number: node.isPart ? null : ++n,
      part: null,
    ));
    for (final c in node.children) {
      out.add((id: c.id, title: c.title, number: ++n, part: node.id));
    }
  }
  return out;
}

/// Uma linha do antes e do depois: igual (as duas), só do antes ou só do depois.
typedef TreeRow = ({TreeLine? was, TreeLine? now});

/// Antes e depois, alinhados pelo que não saiu do lugar. O número de um capítulo
/// não conta como mudança: quem veio depois de um movido muda de número também.
List<TreeRow> treeDiff(Book was, Book now) {
  final a = treeLines(was), b = treeLines(now);
  bool same(TreeLine x, TreeLine y) =>
      x.id == y.id && x.title == y.title && x.part == y.part;
  final w = b.length + 1;
  final best = Int32List((a.length + 1) * w);
  for (var i = a.length - 1; i >= 0; i--) {
    for (var j = b.length - 1; j >= 0; j--) {
      final skip = best[(i + 1) * w + j], next = best[i * w + j + 1];
      best[i * w + j] = same(a[i], b[j])
          ? best[(i + 1) * w + j + 1] + 1
          : skip > next
          ? skip
          : next;
    }
  }
  final out = <TreeRow>[];
  var i = 0, j = 0;
  while (i < a.length || j < b.length) {
    if (i < a.length && j < b.length && same(a[i], b[j])) {
      out.add((was: a[i++], now: b[j++]));
    } else if (j == b.length ||
        (i < a.length && best[(i + 1) * w + j] >= best[i * w + j + 1])) {
      out.add((was: a[i++], now: null));
    } else {
      out.add((was: null, now: b[j++]));
    }
  }
  return out;
}
