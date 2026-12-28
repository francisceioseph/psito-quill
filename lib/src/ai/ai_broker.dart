// Quem responde aos pedidos da IA (D-155). Proxy de proteção, como o
// PluginBroker, com outra licença: a da IA é por livro, dada neste computador.
// Por enquanto só lê, e só o manuscrito: as notas, as batidas, os rascunhos, a
// referência e os comentários não têm caminho por aqui.
//
// As respostas são para o modelo ler: texto corrido, que gasta menos do que
// JSON, sem nenhum caminho de arquivo.
import 'dart:io';
import 'dart:isolate';

import 'package:psito_quill_book/odt_zip.dart';
import 'package:psito_quill_book/paragraphs.dart';

import '../book/book.dart';
import '../book/book_search.dart' show ChapterSource;
import '../diagnostics/diagnostic_log.dart';
import '../document/search.dart';
import '../document/workspace.dart';
import 'ai_channel.dart';

/// O que uma IA fez, para a lista das Preferências: sem o texto.
enum AiDeed { list, chapter, search, selection }

/// Uma recusa, com o recado para a IA.
class AiDenied implements Exception {
  const AiDenied(this.message);
  final String message;
}

class AiBroker {
  AiBroker(this.workspace, {required this.canRead, required this.onDeed});

  final Workspace workspace;

  /// A pessoa liberou o livro da pasta [dir], e a integração está ligada.
  final bool Function(String dir) canRead;
  final void Function(String program, AiDeed deed, String where) onDeed;

  /// Um bloco de capítulo: uns 10 mil tokens, o que os programas aceitam numa
  /// resposta sem reclamar.
  static const blockChars = 30000;
  static const _maxHits = 100, _maxSelection = 100000;

  Future<AiAnswer> answer(AiRequest r) async {
    try {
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
        'Há alterações por aceitar na Revisão; o texto apagado não aparece.',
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
  final doc = parseParagraphs(xml);
  final uses = <String, int>{};
  for (final p in doc.paras) {
    if (!p.locked) uses[p.style] = (uses[p.style] ?? 0) + 1;
  }
  final common = uses.isEmpty
      ? 'nenhum'
      : uses.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  final out = StringBuffer();
  var i = from - 1;
  while (i < doc.paras.length) {
    final p = doc.paras[i];
    final note = p.locked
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
