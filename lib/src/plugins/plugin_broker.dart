// Quem responde aos pedidos de um plugin (D-122). Proxy de proteção: o plugin
// só chega ao Quill por aqui, e cada pedido passa pela permissão, pelo tamanho
// e pelo estado do documento. As funções são uma lista fechada: não há caminho
// daqui até um `.uno:`, uma macro, um HTML ou um caminho escolhido pelo plugin.
//
// As mensagens de erro são para quem escreve o plugin, como as do Lua: saem na
// tela Plugins, nas últimas mensagens.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' show min;

import 'package:psito_quill_book/chapter_text.dart';

import '../book/book.dart';
import '../book/book_search.dart' show ChapterSource;
import '../document/workspace.dart';
import 'plugin_host.dart';
import 'plugin_manifest.dart';

/// As janelas que um plugin pode abrir. O nome do plugin vai sempre no título,
/// para ele não se passar pelo Quill.
abstract interface class PluginWindows {
  Future<void> message(String plugin, String text);

  /// O botão escolhido, a partir de 0; null se a pessoa fechou.
  Future<int?> question(String plugin, String text, List<String> buttons);

  /// Onde gravar; null se a pessoa desistiu.
  Future<String?> exportPath(String suggestedName, String extension);
}

typedef _Paragraph = ({String text, String style});

/// Um por comando rodado: o que ele leu sai da memória quando o comando acaba.
class PluginBroker {
  PluginBroker(
    this.manifest,
    this.workspace,
    this.windows, {
    required this.alive,
  });

  final PluginManifest manifest;
  final Workspace workspace;
  final PluginWindows? windows;

  /// O plugin continua ligado: a pessoa pode desligá-lo com uma janela aberta.
  final bool Function() alive;

  /// Quantas janelas um comando pode abrir: num laço, elas prenderiam a pessoa.
  static const maxWindows = 20;
  static const maxKept = 64 << 10;

  /// Um bloco de parágrafos vai até onde passar de um destes.
  static const _blockItems = 500, _blockChars = 100000;

  int _windows = 0;

  /// O último texto lido: os blocos seguintes saem dele.
  (Object, List<_Paragraph>)? _read;

  Future<Object?> answer(String name, Map<String, Object?> args) async {
    switch (name) {
      case 'doc.selecao':
        _need(PluginPermission.readDocument);
        _needDocument();
        return await workspace.doc.selectedText() ?? '';
      case 'doc.paragrafos':
        _need(PluginPermission.readDocument);
        _needDocument();
        return _paragraphs('documento', args, () async {
          final copy = await workspace.doc.searchCopy(fresh: true);
          return copy == null ? null : (id: '', path: copy, flat: true);
        });
      case 'livro.capitulos':
        _need(PluginPermission.readBook);
        return _chapters(_book());
      case 'livro.paragrafos':
        _need(PluginPermission.readBook);
        _book();
        final id = _text(args, 'capitulo', 200);
        return _paragraphs(id, args, () async {
          final source = await workspace.chapterSource(id);
          if (source == null) throw const PluginDenied('capítulo não existe');
          return source;
        });
      case 'ui.mensagem':
        final text = _text(args, 'texto', 4000);
        await _window().message(manifest.name, text);
        return null;
      case 'ui.perguntar':
        final text = _text(args, 'texto', 4000);
        final buttons = switch (args['botoes']) {
          final List<Object?> b
              when b.isNotEmpty &&
                  b.length <= 3 &&
                  b.every((x) => x is String && x.trim().isNotEmpty) =>
            [for (final x in b) plainLine(x! as String, 40)],
          _ => throw const PluginDenied('botoes pede de um a três textos'),
        };
        final i = await _window().question(manifest.name, text, buttons);
        return i == null ? null : i + 1; // como as listas do Lua
      case 'guardar':
        _need(PluginPermission.keep);
        return _keep(args['valor']);
      case 'ler':
        _need(PluginPermission.keep);
        return _kept();
      case 'exportar':
        _need(PluginPermission.export);
        return _export(args);
      default:
        throw const PluginDenied('função desconhecida');
    }
  }

  // --------------------------------------------------- as conferências --

  void _need(PluginPermission p) {
    if (!manifest.permissions.contains(p)) {
      throw PluginDenied('falta a permissão "${p.id}" no plugin.json');
    }
  }

  void _needDocument() {
    if (!workspace.doc.isOpen) {
      throw const PluginDenied('nenhum documento aberto');
    }
    if (workspace.doc.busy != null) {
      throw const PluginDenied('o documento está ocupado');
    }
  }

  Book _book() =>
      workspace.book.book ?? (throw const PluginDenied('nenhum livro aberto'));

  PluginWindows _window() {
    final w = windows;
    if (w == null || ++_windows > maxWindows) {
      throw const PluginDenied('janelas demais num comando só');
    }
    return w;
  }

  static String _text(Map<String, Object?> args, String key, int max) {
    final v = args[key];
    final s = v is String ? plainText(v, max) : '';
    if (s.isEmpty) throw PluginDenied('$key pede um texto');
    return s;
  }

  // ---------------------------------------------------------- a leitura --

  List<Object?> _chapters(Book book) => [
    for (final node in book.nodes)
      if (node.kind == BookNodeKind.part)
        for (final c in node.children) _chapter(c, node.title)
      else
        _chapter(node, null),
  ];

  static Map<String, Object?> _chapter(BookNode c, String? part) => {
    'id': c.id,
    'titulo': c.title,
    'parte': ?part,
    'palavras': c.words,
    'status': switch (c.status) {
      ChapterStatus.draft => 'rascunho',
      ChapterStatus.revision => 'revisao',
      ChapterStatus.done => 'pronto',
    },
  };

  /// Um bloco a partir do `de`: `itens` e, se há mais, o `proximo`.
  Future<Object?> _paragraphs(
    String where,
    Map<String, Object?> args,
    Future<ChapterSource?> Function() source,
  ) async {
    final from = switch (args['de']) {
      final int n when n >= 1 => n,
      _ => throw const PluginDenied('de pede um número a partir de 1'),
    };
    final style = switch (args['estilo']) {
      null => null,
      final String s => s,
      _ => throw const PluginDenied('estilo pede um texto'),
    };
    if (from == 1 || _read?.$1 != where) {
      _read = null;
      final s = await source();
      final all = s == null ? null : await Isolate.run(() => _readAll(s));
      if (all == null) throw const PluginDenied('não deu para ler o texto');
      _read = (where, all);
    }
    final all = _read!.$2;
    final items = <Object?>[];
    var chars = 0, i = from - 1;
    for (
      ;
      i < all.length && items.length < _blockItems && chars < _blockChars;
      i++
    ) {
      final p = all[i];
      if (style != null && p.style != style) continue;
      items.add({'indice': i + 1, 'texto': p.text, 'estilo': p.style});
      chars += p.text.length;
    }
    if (i >= all.length) _read = null;
    return {'itens': items, if (i < all.length) 'proximo': i + 1};
  }

  /// No isolate.
  static List<_Paragraph>? _readAll(ChapterSource s) {
    final ChapterText? text;
    try {
      text = s.flat
          ? parseChapterText(File(s.path).readAsStringSync())
          : readChapterText(s.path);
    } on FileSystemException {
      return null;
    }
    return text == null
        ? null
        : [for (final b in text.blocks) (text: b.text, style: b.style)];
  }

  // --------------------------------------------------------- o que grava --

  /// `plugins/<id>.json` dentro do livro. O id já foi conferido: não tem como
  /// apontar para outra pasta.
  File _keptFile() {
    _book();
    final file = File('${workspace.book.dir}/plugins/${manifest.id}.json');
    for (final path in [file.parent.path, file.path]) {
      if (FileSystemEntity.isLinkSync(path)) {
        throw const PluginDenied('a pasta plugins do livro é um link');
      }
    }
    return file;
  }

  Object? _keep(Object? value) {
    final file = _keptFile();
    try {
      if (value == null) {
        if (file.existsSync()) file.deleteSync();
        return null;
      }
      final bytes = utf8.encode(jsonEncode(value));
      if (bytes.length > maxKept) {
        throw const PluginDenied('o valor passa de 64 KB');
      }
      file.parent.createSync(recursive: true);
      File('${file.path}.novo')
        ..writeAsBytesSync(bytes, flush: true)
        ..renameSync(file.path);
      return null;
    } on FileSystemException {
      throw const PluginDenied('não deu para gravar no livro');
    }
  }

  Object? _kept() {
    final file = _keptFile();
    try {
      if (!file.existsSync() || file.lengthSync() > maxKept) return null;
      return jsonDecode(file.readAsStringSync());
    } on FileSystemException {
      throw const PluginDenied('não deu para ler do livro');
    } on FormatException {
      return null; // estragado: como se não houvesse
    }
  }

  /// O que se pode criar: só texto, nada que o sistema execute ao abrir.
  static const exportTypes = ['txt', 'md', 'csv'];

  Future<bool> _export(Map<String, Object?> args) async {
    final content = args['texto'];
    if (content is! String) throw const PluginDenied('texto pede um texto');
    final asked = plainLine(_text(args, 'nome', 200), 120);
    final dot = asked.lastIndexOf('.');
    final typed = dot < 0 ? '' : asked.substring(dot + 1).toLowerCase();
    final known = exportTypes.contains(typed);
    final base = (known ? asked.substring(0, dot) : asked)
        .replaceAll(RegExp(r'[/\\]'), '-')
        .replaceFirst(RegExp(r'^[.\s]+'), '');
    final extension = known ? typed : 'txt';
    final name =
        '${base.isEmpty ? manifest.id : base.substring(0, min(base.length, 100))}'
        '.$extension';
    final path = await _window().exportPath(name, extension);
    if (path == null || !alive()) return false;
    try {
      File(path).writeAsStringSync(content, flush: true);
    } on FileSystemException {
      throw const PluginDenied('não deu para gravar o arquivo');
    }
    return true;
  }
}
