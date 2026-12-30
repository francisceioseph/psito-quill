// Quem responde aos pedidos da IA (D-155). Proxy de proteção, como o
// PluginBroker, com outra licença: a da IA é por livro, dada neste computador.
// Só alcança o manuscrito: as notas, as batidas, os rascunhos, a referência e
// os comentários não têm caminho por aqui. Ela não escreve: com outra licença,
// sugere, e a sugestão espera a pessoa na Revisão (D-157).
//
// As respostas são para o modelo ler: texto corrido, que gasta menos do que
// JSON, sem nenhum caminho de arquivo.
import 'dart:io';
import 'dart:isolate';

import 'package:psito_quill_book/odt_zip.dart';

import '../book/book.dart';
import '../book/book_search.dart' show ChapterSource;
import '../diagnostics/diagnostic_log.dart';
import '../document/chapter_swap.dart' show NotNow;
import '../document/search.dart';
import '../document/suggestions.dart';
import '../document/workspace.dart';
import 'ai_channel.dart';
import 'ai_writer.dart';

/// O que uma IA fez, para a lista das Preferências: sem o texto.
enum AiDeed { list, chapter, search, selection, suggest }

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

  /// Uma chamada: uns 10 mil tokens de texto novo e antigo.
  static const maxChanges = 100, maxChangeChars = 60000;

  Future<AiAnswer> answer(AiRequest r) async {
    try {
      if (r.tool == 'sugerir') {
        return (text: await _suggest(r.program, r.args), failed: false);
      }
      final (text, deed, where) = switch (r.tool) {
        'livro' => _list(),
        'ler_capitulo' => await _chapter(r.args),
        'procurar' => await _search(r.args),
        'selecao' => await _selection(),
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

  (String, AiDeed, String) _list() {
    final (book, _) = _book();
    final out = StringBuffer(
      'Livro: ${_line(book.title)}\n'
      'Capítulos (${book.chapters.length}), na ordem: '
      'número. [id] título · palavras · status\n',
    );
    var n = 0;
    void chapter(BookNode c) => out.writeln(
      '${++n}. [${c.id}] ${_line(c.title)} · ${c.words} · ${_status(c.status)}',
    );
    for (final node in book.nodes) {
      if (node.isPart) {
        out.writeln('\nParte: ${_line(node.title)}');
        node.children.forEach(chapter);
      } else {
        chapter(node);
      }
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
    final block = source == null
        ? null
        : await Isolate.run(() => _block(source, from));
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
      'e um travado tem uma nota, uma imagem, uma tabela ou uma lista.\n',
    );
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
    _notBusy();
    final r = await workspace.searchBook(
      SearchQuery(
        text,
        matchCase: args['maiusculas'] == true,
        wholeWord: args['palavra_inteira'] == true,
      ),
    );
    _still(dir);
    final order = {for (final (i, c) in book.chapters.indexed) c.id: i + 1};
    final out = StringBuffer(
      'Ocorrências: ${r.total}, em ${r.chapters.length} capítulos.\n',
    );
    if (r.unread > 0) {
      out.writeln('Não deu para ler ${r.unread} capítulos.');
    }
    var shown = 0;
    for (final c in r.chapters) {
      out.writeln(
        '\n${order[c.id] ?? '?'}. [${c.id}] ${_line(c.title)}: ${c.total}',
      );
      for (final h in c.hits.take(_maxHits - shown)) {
        out.writeln('- …${_line('${h.before}«${h.match}»${h.after}')}…');
        shown++;
      }
    }
    if (shown < r.total) {
      out.writeln('\nSó as primeiras $shown vão com o trecho.');
    }
    return (out.toString(), AiDeed.search, '');
  }

  Future<(String, AiDeed, String)> _selection() async {
    final (_, dir) = _book();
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
    if (text.isEmpty) throw const AiDenied('Nada está selecionado.');
    if (text.length > _maxSelection) {
      throw const AiDenied(
        'A seleção é grande demais. Leia o capítulo com `ler_capitulo`.',
      );
    }
    return (
      'Seleção em ${_line(at.title)} [${at.id}]:\n\n$text',
      AiDeed.selection,
      at.title,
    );
  }

  // --------------------------------------------------------- sugerir --

  Future<String> _suggest(String program, Map<String, Object?> args) async {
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
    final wanted = _wanted(args['mudancas']);
    final node = book.chapters.where((c) => c.id == id).firstOrNull;
    final path = node == null ? null : workspace.book.pathOf(node);
    if (path == null) {
      throw const AiDenied('Esse capítulo não existe. Veja os ids em `livro`.');
    }
    final writer = this.writer();
    if (writer == null) throw const NotNow();
    final AiWriteResult done;
    final int count;
    try {
      (done, count) = await writer.suggest(
        dir,
        id,
        path,
        wanted,
        program: program,
        still: still,
      );
    } on SuggestionRefused catch (e) {
      throw AiDenied(
        'Nada mudou. ${e.at == 0 ? 'No começo' : 'No parágrafo ${e.at}'}: '
        '${_why(e.why)}',
      );
    }
    switch (done) {
      case AiWriteResult.nothing:
        throw const AiDenied('Nada mudou: o texto pedido já é o que está lá.');
      case AiWriteResult.notKept:
        throw const AiDenied(
          'Nada mudou: o motor não conseguiu marcar isso sem mexer no resto. '
          'Tente menos mudanças por vez, ou trechos menores.',
        );
      case AiWriteResult.done:
        onDeed(program, AiDeed.suggest, node!.title, id: id, count: count);
        return 'Pronto: $count '
            '${count == 1 ? 'parágrafo marcado' : 'parágrafos marcados'} na '
            'Revisão de ${_line(node.title)}. A pessoa aceita ou rejeita. '
            'Leia o capítulo de novo antes de outra sugestão: os índices podem '
            'ter mudado.';
    }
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
        out.add(SuggestInsert(after, fresh, style));
        continue;
      }
      if (at == null || at < 1) bad('falta o `paragrafo` ou o `depois_de`.');
      if (was == null) bad('falta o `antes`, o trecho que está lá.');
      if (fresh != null || style != null) {
        bad('`novo` e `estilo` só vão com `depois_de`.');
      }
      if (delete == (now != null)) bad('diga `depois` ou `apagar`, um só.');
      out.add(delete ? SuggestDelete(at, was) : SuggestEdit(at, was, now!));
    }
    return out;
  }

  static String _why(RefusedWhy why) => switch (why) {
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
    RefusedWhy.style => 'o capítulo não usa esse `estilo`.',
    RefusedWhy.empty =>
      'ele está vazio. Para pôr um texto, use `depois_de` e `novo`.',
    RefusedWhy.twice => 'ele é apagado e trocado, ou apagado duas vezes.',
    RefusedWhy.neighbours =>
      'os vizinhos têm outro estilo, e o arquivo não guardaria a volta. Diga à '
          'pessoa que apague este à mão.',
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
});

/// Os parágrafos a partir do [from], num isolate: só o bloco volta dele.
_Block? _block(ChapterSource s, int from) {
  final String? xml;
  try {
    xml = s.flat ? File(s.path).readAsStringSync() : readOdtContent(s.path);
  } on FileSystemException {
    return null;
  }
  if (xml == null) return null;
  final PendingDoc(:doc, :pending, :commonStyle) = PendingDoc.parse(xml);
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
    tracked: doc.tracked,
  );
}
