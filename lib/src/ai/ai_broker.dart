// Quem responde aos pedidos da IA (D-155). Proxy de proteção, como o
// PluginBroker, com outra licença: a da IA é por livro, dada neste computador.
// Aqui só se alcança o manuscrito, com os comentários da margem (D-159). Ela não
// escreve: com outra licença, sugere e comenta, retira o que é dela, e a
// sugestão espera a pessoa na Revisão (D-157). O planejamento, os rascunhos e as
// propostas para o livro são do `ai_planning.dart`, cada um com a sua licença.
//
// As respostas são para o modelo ler: texto corrido, que gasta menos do que
// JSON, sem nenhum caminho de arquivo.
import 'dart:isolate';

import '../book/book.dart';
import '../book/book_search.dart' show ChapterSource;

import 'package:psito_quill_book/review.dart' show ReviewItemOf, ReviewMark;
import 'package:psito_quill_book/comments.dart' show BookThread;
import 'package:psito_quill_book/paragraphs.dart' show ParaRun;

import '../diagnostics/diagnostic_log.dart';
import '../document/chapter_swap.dart' show NotNow;
import '../document/fodt.dart' show searchPattern;
import '../document/search.dart';
import '../document/suggestions.dart';
import '../document/workspace.dart';
import '../document/review.dart' show ReviewKind, reviewAuthor;
import 'ai_channel.dart';
import 'ai_pending.dart';
import 'ai_planning.dart';
import 'ai_proposals.dart';
import 'ai_reading.dart';
import 'ai_writer.dart';

/// O que uma IA fez, para a lista das Preferências: sem o texto.
enum AiDeed {
  list,
  chapter,
  search,
  selection,
  decisions,
  comments,
  suggest,
  comment,
  reply,
  resolve,
  withdraw,
  structure,
  beats,
  notes,
  drafts,
  diagnosis,
  versions,
  proposals,
  propose,
  unpropose,
}

/// O que a pessoa pode deixar, por livro, além de ler o manuscrito.
enum AiGrant {
  suggest('sugere'),
  plan('planejamento'),
  drafts('rascunhos');

  const AiGrant(this.key);

  /// O nome no `ia.json`.
  final String key;
}

/// Uma recusa, com o recado para a IA.
class AiDenied implements Exception {
  const AiDenied(this.message);
  final String message;
}

class AiBroker {
  AiBroker(
    this.workspace, {
    required this.canRead,
    required this.can,
    required this.writer,
    required this.proposals,
    required this.onDeed,
  });

  final Workspace workspace;

  /// A pessoa liberou o livro da pasta [dir], e a integração está ligada.
  final bool Function(String dir) canRead;

  /// E deixou mais isto nele.
  final bool Function(AiGrant grant, String dir) can;

  /// O que espera a pessoa fora dos capítulos (D-165).
  final AiProposals proposals;
  late final _planning = AiPlanning(this);

  /// null: não há uma página aberta que mostre as sugestões.
  final AiWriter? Function() writer;

  /// [id] é o capítulo, e [count], quantas mudanças foram sugeridas.
  final void Function(
    String program,
    AiDeed deed,
    String where, {
    String id,
    int count,
  })
  onDeed;

  /// Um bloco de capítulo: uns 10 mil tokens, o que os programas aceitam numa
  /// resposta sem reclamar.
  static const blockChars = 30000;
  static const _maxHits = 100, _maxSelection = 100000;

  /// O motivo é uma linha no cartão; um comentário, uma nota de margem.
  static const maxWhy = 200, maxRemarks = 50, maxRemark = 2000, maxLot = 40;

  /// As sugestões que se lembram, para dizer depois o que a pessoa decidiu. Só
  /// na memória, e somem com a licença (D-158).
  static const maxAsked = 300;
  final _asked = <({String dir, String id, Asked asked})>[];

  void forget(String dir) => _asked.removeWhere((a) => a.dir == dir);

  /// Uma chamada: uns 10 mil tokens de texto novo e antigo.
  static const maxChanges = 100, maxChangeChars = 60000;

  Future<AiAnswer> answer(AiRequest r) async {
    try {
      if (r.tool == 'sugerir') {
        return (text: await _suggest(r.program, r.args), failed: false);
      }
      if (r.tool == 'comentar') {
        return (text: await _comment(r.program, r.args), failed: false);
      }
      if (r.tool == 'responder_comentario') {
        return (
          text: await _answer(r.program, r.args, resolve: false),
          failed: false,
        );
      }
      if (r.tool == 'resolver_comentario') {
        return (
          text: await _answer(r.program, r.args, resolve: true),
          failed: false,
        );
      }
      if (r.tool == 'retirar') {
        return (text: await _withdraw(r.program, r.args), failed: false);
      }
      if (await _planning.propose(r) case final said?) {
        return (text: said, failed: false);
      }
      final (text, deed, where) = switch (r.tool) {
        'livro' => await _list(r.args),
        'ler_capitulo' => await _chapter(r.args),
        'procurar' => await _search(r.args),
        'selecao' => await _selection(),
        'decisoes' => await _decisions(r.args),
        'comentarios' => await _comments(r.args),
        'estrutura' => await _planning.structure(r.args),
        'batidas' => await _planning.beats(r.args),
        'notas' => await _planning.notes(r.args),
        'rascunhos' => await _planning.drafts(r.args),
        'diagnostico' => await _planning.diagnosis(r.args),
        'comparar_versoes' => await _planning.versions(r.args),
        'propostas' => _planning.proposals(),
        _ => throw const AiDenied('Ferramenta desconhecida.'),
      };
      onDeed(r.program, deed, where);
      return (text: text, failed: false);
    } on AiDenied catch (e) {
      return (text: e.message, failed: true);
    } on NotNow {
      return (
        text:
            'Agora não dá: a pessoa está escrevendo, ou o capítulo está aberto '
            'em outro programa. Nada mudou. Tente de novo daqui a pouco.',
        failed: true,
      );
    } on Object catch (e, st) {
      diagnostics?.error(e, st);
      return (text: 'O Quill não conseguiu ler isso.', failed: true);
    }
  }

  // --------------------------------------------------- as conferências --

  /// O livro aberto, se liberado. O recado não diz nem o título.
  (Book, String) openBook() {
    final book = workspace.book.book, dir = workspace.book.dir;
    if (book == null || dir == null) {
      throw const AiDenied(
        'Nenhum livro aberto. Peça à pessoa que abra o livro no Quill.',
      );
    }
    if (!canRead(dir)) {
      throw const AiDenied(
        'A pessoa não liberou o livro aberto para a IA. Ela pode liberar no '
        'Quill, em Arquivo › Preferências › Integração com IA.',
      );
    }
    return (book, dir);
  }

  /// Depois de esperar: a pessoa pode ter trocado de livro ou tirado a licença.
  void stillOpen(String dir) {
    if (openBook().$2 != dir) {
      throw const AiDenied('A pessoa trocou de livro. Chame `livro` de novo.');
    }
  }

  void notBusy() {
    if (workspace.doc.busy != null) {
      throw const AiDenied(
        'O Quill está abrindo ou salvando. Tente de novo em alguns segundos.',
      );
    }
  }

  // ----------------------------------------------------- as ferramentas --

  static String statusName(ChapterStatus s) => switch (s) {
    ChapterStatus.draft => 'rascunho',
    ChapterStatus.revision => 'em revisão',
    ChapterStatus.done => 'pronto',
  };

  /// Os capítulos de [args]: os de uma parte (`parte`, o nome ou o número) e os
  /// ids de `capitulos`. Sem nenhum dos dois, todos.
  List<BookNode> wantedChapters(Book book, Map<String, Object?> args) {
    var out = book.chapters.toList();
    if (args['parte'] case final part?) {
      final parts = book.nodes.where((n) => n.isPart).toList();
      final BookNode? found;
      if (part is int) {
        found = part >= 1 && part <= parts.length ? parts[part - 1] : null;
      } else if (part is String) {
        final said = _line(part).toLowerCase();
        final like = said.isEmpty
            ? const <BookNode>[]
            : parts.where((p) => _line(p.title).toLowerCase().contains(said));
        found =
            like
                .where((p) => _line(p.title).toLowerCase() == said)
                .firstOrNull ??
            (like.length == 1 ? like.first : null);
      } else {
        throw const AiDenied('`parte` pede o nome ou o número da parte.');
      }
      if (found == null) {
        throw AiDenied(
          parts.isEmpty
              ? 'O livro não tem partes.'
              : 'Não achei uma parte só com esse nome. As partes: '
                    '${[for (final (i, p) in parts.indexed) '${i + 1}. ${_line(p.title)}'].join('; ')}.',
        );
      }
      out = found.children;
    }
    if (args['capitulos'] case final ids?) {
      if (ids is! List<Object?> || ids.any((i) => i is! String)) {
        throw const AiDenied('`capitulos` pede uma lista de ids.');
      }
      final known = {for (final c in book.chapters) c.id};
      if (ids.where((i) => !known.contains(i)).firstOrNull
          case final String no) {
        throw AiDenied('Não existe o capítulo ${_line(no)}. Veja em `livro`.');
      }
      out = [
        for (final c in out)
          if (ids.contains(c.id)) c,
      ];
    }
    return out;
  }

  Future<List<ChapterSource>> sourcesOf(List<BookNode> chapters) async => [
    for (final c in chapters) ?await workspace.chapterSource(c.id),
  ];

  Future<(String, AiDeed, String)> _list(Map<String, Object?> args) async {
    final (book, dir) = openBook();
    final wanted = wantedChapters(book, args);
    final all = book.chapters.length;
    Map<String, List<String>?>? openings;
    if (args['aberturas'] == true) {
      notBusy();
      final sources = await sourcesOf(wanted);
      openings = await openingsApart(sources);
      stillOpen(dir);
    }
    final out = StringBuffer(
      'Livro: ${_line(book.title)}\n'
      '${wanted.length == all ? 'Capítulos ($all)' : '${wanted.length} dos $all capítulos'}'
      ', na ordem: número. [id] título · palavras · status'
      '${openings == null ? '' : ' · as linhas curtas da abertura'}\n',
    );
    final ids = {for (final c in wanted) c.id};
    var n = 0;
    void chapter(BookNode c) {
      n++;
      if (!ids.contains(c.id)) return;
      out.write(
        '$n. [${c.id}] ${_line(c.title)} · ${c.words} · ${statusName(c.status)}',
      );
      if (openings != null) {
        out.write(switch (openings[c.id]) {
          null => ' · não deu para ler',
          [] => '',
          final lines => ' · ${lines.map(_line).join(' | ')}',
        });
      }
      out.writeln();
    }

    for (final node in book.nodes) {
      if (!node.isPart) {
        chapter(node);
        continue;
      }
      if (wanted.length == all ||
          node.children.any((c) => ids.contains(c.id))) {
        out.writeln('\nParte: ${_line(node.title)}');
      }
      node.children.forEach(chapter);
    }
    return (out.toString(), AiDeed.list, '');
  }

  Future<(String, AiDeed, String)> _chapter(Map<String, Object?> args) async {
    final (book, dir) = openBook();
    final id = args['capitulo'], from = args['desde'] ?? 1;
    if (id is! String) throw const AiDenied('`capitulo` pede o id, um texto.');
    if (from is! int || from < 1) {
      throw const AiDenied('`desde` pede um número a partir de 1.');
    }
    final node = book.chapters.where((c) => c.id == id).firstOrNull;
    if (node == null) {
      throw const AiDenied('Esse capítulo não existe. Veja os ids em `livro`.');
    }
    final path = workspace.book.pathOf(node);
    if (path != null && workspace.doc.path == path) notBusy();
    final source = await workspace.chapterSource(id);
    final block = source == null ? null : await blockApart(source, from, path);
    stillOpen(dir);
    if (block == null) throw const AiDenied('Não deu para ler o capítulo.');
    final head = StringBuffer('Capítulo: ${_line(node.title)}\n');
    if (block.tracked) {
      head.writeln(
        'Há alterações por aceitar na Revisão: o texto apagado não aparece, e '
        'os parágrafos com elas estão marcados.',
      );
    }
    head.writeln(
      'Parágrafos ${block.last < from ? 0 : from} a ${block.last}, de '
      '${block.count}. Estilo comum: ${block.style}. Um [n · estilo] foge dele, '
      'e um travado tem uma nota, uma imagem, uma tabela ou uma lista.',
    );
    if (from == 1 && block.notes > 0) {
      head.writeln(
        'Há comentários abertos em ${block.notes} '
        '${block.notes == 1 ? 'parágrafo' : 'parágrafos'}: leia com '
        '`comentarios`.',
      );
    }
    if (from == 1 && block.styles.isNotEmpty) {
      head.writeln(
        'Estilos para um parágrafo novo: ${block.styles.join(', ')}. '
        'O título do capítulo é o Heading 1.',
      );
    }
    head.writeln();
    final more = block.last < block.count
        ? '\n\nO capítulo continua: peça com desde=${block.last + 1}.'
        : '';
    return ('$head${block.text}$more', AiDeed.chapter, node.title);
  }

  Future<(String, AiDeed, String)> _search(Map<String, Object?> args) async {
    final (book, dir) = openBook();
    final one = args['texto'], many = args['textos'];
    final texts = [?one, if (many is List<Object?>) ...many else ?many];
    final look = lookFlag(args['formato']);
    if (args['formato'] != null && look == null) {
      throw const AiDenied('`formato` pede "italico" ou "negrito".');
    }
    if ((texts.isEmpty && look == null) ||
        texts.length > 20 ||
        texts.any(
          (t) => t is! String || t.trim().length < 2 || t.length > 200,
        )) {
      throw const AiDenied(
        '`texto` pede de 2 a 200 caracteres; `textos`, uma lista de até 20. '
        'Só com `formato` a busca vai sem um texto.',
      );
    }
    final speech = switch (args['onde']) {
      null || 'tudo' => null,
      'falas' => true,
      'narracao' || 'narração' => false,
      _ => throw const AiDenied('`onde` pede "falas", "narracao" ou "tudo".'),
    };
    final wanted = wantedChapters(book, args);
    notBusy();
    final queries = [
      for (final t in texts.cast<String>())
        SearchQuery(
          t,
          matchCase: args['maiusculas'] == true,
          wholeWord: args['palavra_inteira'] == true,
        ),
    ];
    if (queries.any((q) => searchPattern(q) == null)) {
      throw const AiDenied('Busca inválida.');
    }
    final sources = await sourcesOf(wanted);
    final (:found, :unread) = await findApart(
      sources,
      queries,
      limit: _maxHits,
      speech: speech,
      look: look,
    );
    stillOpen(dir);
    final at = {
      for (final (i, c) in book.chapters.indexed)
        c.id: '${i + 1}. [${c.id}] ${_line(c.title)}',
    };
    final total = found.fold(0, (s, f) => s + f.total);
    final out = StringBuffer(
      'Ocorrências: $total, em ${found.length} '
      '${wanted.length == book.chapters.length ? 'capítulos' : 'dos ${wanted.length} capítulos pedidos'}. '
      'O número antes do trecho é o do parágrafo.\n',
    );
    if (queries.length > 1) {
      out.writeln(
        'Por termo: ${[for (final (i, q) in queries.indexed) '«${_line(q.text)}» ${found.fold(0, (n, f) => n + f.each[i])}'].join('; ')}.',
      );
    }
    if (look != null) {
      out.writeln(
        'Só o que está em ${look == ParaRun.boldFlag ? 'negrito' : 'itálico'} '
        'no texto. O que vem do estilo, como o negrito de um título, não conta.',
      );
    }
    if (speech != null) {
      out.writeln(
        'Só ${speech ? 'as falas' : 'a narração'}. Fala é o parágrafo que '
        'começa com travessão, sem os incisos do narrador: um mal pontuado '
        'pode enganar.',
      );
    }
    if (unread.isNotEmpty) {
      out.writeln(
        'Não deu para ler: ${unread.map((id) => at[id]).join('; ')}. '
        'O arquivo não existe ou está estragado.',
      );
    }
    var shown = 0;
    for (final f in found) {
      out.writeln('\n${at[f.id]}: ${f.total}');
      for (final h in f.hits) {
        out.writeln(
          '- [${h.paragraph}] ${_line('${h.before}«${_short(h.match)}»${h.after}')}',
        );
        shown++;
      }
    }
    if (shown < total) {
      out.writeln(
        '\nSó as primeiras $shown vão com o trecho. Para as outras, peça uma '
        '`parte` ou os `capitulos`.',
      );
    }
    return (out.toString(), AiDeed.search, '');
  }

  Future<(String, AiDeed, String)> _selection() async {
    final (book, dir) = openBook();
    notBusy();
    final path = workspace.doc.path;
    final at = workspace.book.docAt(path);
    // Uma nota, um rascunho ou um documento de fora não foram liberados.
    if (at == null || at.kind != BookDocKind.chapter) {
      throw const AiDenied('Na tela não há um capítulo do livro.');
    }
    final text = await workspace.doc.selectedText() ?? '';
    stillOpen(dir);
    if (workspace.doc.path != path) {
      throw const AiDenied('A pessoa trocou de capítulo. Tente de novo.');
    }
    if (text.length > _maxSelection) {
      throw const AiDenied(
        'A seleção é grande demais. Leia o capítulo com `ler_capitulo`.',
      );
    }
    final number = book.chapters.toList().indexWhere((c) => c.id == at.id) + 1;
    final head = 'Na tela: $number. [${at.id}] ${_line(at.title)}';
    final cursor = text.isEmpty ? workspace.doc.a11yParagraph : null;
    final asked = text.isEmpty ? cursor ?? '' : text;
    (int, int)? where;
    if (asked.trim().isNotEmpty) {
      final source = await workspace.chapterSource(at.id);
      where = source == null ? null : await whereApart(source, asked);
      stillOpen(dir);
    }
    final place = switch (where) {
      null => '',
      (final a, final b) when a == b => ', no parágrafo $a',
      (final a, final b) => ', dos parágrafos $a a $b',
    };
    return (
      text.isEmpty
          ? '$head\nNada está selecionado.'
                '${where == null ? '' : ' O cursor está no parágrafo ${where.$1}.'}'
          : '$head\nSeleção$place:\n\n$text',
      AiDeed.selection,
      at.title,
    );
  }

  BookNode chapterOf(Book book, Object? id) {
    if (id is! String) throw const AiDenied('`capitulo` pede o id, um texto.');
    return book.chapters.where((c) => c.id == id).firstOrNull ??
        (throw const AiDenied(
          'Esse capítulo não existe. Veja os ids em `livro`.',
        ));
  }

  /// As sugestões que esperam, lidas dos capítulos, e o que a pessoa fez das
  /// desta sessão, pelo texto de agora.
  Future<(String, AiDeed, String)> _decisions(Map<String, Object?> args) async {
    final (book, dir) = openBook();
    final only = args['capitulo'] == null
        ? null
        : chapterOf(book, args['capitulo']);
    // Sem um filtro, só as contas: num livro longo, a lista é enorme (D-164).
    final brief = only == null && args['estado'] == null;
    final state = switch (args['estado']) {
      null || 'todas' => null,
      'esperando' => Decision.waiting,
      'aceita' || 'aceitas' => Decision.accepted,
      'recusada' || 'recusadas' => Decision.rejected,
      _ => throw const AiDenied(
        '`estado` pede "esperando", "aceita" ou "recusada".',
      ),
    };
    notBusy();
    final mine = _asked.where((a) => a.dir == dir).toList();
    final chapters = [
      for (final c in book.chapters)
        if (only == null || c.id == only.id) c,
    ];
    final sources = {for (final s in await sourcesOf(chapters)) s.id: s};
    final waiting = await waitingApart(sources.values.toList());
    stillOpen(dir);
    final out = StringBuffer();
    final sum = <Decision, int>{};
    for (final (at, c) in book.chapters.indexed) {
      if (only != null && c.id != only.id) continue;
      final lines = <String>[];
      final here = mine.where((a) => a.id == c.id).toList();
      final own = <Decision, int>{};
      void line(Decision d, String text) {
        sum[d] = (sum[d] ?? 0) + 1;
        own[d] = (own[d] ?? 0) + 1;
        if (state == null || state == d) lines.add(text);
      }

      for (final w in waiting[c.id] ?? const <Waiting>[]) {
        final at = w.paragraph == null ? '' : ' no parágrafo ${w.paragraph}';
        line(
          Decision.waiting,
          '- esperando, id ${w.id}$at: ${_whatWaits(w.item)}'
          '${_because(w.item.comment, w.item.lot)}',
        );
      }
      if (here.isNotEmpty) {
        final source = sources[c.id];
        final said = source == null
            ? null
            : await decisionsApart(source, [for (final a in here) a.asked]);
        stillOpen(dir);
        if (said == null) {
          lines.add('- Não deu para ler este capítulo.');
        } else {
          for (final (i, a) in here.indexed) {
            // As que esperam já saíram, do próprio capítulo.
            if (said[i] == Decision.waiting) continue;
            line(
              said[i],
              '- ${_decided(said[i])}: ${_what(a.asked)}'
              '${_because(a.asked.why, '')}',
            );
          }
        }
      }
      if (lines.isEmpty) continue;
      if (brief) {
        out.writeln(
          '${at + 1}. [${c.id}] ${_line(c.title)}: ${own.isEmpty ? 'não deu para ler' : [
                  for (final (d, one, many) in const [(Decision.waiting, 'esperando', 'esperando'), (Decision.accepted, 'aceita', 'aceitas'), (Decision.rejected, 'recusada', 'recusadas'), (Decision.other, 'em parte', 'em parte')])
                    if (own[d] case final n?) '$n ${n == 1 ? one : many}',
                ].join(', ')}',
        );
        continue;
      }
      out.writeln('\n[${c.id}] ${_line(c.title)}');
      lines.forEach(out.writeln);
    }
    if (sum.isEmpty) {
      throw AiDenied(
        '${only == null ? 'Neste livro' : 'Neste capítulo'}, nenhuma sugestão '
        'de IA espera, e nenhuma foi feita desde que o Quill abriu.',
      );
    }
    int n(Decision d) => sum[d] ?? 0;
    final text = out.toString();
    return (
      'Esperando: ${n(Decision.waiting)}. Desde que o Quill abriu, aceitas: '
          '${n(Decision.accepted)}; recusadas: ${n(Decision.rejected)}; em '
          'parte, ou o texto mudou depois: ${n(Decision.other)}.\n'
          '${brief ? 'Por capítulo; para ver cada uma, peça um `capitulo` ou um `estado`:\n' : ''}'
          '${text.length > blockChars ? '${text.substring(0, text.lastIndexOf('\n', blockChars))}\n\nA lista continua: peça um `capitulo` ou um `estado`.' : text}',
      AiDeed.decisions,
      '',
    );
  }

  static String _because(String why, String lot) => [
    if (lot.isNotEmpty) ' (lote: $lot)',
    if (why.isNotEmpty) ' (motivo: ${_line(why)})',
  ].join();

  static String _decided(Decision d) => switch (d) {
    Decision.waiting => 'esperando',
    Decision.accepted => 'aceita',
    Decision.rejected => 'recusada',
    Decision.other => 'em parte, ou mudou depois',
  };

  /// Um parágrafo inteiro em itálico é uma ocorrência só, e não vai inteiro.
  static String _short(String s) =>
      s.length > 300 ? '${s.substring(0, 300)}…' : s;

  static String _cut(String s) {
    final line = _line(s);
    return line.length > 90 ? '${line.substring(0, 90)}…' : line;
  }

  static String _what(Asked a) {
    final (was, now) = a.kind == AskedKind.edit
        ? changedPart(a.was, a.now)
        : (a.was, a.now);
    return switch (a.kind) {
      AskedKind.edit => 'trocar «${_line(was)}» por «${_line(now)}»',
      AskedKind.delete => 'apagar «${_cut(was)}»',
      AskedKind.insert => 'pôr «${_cut(now)}»',
      AskedKind.move => 'mover «${_cut(was)}»',
      AskedKind.restyle => 'pôr no estilo $now «${_cut(was)}»',
    };
  }

  static String _whatWaits(ReviewItemOf<ReviewMark> r) => switch (r.kind) {
    ReviewKind.swap => 'trocar «${_cut(r.removed)}» por «${_cut(r.added)}»',
    ReviewKind.delete => 'apagar «${_cut(r.removed)}»',
    ReviewKind.insert => 'pôr «${_cut(r.added)}»',
    ReviewKind.move => 'mover «${_cut(r.added)}»',
    ReviewKind.format => 'mudar o estilo de «${_cut(r.added)}»',
    ReviewKind.other => 'mudar «${_cut(r.added)}»',
  };

  /// Os comentários, com as respostas: de um capítulo, ou do livro inteiro.
  Future<(String, AiDeed, String)> _comments(Map<String, Object?> args) async {
    final (book, dir) = openBook();
    final only = args['capitulo'] == null
        ? null
        : chapterOf(book, args['capitulo']);
    final all = args['resolvidos'] == true;
    notBusy();
    final talks = await talksApart(
      await sourcesOf([?only, ...only == null ? book.chapters : const []]),
    );
    stillOpen(dir);
    if (only != null && talks[only.id] == null) {
      throw const AiDenied('Não deu para ler o capítulo.');
    }
    final every = [for (final t in talks.values) ...?t];
    final open = every.where((t) => !t.thread.resolved).length;
    final out = StringBuffer(
      '${only == null ? 'Livro' : 'Capítulo'}: '
      '${_line(only?.title ?? book.title)}\nComentários abertos: $open. '
      'Resolvidos: ${every.length - open}'
      '${all || open == every.length ? '' : ', que vêm com `resolvidos`'}.\n',
    );
    var full = false;
    for (final (i, c) in book.chapters.indexed) {
      if (!talks.containsKey(c.id)) continue;
      final here = talks[c.id];
      final wanted = [
        for (final t in here ?? const <Talk>[])
          if (all || !t.thread.resolved) t,
      ];
      if (only == null && (here == null || wanted.isNotEmpty)) {
        out.writeln('\n${i + 1}. [${c.id}] ${_line(c.title)}');
        if (here == null) out.writeln('Não deu para ler este capítulo.');
      }
      for (final t in wanted) {
        if (full = out.length > blockChars) break;
        _talk(out, t);
      }
      if (full) break;
    }
    if (full) {
      out.writeln('\nHá mais, que não couberam: peça por `capitulo`.');
    }
    return (out.toString(), AiDeed.comments, only?.title ?? '');
  }

  static void _talk(StringBuffer out, Talk t) {
    final BookThread(:root, :replies, :resolved) = t.thread;
    // "2026-12-30T09:15:00": o dia e a hora, sem os segundos.
    String when(String date) => date.length < 16
        ? ''
        : ', em ${date.substring(0, 16).replaceFirst('T', ' ')}';
    String who(String author) =>
        author.isEmpty ? 'sem autor' : _line(reviewAuthor(author));
    out.writeln(
      '\n[${t.paragraph ?? 'num trecho apagado'}'
      '${resolved ? ' · resolvido' : ''}] id ${t.id}, de '
      '${who(root.key.author)}${when(root.key.date)}'
      '${root.quote.isEmpty ? '' : ', sobre «${_cut(root.quote)}»'}: '
      '${_line(root.key.text)}',
    );
    for (final r in replies) {
      out.writeln(
        '  resposta de ${who(r.key.author)}${when(r.key.date)}: '
        '${_line(r.key.text)}',
      );
    }
  }

  /// O capítulo do comentário [id], entre todos: quem responde só tem o id.
  Future<String> _chapterWith(String id) async {
    final (book, dir) = openBook();
    notBusy();
    final talks = await talksApart(await sourcesOf(book.chapters.toList()));
    stillOpen(dir);
    final here = [
      for (final MapEntry(:key, :value) in talks.entries)
        if (value?.any((t) => t.id == id) ?? false) key,
    ];
    return switch (here) {
      [final one] => one,
      [] => throw AiDenied(
        'Nada mudou: nenhum comentário tem o id ${_line(id)}. Veja em '
        '`comentarios`.',
      ),
      _ => throw const AiDenied(
        'Nada mudou: esse id aparece em mais de um capítulo. Diga também o '
        '`capitulo`.',
      ),
    };
  }

  Future<String> _answer(
    String program,
    Map<String, Object?> args, {
    required bool resolve,
  }) async {
    final id = args['id'], text = args['texto'];
    if (id is! String || id.isEmpty) {
      throw const AiDenied(
        '`id` pede o de um comentário, dado por `comentarios`.',
      );
    }
    if (!resolve &&
        (text is! String || text.trim().isEmpty || text.length > maxRemark)) {
      throw const AiDenied(
        '`texto` pede a resposta, com até $maxRemark caracteres.',
      );
    }
    // A licença antes de tudo: sem ela, nem se procura.
    mayWrite();
    final (:dir, :node, :path, :writer, :still) = _target({
      'capitulo': args['capitulo'] ?? await _chapterWith(id),
    });
    final AiWritten done;
    try {
      done = await writer.answer(
        dir,
        node.id,
        path,
        id,
        reply: resolve ? null : (text! as String).trim(),
        program: program,
        still: still,
      );
    } on WithdrawRefused catch (e) {
      throw AiDenied(
        e.resolved
            ? 'Nada mudou: o comentário ${_line(e.id)} já está resolvido.'
            : e.others
            ? 'Nada mudou: quem abriu o comentário ${_line(e.id)} foi a pessoa, '
                  'e só ela o resolve. Você pode responder.'
            : 'Nada mudou: nenhum comentário deste capítulo tem o id '
                  '${_line(e.id)}. Veja em `comentarios`.',
      );
    }
    if (done.result != AiWriteResult.done) {
      throw _notKept(done, several: false);
    }
    onDeed(
      program,
      resolve ? AiDeed.resolve : AiDeed.reply,
      node.title,
      id: node.id,
      count: 1,
    );
    return 'Pronto: comentário ${resolve ? 'resolvido' : 'respondido'} em '
        '${_line(node.title)}. O texto não mudou.';
  }

  // --------------------------------------------------------- sugerir --

  void mayWrite() {
    if (!can(AiGrant.suggest, openBook().$2)) {
      throw const AiDenied(
        'A pessoa deixou só ler este livro. Ela pode deixar sugerir mudanças '
        'no Quill, em Arquivo › Preferências › Integração com IA.',
      );
    }
  }

  /// O capítulo de [args] para uma IA que pode sugerir, e quem o muda. O
  /// `still` confere as licenças de novo.
  ({
    String dir,
    BookNode node,
    String path,
    AiWriter writer,
    void Function() still,
  })
  _target(Map<String, Object?> args) {
    final (book, dir) = openBook();
    void still() {
      stillOpen(dir);
      mayWrite();
    }

    still();
    final node = chapterOf(book, args['capitulo']);
    final path = workspace.book.pathOf(node);
    if (path == null) throw const AiDenied('Não deu para ler o capítulo.');
    final writer = this.writer();
    if (writer == null) throw const NotNow();
    return (dir: dir, node: node, path: path, writer: writer, still: still);
  }

  static AiDenied _refused(SuggestionRefused e, {required bool several}) {
    String one(SuggestionRefused r) =>
        '${r.at == 0 ? 'no começo' : 'no parágrafo ${r.at}'}: ${_why(r)}';
    if (!several) {
      final text = one(e);
      return AiDenied('Nada mudou. N${text.substring(1)}');
    }
    final all = [e, ...e.others];
    return AiDenied(
      'Nada mudou, porque vão todas ou nenhuma. '
      '${all.length == 1 ? 'Esta não vale' : 'Estas não valem'}:\n'
      '${[for (final r in all) '- a ${r.which}ª, ${one(r)}'].join('\n')}',
    );
  }

  static AiDenied _notKept(AiWritten w, {required bool several}) {
    final what = switch (w.slip ?? Slip.engine) {
      Slip.engine => 'o motor não conseguiu marcar',
      Slip.accepted => 'aceita, ela não daria o texto pedido',
      Slip.rejected => 'rejeitada, ela não devolveria a formatação de antes',
      Slip.keepsakes =>
        'um marcador, como o alvo do sumário, ou um comentário se perderia',
    };
    return AiDenied(
      'Nada mudou. ${!several
          ? 'O motivo: $what.'
          : w.which > 0
          ? 'A que falhou é a ${w.which}ª da lista: $what. Tire-a, ou troque um trecho menor, e mande as outras.'
          : 'Cada metade passa sozinha, e as duas juntas não: mande em chamadas menores.'}',
    );
  }

  Future<String> _suggest(String program, Map<String, Object?> args) async {
    final (:dir, :node, :path, :writer, :still) = _target(args);
    final lot = args['lote'];
    if (lot is! String? || (lot?.length ?? 0) > maxLot) {
      throw const AiDenied('`lote` pede um nome de até $maxLot caracteres.');
    }
    final wanted = _wanted(
      args['mudancas'],
      lot: _line((lot ?? '').replaceAll(RegExp(r'[\[\]]'), ' ')),
    );
    final several = wanted.length > 1;
    final before = await _waitingAsked(dir, node.id);
    final AiWritten done;
    try {
      done = await writer.suggest(
        dir,
        node.id,
        path,
        wanted,
        others: [
          for (final c in workspace.book.book!.chapters)
            ?workspace.book.pathOf(c),
        ],
        program: program,
        still: still,
        replace: args['substituir'] == true,
      );
    } on SuggestionRefused catch (e) {
      throw _refused(e, several: several);
    }
    final count = done.count;
    switch (done.result) {
      case AiWriteResult.nothing:
        throw const AiDenied('Nada mudou: o texto pedido já é o que está lá.');
      case AiWriteResult.notKept:
        throw _notKept(done, several: several);
      case AiWriteResult.done:
        if (done.replaced > 0) await _forgetGone(dir, node.id, before);
        for (final a in done.asked) {
          _remember(dir, node.id, a);
        }
        if (_asked.length > maxAsked) {
          _asked.removeRange(0, _asked.length - maxAsked);
        }
        onDeed(program, AiDeed.suggest, node.title, id: node.id, count: count);
        final old = done.replaced == 0
            ? ''
            : '${done.replaced} ${done.replaced == 1 ? 'sugestão sua saiu' : 'sugestões suas saíram'}. ';
        if (count == 0) {
          return 'Pronto: ${old}O texto pedido é o de antes dela, e nada mais '
              'espera ali. Leia o capítulo de novo antes de outra sugestão.';
        }
        return 'Pronto: $old$count '
            '${count == 1 ? 'parágrafo marcado' : 'parágrafos marcados'} na '
            'Revisão de ${_line(node.title)}. A pessoa aceita ou rejeita; '
            '`decisoes` diz o que ela fez. Leia o capítulo de novo antes de '
            'outra sugestão: os índices podem ter mudado.';
    }
  }

  Future<String> _comment(String program, Map<String, Object?> args) async {
    final (:dir, :node, :path, :writer, :still) = _target(args);
    final wanted = _remarks(args['comentarios']);
    final several = wanted.length > 1;
    final AiWritten done;
    try {
      done = await writer.comment(
        dir,
        node.id,
        path,
        wanted,
        program: program,
        still: still,
      );
    } on SuggestionRefused catch (e) {
      throw _refused(e, several: several);
    }
    if (done.result != AiWriteResult.done) {
      throw _notKept(done, several: false);
    }
    final count = wanted.length;
    onDeed(program, AiDeed.comment, node.title, id: node.id, count: count);
    return 'Pronto: $count ${count == 1 ? 'comentário' : 'comentários'} em '
        '${_line(node.title)}. O texto não mudou.';
  }

  /// As desta sessão que ainda esperam no capítulo [id].
  Future<Set<Asked>> _waitingAsked(String dir, String id) async {
    final here = [
      for (final a in _asked)
        if (a.dir == dir && a.id == id) a.asked,
    ];
    if (here.isEmpty) return const {};
    final source = await workspace.chapterSource(id);
    final said = source == null ? null : await decisionsApart(source, here);
    return {
      if (said != null)
        for (final (i, a) in here.indexed)
          if (said[i] == Decision.waiting) a,
    };
  }

  /// As que esperavam em [before] e não esperam mais: foi ela que as tirou.
  Future<void> _forgetGone(String dir, String id, Set<Asked> before) async {
    final gone = before.difference(await _waitingAsked(dir, id));
    _asked.removeWhere(
      (a) => a.dir == dir && a.id == id && gone.contains(a.asked),
    );
  }

  /// Outra mudança no mesmo parágrafo continua a de antes: a decisão se lê do
  /// parágrafo inteiro.
  void _remember(String dir, String id, Asked a) {
    var asked = a;
    if (a.kind == AskedKind.edit) {
      final at = _asked.lastIndexWhere(
        (b) =>
            b.dir == dir &&
            b.id == id &&
            b.asked.kind == AskedKind.edit &&
            b.asked.now == a.was,
      );
      if (at >= 0) {
        final old = _asked.removeAt(at).asked;
        asked = (
          kind: a.kind,
          was: old.was,
          now: a.now,
          above: old.above,
          why: joinedWhys([old.why, a.why]),
        );
      }
    }
    _asked.add((dir: dir, id: id, asked: asked));
  }

  /// Tira o que é dela e ainda espera. O que ela retirou não conta como recusa
  /// da pessoa.
  Future<String> _withdraw(String program, Map<String, Object?> args) async {
    final (:dir, :node, :path, :writer, :still) = _target(args);
    List<String> ids(String key) => switch (args[key]) {
      null => const [],
      final List<Object?> l
          when l.length <= maxChanges && l.every((i) => i is String) =>
        {...l.cast<String>()}.toList(),
      _ => throw AiDenied('`$key` pede uma lista de até $maxChanges ids.'),
    };
    final suggestions = ids('sugestoes'), comments = ids('comentarios');
    if (suggestions.isEmpty && comments.isEmpty) {
      throw const AiDenied(
        'Diga os ids em `sugestoes` (os de `decisoes`) ou em `comentarios`.',
      );
    }
    final before = await _waitingAsked(dir, node.id);
    final AiWritten done;
    try {
      done = await writer.withdraw(
        dir,
        node.id,
        path,
        suggestions: suggestions,
        comments: comments,
        program: program,
        still: still,
      );
    } on WithdrawRefused catch (e) {
      throw AiDenied(
        e.answered
            ? 'Nada mudou: o comentário ${_line(e.id)} já tem resposta, e a '
                  'conversa fica com a pessoa.'
            : 'Nada mudou: nenhuma sugestão ou comentário de IA que ainda '
                  'espera tem o id ${_line(e.id)}. Veja em `decisoes` ou em '
                  '`comentarios`.',
      );
    }
    if (done.result != AiWriteResult.done) {
      throw _notKept(done, several: false);
    }
    await _forgetGone(dir, node.id, before);
    onDeed(
      program,
      AiDeed.withdraw,
      node.title,
      id: node.id,
      count: done.count,
    );
    return 'Pronto: ${done.count} ${done.count == 1 ? 'retirado' : 'retirados'} '
        'de ${_line(node.title)}. Leia o capítulo de novo antes de outra '
        'sugestão.';
  }

  static List<Remark> _remarks(Object? list) {
    if (list is! List<Object?> || list.isEmpty || list.length > maxRemarks) {
      throw const AiDenied('`comentarios` pede uma lista, de 1 a $maxRemarks.');
    }
    return [
      for (final (i, item) in list.indexed)
        switch (item) {
          {'paragrafo': final int at, 'texto': final String text}
              when at >= 1 &&
                  text.trim().isNotEmpty &&
                  text.length <= maxRemark &&
                  (item['trecho'] is String? && item['trecho'] != '') =>
            (at: at, quote: item['trecho'] as String?, text: text.trim()),
          _ => throw AiDenied(
            'Comentário ${i + 1}: pede o `paragrafo` (um número) e o `texto`, '
            'com até $maxRemark caracteres; `trecho` é opcional.',
          ),
        },
    ];
  }

  /// O [lot] vai no começo de cada motivo, e a Revisão junta por ele.
  static List<Suggestion> _wanted(Object? list, {String lot = ''}) {
    if (list is! List<Object?> || list.isEmpty) {
      throw const AiDenied('`mudancas` pede uma lista com pelo menos uma.');
    }
    if (list.length > maxChanges) {
      throw const AiDenied('São até $maxChanges mudanças por chamada.');
    }
    var chars = 0;
    final out = <Suggestion>[];
    for (final (i, item) in list.indexed) {
      Never bad(String why) => throw AiDenied('Mudança ${i + 1}: $why');
      if (item is! Map<String, Object?>) bad('pede um objeto.');
      String? text(String key) {
        final v = item[key];
        if (v is! String?) bad('`$key` pede um texto.');
        chars += v?.length ?? 0;
        return v;
      }

      int? index(String key) {
        final v = item[key];
        if (v is! int?) bad('`$key` pede um número.');
        return v;
      }

      final at = index('paragrafo'), after = index('depois_de');
      final was = text('antes'), now = text('depois'), fresh = text('novo');
      final style = text('estilo'), delete = item['apagar'] == true;
      final said = _line(text('motivo') ?? '');
      if (said.length > maxWhy) bad('o `motivo` vai até $maxWhy caracteres.');
      final why = [
        if (lot.isNotEmpty) '[$lot]',
        if (said.isNotEmpty) said,
      ].join(' ');
      final last = index('ate'), to = index('mover_para_depois_de');
      if (to != null) {
        if (at == null || at < 1) bad('falta o `paragrafo` a mover.');
        if (was == null || was.isEmpty) {
          bad('falta o `antes`, o começo do parágrafo a mover.');
        }
        if (after != null ||
            now != null ||
            fresh != null ||
            style != null ||
            delete) {
          bad('mover só vai com `paragrafo`, `ate`, `antes` e `motivo`.');
        }
        out.add(SuggestMove(at, last ?? at, to, was, why: why));
        continue;
      }
      if (last != null) bad('`ate` só vai com `mover_para_depois_de`.');
      if (chars > maxChangeChars) {
        throw const AiDenied(
          'É texto demais numa chamada. Divida em chamadas menores.',
        );
      }
      if (after != null) {
        if (at != null || was != null || now != null || delete) {
          bad('`depois_de` só vai com `novo` e `estilo`.');
        }
        if (fresh == null || fresh.trim().isEmpty) bad('falta o `novo`.');
        out.add(SuggestInsert(after, fresh, style, why: why));
        continue;
      }
      if (at == null || at < 1) bad('falta o `paragrafo` ou o `depois_de`.');
      if (was == null) {
        bad(
          'falta o `antes`, o trecho que está lá; num parágrafo vazio, `""`.',
        );
      }
      if (fresh != null) bad('`novo` só vai com `depois_de`.');
      if (style != null) {
        if (now != null || delete) {
          bad(
            'o `estilo` de um parágrafo muda sozinho, sem `depois` nem `apagar`.',
          );
        }
        out.add(
          SuggestRestyle(
            at,
            was,
            style,
            // O cartão mostra o motivo: o estilo novo vai nele.
            why: [
              if (lot.isNotEmpty) '[$lot]',
              '→ $style',
              if (said.isNotEmpty) '· $said',
            ].join(' '),
          ),
        );
        continue;
      }
      if (delete == (now != null)) bad('diga `depois` ou `apagar`, um só.');
      out.add(
        delete
            ? SuggestDelete(at, was, why: why)
            : SuggestEdit(at, was, now!, why: why),
      );
    }
    return out;
  }

  static String _why(SuggestionRefused e) => switch (e.why) {
    RefusedWhy.missing => 'ele não existe. Leia o capítulo de novo.',
    RefusedWhy.locked =>
      'ele está travado: tem uma nota, uma imagem, uma tabela, um link ou uma '
          'lista.',
    RefusedWhy.pending =>
      'o trecho encosta numa sugestão que ainda espera. Troque só um trecho '
          'longe dela, tire a sua com `retirar`, ou mande de novo com '
          '`substituir: true`, que a troca por esta.',
    RefusedWhy.notFound =>
      'o `antes` não está nele. A pessoa pode ter mudado o texto: leia de novo, '
          'e copie o trecho como ele veio.',
    RefusedWhy.ambiguous =>
      'o `antes` aparece mais de uma vez. Use um trecho maior.',
    RefusedWhy.severalParagraphs =>
      'o `depois` é um parágrafo só. Para outro, use `depois_de` e `novo`.',
    RefusedWhy.style =>
      'o livro não tem esse `estilo`. Os que tem: ${e.styles.join(', ')}.',
    RefusedWhy.empty =>
      'ele está vazio. Para pôr um texto, use `depois_de` e `novo`.',
    RefusedWhy.twice => 'outra mudança da lista já mexe nele inteiro.',
    RefusedWhy.neighbours =>
      'ele abre ou fecha o capítulo, ou está ao lado de uma sugestão que '
          'espera, e o arquivo não guardaria a volta. A pessoa pode mudá-lo à '
          'mão.',
    RefusedWhy.place =>
      'ele já está nesse lugar, ou o lugar é dentro do que se move.',
    RefusedWhy.comment =>
      'há um comentário aberto nele, que se perderia. Peça à pessoa que o '
          'resolva, ou troque o texto em vez de apagar.',
    RefusedWhy.marked =>
      'ele é o alvo do sumário ou de uma ligação, que não iria junto. A pessoa '
          'pode mudá-lo à mão.',
    RefusedWhy.look =>
      'a formatação dele é diferente da do lugar novo, e se perderia. A pessoa '
          'pode movê-lo à mão.',
    RefusedWhy.same => 'ele já tem esse estilo.',
    RefusedWhy.replacing =>
      'a sugestão que espera nele não se troca por esta de uma vez. Tire-a com '
          '`retirar`, leia de novo e sugira.',
    RefusedWhy.everything => 'o capítulo ficaria sem nenhum parágrafo.',
  };

  static String _line(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

typedef ChapterBlock = ({
  String text,
  int last,
  int count,
  String style,
  bool tracked,
  List<String> styles,

  /// Os parágrafos com um comentário aberto.
  int notes,
});

Future<ChapterBlock?> blockApart(ChapterSource s, int from, String? file) =>
    Isolate.run(() => _block(s, from, file));

/// Os parágrafos a partir do [from], num isolate: só o bloco volta dele.
ChapterBlock? _block(ChapterSource s, int from, String? file) {
  final read = pendingOf(s);
  if (read == null) return null;
  final PendingDoc(:doc, :pending, :commonStyle) = read;
  final common = commonStyle ?? 'nenhum';
  final out = StringBuffer();
  var i = from - 1;
  while (i < doc.paras.length) {
    final p = doc.paras[i];
    final note = pending[i]
        ? ' · por aceitar'
        : p.locked
        ? ' · travado'
        : p.style == common
        ? ''
        : ' · ${p.style}';
    final line = '[${i + 1}$note] ${aiMarkup(p.runs)}\n';
    // Pelo menos um: um parágrafo maior que o bloco vai inteiro.
    if (i >= from && out.length + line.length > AiBroker.blockChars) break;
    out.write(line);
    i++;
  }
  return (
    text: out.toString().trimRight(),
    last: i,
    count: doc.paras.length,
    style: common,
    tracked: pending.contains(true),
    notes: [
      for (var k = 0; k < doc.paras.length; k++)
        if (read.hasOpenComment(k)) k,
    ].length,
    styles: from > 1 || file == null ? const [] : writingStyles(stylesIn(file)),
  );
}
