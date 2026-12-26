// As fontes do livro no telefone (D-136): as que o computador mandou, numa
// pasta particular, carregadas só dentro do app e só quando um texto as usa.
//
//   <pasta particular>/fontes/
//     fontes.json      por livro, cada família e os arquivos dela
//     <resumo>.fonte   um arquivo, dividido entre os livros
//
// Para uma que não veio, há quatro livres dentro do app (`assets/fontes/`),
// feitas para ocupar o mesmo espaço das comuns, e as do sistema.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:psito_quill_sync/fonts.dart';

export 'package:psito_quill_sync/fonts.dart' show BookFont, FontGap;

const _inApp = {
  'Gelasio': {'gelasio', 'georgia'},
  'Tinos': {'tinos', 'times new roman', 'times', 'liberation serif'},
  'Arimo': {'arimo', 'arial', 'helvetica', 'liberation sans'},
  'Cascadia Mono': {
    'cascadia mono',
    'cascadia code',
    'consolas',
    'courier new',
    'liberation mono',
  },
};
final _mono = RegExp(r'mono|code|courier|console', caseSensitive: false);
final _sans = RegExp(
  r'sans|verdana|tahoma|calibri|segoe|trebuchet|roboto|lato|inter\b|'
  r'montserrat|poppins|ubuntu|nunito|raleway|gothic|grotesk|futura',
  caseSensitive: false,
);

/// A mais parecida com [family] que o telefone tem.
String alikeFont(String family) {
  final name = family.toLowerCase();
  for (final MapEntry(:key, :value) in _inApp.entries) {
    if (value.contains(name)) return key;
  }
  if (_mono.hasMatch(name)) return 'Cascadia Mono';
  return _sans.hasMatch(name) ? 'sans-serif' : 'serif';
}

/// Se a fonte de dentro do app é a própria, e não uma parecida.
bool _isInApp(String family) =>
    _inApp.keys.any((k) => k.toLowerCase() == family.toLowerCase());

class FontShelf extends ChangeNotifier {
  FontShelf(String root) : _dir = '$root/fontes' {
    _read();
  }
  final String _dir;
  final _books = <String, List<BookFont>>{};

  /// Os arquivos que já estão no Flutter, pelo nome com que entraram. Uma
  /// fonte carregada não se solta.
  final _loaded = <String>{};

  bool knows(String folder) => _books.containsKey(folder);

  BookFont? of(String folder, String family) =>
      _books[folder]?.where((f) => f.family == family).firstOrNull;

  File _file(String hash) => File('$_dir/$hash.fonte');
  bool has(FontFile f) => _file(f.hash).existsSync();

  static String _nameOf(BookFont f) =>
      'livro-${Object.hashAll([for (final x in f.files) x.hash])}';

  /// O nome a dar ao Flutter para [family] no livro [folder]. [writing]: uma
  /// fonte que só permite ver não serve num campo.
  String nameFor(String folder, String family, {bool writing = false}) {
    final f = of(folder, family);
    if (f != null && _loaded.contains(_nameOf(f)) && !(writing && f.viewOnly)) {
      return _nameOf(f);
    }
    return alikeFont(family);
  }

  /// Das [families], as que se mostram com uma parecida, e por quê (null: o
  /// computador ainda não disse).
  Map<String, FontGap?> missing(String folder, Iterable<String> families) => {
    for (final x in families)
      if (nameFor(folder, x) == alikeFont(x) && !_isInApp(x))
        x: of(folder, x)?.gap,
  };

  /// Carrega as [families] do livro antes de o texto aparecer.
  Future<void> prepare(String folder, Iterable<String> families) async {
    for (final family in families) {
      final f = of(folder, family);
      if (f == null || f.files.isEmpty) continue;
      final name = _nameOf(f);
      if (_loaded.contains(name)) continue;
      final loader = FontLoader(name);
      try {
        for (final x in f.files) {
          final bytes = _file(x.hash).readAsBytesSync();
          loader.addFont(Future.value(ByteData.sublistView(bytes)));
        }
        await loader.load();
        _loaded.add(name);
      } on Object {
        // Sumiu do disco ou não se lê: fica a parecida, e a próxima
        // sincronização a traz de novo.
      }
    }
  }

  /// Guarda um arquivo que chegou, já conferido.
  void keepFile(FontFile f, Uint8List bytes) {
    Directory(_dir).createSync(recursive: true);
    final tmp = File('$_dir/.${f.hash}.tmp')
      ..writeAsBytesSync(bytes, flush: true);
    tmp.renameSync(_file(f.hash).path);
  }

  /// O que o livro [folder] usa agora; os arquivos que nenhum livro cita saem.
  void keepBook(String folder, List<BookFont> fonts) {
    if (fonts.isEmpty && !knows(folder)) return;
    final before = jsonEncode(_books[folder]);
    _books[folder] = fonts;
    if (jsonEncode(fonts) == before) return;
    _write();
    notifyListeners();
  }

  void drop(String folder) {
    if (_books.remove(folder) != null) _write();
  }

  File get _list => File('$_dir/fontes.json');

  void _read() {
    try {
      final j = jsonDecode(_list.readAsStringSync());
      if (j case {'livros': final Map<String, Object?> books}) {
        for (final MapEntry(:key, :value) in books.entries) {
          if (value is List<Object?>) {
            _books[key] = [for (final f in value) ?BookFont.fromJson(f)];
          }
        }
      }
    } on FileSystemException {
      return;
    } on FormatException {
      return;
    }
  }

  void _write() {
    Directory(_dir).createSync(recursive: true);
    final tmp = File('$_dir/.fontes.tmp')
      ..writeAsStringSync(jsonEncode({'versao': 1, 'livros': _books}));
    tmp.renameSync(_list.path);
    final used = {
      for (final b in _books.values)
        for (final f in b)
          for (final x in f.files) _file(x.hash).path,
    };
    for (final f in Directory(_dir).listSync().whereType<File>()) {
      if (f.path.endsWith('.fonte') && !used.contains(f.path)) f.deleteSync();
    }
  }
}
