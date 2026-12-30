// Quem responde aos pedidos da IA (D-155). Proxy de proteção, como o
// PluginBroker, com outra licença: a da IA é por livro, dada neste computador.
// Só alcança o manuscrito: as notas, as batidas, os rascunhos, a referência e
// os comentários da pessoa não têm caminho por aqui. Ela não escreve: com outra
// licença, sugere e comenta, e a sugestão espera a pessoa na Revisão (D-157).
//
// As respostas são para o modelo ler: texto corrido, que gasta menos do que
// JSON, sem nenhum caminho de arquivo.
import 'dart:isolate';

import '../book/book.dart';
import '../book/book_search.dart' show ChapterSource;
import '../diagnostics/diagnostic_log.dart';
import '../document/chapter_swap.dart' show NotNow;
import '../document/fodt.dart' show searchPattern;
import '../document/search.dart';
import '../document/suggestions.dart';
import '../document/workspace.dart';
import 'ai_channel.dart';
import 'ai_reading.dart';
import 'ai_writer.dart';

/// O que uma IA fez, para a lista das Preferências: sem o texto.
enum AiDeed { list, chapter, search, selection, decisions, suggest, comment }

/// Uma recusa, com o recado para a IA.
class AiDenied implements Exception {
  const AiDenied(this.message);
  final String message;
}

class AiBroker {
  AiBroker(
    this.workspace, {
    required this.canRead,
    required this.canSuggest,
    required this.writer,
    required this.onDeed,
  });

  final Workspace workspace;

  /// A pessoa liberou o livro da pasta [dir], e a integração está ligada.
  final bool Function(String dir) canRead;

  /// E a deixou sugerir mudanças nele.
  final bool Function(String dir) canSuggest;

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
  static const maxWhy = 200, maxRemarks = 50, maxRemark = 2000;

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
      final (text, deed, where) = switch (r.tool) {
        'livro' => await _list(r.args),
        'ler_capitulo' => await _chapter(r.args),
        'procurar' => await _search(r.args),
        'selecao' => await _selection(),
        'decisoes' => await _decisions(),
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
  (Book, String) _book() {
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
  void _still(String dir) {
    if (_book().$2 != dir) {
      throw const AiDenied('A pessoa trocou de livro. Chame `livro` de novo.');
    }
  }

  void _notBusy() {
    if (workspace.doc.busy != null) {
      throw const AiDenied(
        'O Quill está abrindo ou salvando. Tente de novo em alguns segundos.',
      );
    }
  }

  // ----------------------------------------------------- as ferramentas --

  static String _status(ChapterStatus s) => switch (s) {
    ChapterStatus.draft => 'rascunho',
    ChapterStatus.revision => 'em revisão',
    ChapterStatus.done => 'pronto',
  };

  /// Os capítulos de [args]: os de uma parte (`parte`, o nome ou o número) e os
  /// ids de `capitulos`. Sem nenhum dos dois, todos.
  List<BookNode> _wantedChapters(Book book, Map<String, Object?> args) {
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

  Future<List<ChapterSource>> _sources(List<BookNode> chapters) async => [
    for (final c in chapters) ?await workspace.chapterSource(c.id),
  ];

  Future<(String, AiDeed, String)> _list(Map<String, Object?> args) async {
    final (book, dir) = _book();
    final wanted = _wantedChapters(book, args);
    final all = book.chapters.length;
    Map<String, List<String>?>? openings;
    if (args['aberturas'] == true) {
      _notBusy();
      final sources = await _sources(wanted);
      openings = await openingsApart(sources);
      _still(dir);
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
        '$n. [${c.id}] ${_line(c.title)} · ${c.words} · ${_status(c.status)}',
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
    final (book, dir) = _book();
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
    if (path != null && workspace.doc.path == path) _notBusy();
    final source = await workspace.chapterSource(id);
    final block = source == null ? null : await _blockApart(source, from, path);
    _still(dir);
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
    final (book, dir) = _book();
    final text = args['texto'];
    if (text is! String || text.trim().length < 2 || text.length > 200) {
      throw const AiDenied('`texto` pede de 2 a 200 caracteres.');
    }
    final wanted = _wantedChapters(book, args);
    _notBusy();
    final query = SearchQuery(
      text,
      matchCase: args['maiusculas'] == true,
      wholeWord: args['palavra_inteira'] == true,
    );
    if (searchPattern(query) == null) throw const AiDenied('Busca inválida.');
    final sources = await _sources(wanted);
    final (:found, :unread) = await findApart(sources, query, limit: _maxHits);
    _still(dir);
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
          '- [${h.paragraph}] ${_line('${h.before}«${h.match}»${h.after}')}',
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
    final (book, dir) = _book();
    _notBusy();
    final path = workspace.doc.path;
    final at = workspace.book.docAt(path);
    // Uma nota, um rascunho ou um documento de fora não foram liberados.
    if (at == null || at.kind != BookDocKind.chapter) {
      throw const AiDenied('Na tela não há um capítulo do livro.');
    }
    final text = await workspace.doc.selectedText() ?? '';
    _still(dir);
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
      _still(dir);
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

  /// O que a pessoa fez das sugestões desta sessão, pelo texto de agora.
  Future<(String, AiDeed, String)> _decisions() async {
    final (book, dir) = _book();
    _notBusy();
    final mine = _asked.where((a) => a.dir == dir).toList();
    if (mine.isEmpty) {
      throw const AiDenied(
        'Nenhuma sugestão sua desde que o Quill abriu neste livro.',
      );
    }
    final out = StringBuffer();
    final sum = <Decision, int>{};
    for (final c in book.chapters) {
      final here = mine.where((a) => a.id == c.id).toList();
      if (here.isEmpty) continue;
      out.writeln('\n[${c.id}] ${_line(c.title)}');
      final source = await workspace.chapterSource(c.id);
      final asked = [for (final a in here) a.asked];
      final said = source == null ? null : await decisionsApart(source, asked);
      _still(dir);
      if (said == null) {
        out.writeln('- Não deu para ler este capítulo.');
        continue;
      }
      for (final (i, a) in here.indexed) {
        sum[said[i]] = (sum[said[i]] ?? 0) + 1;
        out.writeln(
          '- ${_decided(said[i])}: ${_what(a.asked)}'
          '${a.asked.why.isEmpty ? '' : ' (motivo: ${a.asked.why})'}',
        );
      }
    }
    int n(Decision d) => sum[d] ?? 0;
    return (
      'Aceitas: ${n(Decision.accepted)}. Recusadas: ${n(Decision.rejected)}. '
          'Esperando: ${n(Decision.waiting)}. Em parte, ou o texto mudou '
          'depois: ${n(Decision.other)}.\n$out',
      AiDeed.decisions,
      '',
    );
  }

  static String _decided(Decision d) => switch (d) {
    Decision.waiting => 'esperando',
    Decision.accepted => 'aceita',
    Decision.rejected => 'recusada',
    Decision.other => 'em parte, ou mudou depois',
  };

  static String _what(Asked a) {
    String cut(String s) {
      final line = _line(s);
      return line.length > 90 ? '${line.substring(0, 90)}…' : line;
    }

    return switch (a.kind) {
      AskedKind.edit => 'trocar «${cut(a.was)}» por «${cut(a.now)}»',
      AskedKind.delete => 'apagar «${cut(a.was)}»',
      AskedKind.insert => 'pôr «${cut(a.now)}»',
      AskedKind.move => 'mover «${cut(a.was)}»',
    };
  }

  // --------------------------------------------------------- sugerir --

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
    final (book, dir) = _book();
    void still() {
      _still(dir);
      if (!canSuggest(dir)) {
        throw const AiDenied(
          'A pessoa deixou só ler este livro. Ela pode deixar sugerir mudanças '
          'no Quill, em Arquivo › Preferências › Integração com IA.',
        );
      }
    }

    still();
    final id = args['capitulo'];
    if (id is! String) throw const AiDenied('`capitulo` pede o id, um texto.');
    final node = book.chapters.where((c) => c.id == id).firstOrNull;
    final path = node == null ? null : workspace.book.pathOf(node);
    if (path == null) {
      throw const AiDenied('Esse capítulo não existe. Veja os ids em `livro`.');
    }
    final writer = this.writer();
    if (writer == null) throw const NotNow();
    return (dir: dir, node: node!, path: path, writer: writer, still: still);
  }

  static AiDenied _refused(SuggestionRefused e) => AiDenied(
    'Nada mudou. ${e.at == 0 ? 'No começo' : 'No parágrafo ${e.at}'}: '
    '${_why(e)}',
  );

  static const _notKept = AiDenied(
    'Nada mudou: o motor não conseguiu marcar isso sem mexer no resto. '
    'Tente menos mudanças por vez, ou trechos menores.',
  );

  Future<String> _suggest(String program, Map<String, Object?> args) async {
    final (:dir, :node, :path, :writer, :still) = _target(args);
    final wanted = _wanted(args['mudancas']);
    final AiWriteResult done;
    final int count;
    final List<Asked> asked;
    try {
      (done, count, asked) = await writer.suggest(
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
      );
    } on SuggestionRefused catch (e) {
      throw _refused(e);
    }
    switch (done) {
      case AiWriteResult.nothing:
        throw const AiDenied('Nada mudou: o texto pedido já é o que está lá.');
      case AiWriteResult.notKept:
        throw _notKept;
      case AiWriteResult.done:
        _asked.addAll([
          for (final a in asked) (dir: dir, id: node.id, asked: a),
        ]);
        if (_asked.length > maxAsked) {
          _asked.removeRange(0, _asked.length - maxAsked);
        }
        onDeed(program, AiDeed.suggest, node.title, id: node.id, count: count);
        return 'Pronto: $count '
            '${count == 1 ? 'parágrafo marcado' : 'parágrafos marcados'} na '
            'Revisão de ${_line(node.title)}. A pessoa aceita ou rejeita; '
            '`decisoes` diz o que ela fez. Leia o capítulo de novo antes de '
            'outra sugestão: os índices podem ter mudado.';
    }
  }

  Future<String> _comment(String program, Map<String, Object?> args) async {
    final (:dir, :node, :path, :writer, :still) = _target(args);
    final wanted = _remarks(args['comentarios']);
    final AiWriteResult done;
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
      throw _refused(e);
    }
    if (done != AiWriteResult.done) throw _notKept;
    final count = wanted.length;
    onDeed(program, AiDeed.comment, node.title, id: node.id, count: count);
    return 'Pronto: $count ${count == 1 ? 'comentário' : 'comentários'} em '
        '${_line(node.title)}. O texto não mudou.';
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

  static List<Suggestion> _wanted(Object? list) {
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
      final why = _line(text('motivo') ?? '');
      if (why.length > maxWhy) bad('o `motivo` vai até $maxWhy caracteres.');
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
      if (was == null) bad('falta o `antes`, o trecho que está lá.');
      if (fresh != null || style != null) {
        bad('`novo` e `estilo` só vão com `depois_de`.');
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
      'ele já tem uma sugestão esperando. Peça à pessoa que a aceite ou '
          'rejeite antes de outra.',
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
    RefusedWhy.twice => 'ele é apagado e trocado, ou apagado duas vezes.',
    RefusedWhy.neighbours =>
      'os vizinhos têm outro estilo, e o arquivo não guardaria a volta. Diga à '
          'pessoa que apague este à mão.',
    RefusedWhy.place =>
      'ele já está nesse lugar, ou o lugar é dentro do que se move.',
    RefusedWhy.comment =>
      'há um comentário nele, que se perderia. Peça à pessoa que o resolva, ou '
          'use um trecho que não passe por cima dele.',
    RefusedWhy.marked =>
      'ele é o alvo do sumário ou de uma ligação, que não iria junto. A pessoa '
          'pode movê-lo à mão.',
    RefusedWhy.look =>
      'a formatação dele é diferente da do lugar novo, e se perderia. A pessoa '
          'pode movê-lo à mão.',
    RefusedWhy.everything => 'o capítulo ficaria sem nenhum parágrafo.',
  };

  static String _line(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

typedef _Block = ({
  String text,
  int last,
  int count,
  String style,
  bool tracked,
  List<String> styles,
});

Future<_Block?> _blockApart(ChapterSource s, int from, String? file) =>
    Isolate.run(() => _block(s, from, file));

/// Os parágrafos a partir do [from], num isolate: só o bloco volta dele.
_Block? _block(ChapterSource s, int from, String? file) {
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
    styles: from > 1 || file == null ? const [] : writingStyles(stylesIn(file)),
  );
}
