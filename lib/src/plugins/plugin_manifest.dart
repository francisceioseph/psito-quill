// O plugin.json (D-122): quem é o plugin, o que ele pede e os comandos dele. O
// arquivo é de outra pessoa: tudo o que passa daqui já foi conferido.
import 'dart:convert';

/// A versão da API que este Quill entende.
const pluginApi = 1;

/// O que um plugin pode pedir. Não há rede, arquivos nem programas.
enum PluginPermission {
  readDocument('documento:ler'),
  propose('documento:propor'),
  readBook('livro:ler'),
  keep('guardar'),
  export('exportar');

  const PluginPermission(this.id);
  final String id;

  static PluginPermission? of(Object? id) {
    for (final p in values) {
      if (p.id == id) return p;
    }
    return null;
  }
}

/// Por que o Quill recusa um plugin. A tela diz o motivo.
enum PluginProblem {
  /// Não há plugin.json ou plugin.lua na pasta.
  notAPlugin,

  /// O plugin.json não é um JSON que se leia, ou falta um campo.
  badManifest,

  /// O id tem algo além de letras minúsculas, números, pontos e hifens.
  badId,

  /// Outro plugin instalado, ou outro comando do plugin, já usa o id.
  repeatedId,

  /// Feito para outra versão da API.
  otherApi,

  /// Pede uma permissão que não existe.
  unknownPermission,

  /// Tem um link, ou algo que não é um arquivo comum.
  specialFile,

  /// Arquivos demais, ou grandes demais.
  tooBig,

  /// Não deu para ler ou gravar no disco.
  disk,
}

class PluginRefused implements Exception {
  const PluginRefused(this.problem);
  final PluginProblem problem;

  @override
  String toString() => 'PluginRefused(${problem.name})';
}

class PluginCommand {
  const PluginCommand({required this.id, required this.name, this.icon = ''});
  final String id, name;

  /// Um nome da lista do Quill (`pluginIcon`); outro vira o ícone padrão.
  final String icon;
}

class PluginManifest {
  const PluginManifest({
    required this.id,
    required this.name,
    required this.version,
    required this.author,
    required this.permissions,
    required this.commands,
  });

  final String id, name, version, author;
  final Set<PluginPermission> permissions;
  final List<PluginCommand> commands;

  /// O id de um comando no [CommandRegistry].
  String commandId(PluginCommand c) => 'plugin:$id/${c.id}';

  static final _id = RegExp(r'^[a-z0-9]+([.-][a-z0-9]+)*$');

  /// Sem `/`, `..` ou espaços: o id é também o nome de uma pasta.
  static bool isId(Object? v) =>
      v is String && v.length <= 64 && _id.hasMatch(v);

  static const maxCommands = 30;

  /// Lança [PluginRefused].
  factory PluginManifest.parse(String text) {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw const PluginRefused(PluginProblem.badManifest);
    }
    if (decoded is! Map<String, Object?>) {
      throw const PluginRefused(PluginProblem.badManifest);
    }
    final json = decoded;
    // Antes do resto: o de uma versão nova pode ter outros campos.
    if (json['api'] != pluginApi) {
      throw PluginRefused(
        json['api'] is int ? PluginProblem.otherApi : PluginProblem.badManifest,
      );
    }
    String line(Map<Object?, Object?> from, String key, int max) {
      final v = from[key];
      final s = v is String ? plainLine(v, max) : '';
      if (s.isEmpty) throw const PluginRefused(PluginProblem.badManifest);
      return s;
    }

    String id(Map<Object?, Object?> from) {
      if (from['id'] == null) {
        throw const PluginRefused(PluginProblem.badManifest);
      }
      if (!isId(from['id'])) throw const PluginRefused(PluginProblem.badId);
      return from['id']! as String;
    }

    List<Object?> list(String key) => switch (json[key]) {
      final List<Object?> v => v,
      _ => throw const PluginRefused(PluginProblem.badManifest),
    };

    final commands = <PluginCommand>[];
    for (final c in list('comandos')) {
      if (c is! Map || commands.length == maxCommands) {
        throw const PluginRefused(PluginProblem.badManifest);
      }
      final cid = id(c);
      if (commands.any((o) => o.id == cid)) {
        throw const PluginRefused(PluginProblem.repeatedId);
      }
      commands.add(
        PluginCommand(
          id: cid,
          name: line(c, 'nome', 60),
          icon: c['icone'] is String ? c['icone'] as String : '',
        ),
      );
    }
    return PluginManifest(
      id: id(json),
      name: line(json, 'nome', 60),
      version: line(json, 'versao', 20),
      author: line(json, 'autor', 60),
      permissions: {
        for (final p in list('permissoes'))
          PluginPermission.of(p) ??
              (throw const PluginRefused(PluginProblem.unknownPermission)),
      },
      commands: commands,
    );
  }
}

/// Os controles e as marcas que mudam a direção do texto: com eles, um nome
/// poderia aparecer na tela diferente do que é.
final _hidden = RegExp(
  '[\u0000-\u0008\u000B-\u001F\u007F-\u009F\u200B\u200E\u200F'
  '\u2028-\u202E\u2060-\u206F\uFEFF]',
);

/// Um texto de plugin numa linha só, até [max] caracteres.
String plainLine(String text, int max) =>
    plainText(text.replaceAll(RegExp(r'\s+'), ' '), max);

/// Um texto de plugin que pode ter várias linhas.
String plainText(String text, int max) {
  final s = text.replaceAll(_hidden, '').trim();
  if (s.length <= max) return s;
  // Por caractere inteiro: um emoji cortado ao meio não se desenha.
  final cut = String.fromCharCodes(s.runes.take(max - 1));
  return '${cut.trimRight()}…';
}
