// Os plugins no disco (D-122): um por pasta em ~/.config/psito-quill/plugins/,
// e o plugins.json ao lado, que diz quais a pessoa ligou.
//
// Ligar guarda a marca dos arquivos daquele momento. Se eles mudam depois, o
// plugin fica desligado até a pessoa confirmar de novo. A marca pega uma
// mudança (outra versão copiada por cima), e não um ataque: quem escreve nesta
// pasta também escreve no plugins.json.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'plugin_manifest.dart';

/// Uma pasta de plugin lida e conferida, antes de instalar ou de rodar.
class PluginFiles {
  const PluginFiles(this.manifest, this.source, this.mark, this._files);

  final PluginManifest manifest;

  /// O plugin.lua.
  final String source;
  final String mark;
  final Map<String, Uint8List> _files;
}

enum PluginState { off, on, changed, broken }

class InstalledPlugin {
  const InstalledPlugin(this.id, this.manifest, this.state);
  final String id;

  /// null: a pasta não se lê mais (só dá para remover).
  final PluginManifest? manifest;
  final PluginState state;

  bool get on => state == PluginState.on;
}

class PluginStore {
  PluginStore(this.dir, this.stateFile);

  final Directory dir;
  final File stateFile;

  static const maxFiles = 50;
  static const maxBytes = 1 << 20;

  /// O plugin.lua vai numa mensagem de 1 MB, com os escapes do JSON.
  static const maxSource = 256 << 10;

  /// Lê [folder] inteira, sem seguir links. Lança [PluginRefused].
  static PluginFiles read(Directory folder) {
    final files = <String, Uint8List>{};
    var bytes = 0;
    void walk(Directory d, String prefix) {
      for (final e in d.listSync(followLinks: false)) {
        final name = e.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
        // O .git de quem escreve o plugin fica de fora.
        if (name.startsWith('.')) continue;
        switch (FileSystemEntity.typeSync(e.path, followLinks: false)) {
          case FileSystemEntityType.directory:
            walk(Directory(e.path), '$prefix$name/');
          case FileSystemEntityType.file:
            final f = File(e.path);
            if (files.length == maxFiles ||
                (bytes += f.lengthSync()) > maxBytes) {
              throw const PluginRefused(PluginProblem.tooBig);
            }
            files['$prefix$name'] = f.readAsBytesSync();
          default:
            throw const PluginRefused(PluginProblem.specialFile);
        }
      }
    }

    try {
      // Antes de andar pela pasta: a pessoa pode ter escolhido a dela inteira.
      for (final name in const ['plugin.json', 'plugin.lua']) {
        final type = FileSystemEntity.typeSync(
          '${folder.path}/$name',
          followLinks: false,
        );
        if (type != FileSystemEntityType.file) {
          throw PluginRefused(
            type == FileSystemEntityType.link
                ? PluginProblem.specialFile
                : PluginProblem.notAPlugin,
          );
        }
      }
      walk(folder, '');
      if (files['plugin.lua']!.length > maxSource) {
        throw const PluginRefused(PluginProblem.tooBig);
      }
      return PluginFiles(
        PluginManifest.parse(utf8.decode(files['plugin.json']!)),
        utf8.decode(files['plugin.lua']!),
        _markOf(files),
        files,
      );
    } on FileSystemException {
      throw const PluginRefused(PluginProblem.disk);
    } on FormatException {
      throw const PluginRefused(PluginProblem.badManifest);
    }
  }

  /// FNV-1a de 64 bits dos nomes, dos tamanhos e dos bytes, na ordem dos nomes.
  static String _markOf(Map<String, Uint8List> files) {
    var h = 0xcbf29ce484222325;
    void add(List<int> bytes) {
      for (final b in bytes) {
        h = (h ^ b) * 0x100000001b3;
      }
    }

    for (final name in files.keys.toList()..sort()) {
      add(utf8.encode('$name\u0000${files[name]!.length}\u0000'));
      add(files[name]!);
    }
    return h.toUnsigned(64).toRadixString(16);
  }

  Directory folderOf(String id) => Directory('${dir.path}/$id');

  /// Os instalados, pelo nome.
  List<InstalledPlugin> load() {
    final marks = _marks();
    final out = <InstalledPlugin>[];
    final List<FileSystemEntity> entries;
    try {
      entries = dir.listSync(followLinks: false);
    } on FileSystemException {
      return const []; // ainda não há nenhum
    }
    for (final e in entries.whereType<Directory>()) {
      final id = e.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
      if (!PluginManifest.isId(id)) continue;
      try {
        final f = read(e);
        final mark = marks[id];
        out.add(
          InstalledPlugin(
            id,
            f.manifest,
            f.manifest.id != id
                ? PluginState.broken
                : mark == null
                ? PluginState.off
                : mark == f.mark
                ? PluginState.on
                : PluginState.changed,
          ),
        );
      } on PluginRefused {
        out.add(InstalledPlugin(id, null, PluginState.broken));
      }
    }
    String key(InstalledPlugin p) => (p.manifest?.name ?? p.id).toLowerCase();
    return out..sort((a, b) => key(a).compareTo(key(b)));
  }

  /// Copia o que foi lido e mostrado à pessoa (e não a pasta, que pode ter
  /// mudado). Entra desligado. Lança [PluginRefused].
  void install(PluginFiles files) {
    final target = folderOf(files.manifest.id);
    if (FileSystemEntity.typeSync(target.path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw const PluginRefused(PluginProblem.repeatedId);
    }
    // Primeiro ao lado, com um nome que nenhum id tem: uma cópia pela metade
    // nunca aparece como um plugin.
    final temp = Directory('${dir.path}/.novo');
    try {
      if (temp.existsSync()) temp.deleteSync(recursive: true);
      for (final MapEntry(key: name, value: bytes) in files._files.entries) {
        File('${temp.path}/$name')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes, flush: true);
      }
      _setMark(files.manifest.id, null);
      temp.renameSync(target.path);
    } on FileSystemException {
      try {
        if (temp.existsSync()) temp.deleteSync(recursive: true);
      } on FileSystemException {
        // Fica: a próxima instalação a apaga.
      }
      throw const PluginRefused(PluginProblem.disk);
    }
  }

  /// Apaga a pasta do plugin. O que ele guardou dentro dos livros fica.
  void remove(String id) {
    try {
      final folder = folderOf(id);
      if (folder.existsSync()) folder.deleteSync(recursive: true);
      _setMark(id, null);
    } on FileSystemException {
      throw const PluginRefused(PluginProblem.disk);
    }
  }

  /// Liga com a marca dos arquivos que a pessoa aceitou, ou desliga (null).
  void setMark(String id, String? mark) {
    try {
      _setMark(id, mark);
    } on FileSystemException {
      throw const PluginRefused(PluginProblem.disk);
    }
  }

  String? markOf(String id) => _marks()[id];

  void _setMark(String id, String? mark) {
    final marks = _marks();
    if (marks[id] == mark) return;
    mark == null ? marks.remove(id) : marks[id] = mark;
    stateFile.parent.createSync(recursive: true);
    File('${stateFile.path}.novo')
      ..writeAsStringSync(jsonEncode({'ligados': marks}), flush: true)
      ..renameSync(stateFile.path); // atômico
  }

  Map<String, String> _marks() {
    try {
      final json = jsonDecode(stateFile.readAsStringSync());
      if (json case {'ligados': final Map<String, Object?> on}) {
        return {
          for (final MapEntry(:key, :value) in on.entries)
            if (value is String) key: value,
        };
      }
    } on Exception {
      // Sem o arquivo, ou quebrado: todos desligados.
    }
    return {};
  }
}
