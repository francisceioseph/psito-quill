// Um plugin de teste numa pasta, e o gerente dele com um processo de mentira.
import 'dart:convert';
import 'dart:io';

import 'package:psito_quill/src/plugins/plugin_host.dart';
import 'package:psito_quill/src/plugins/plugin_manager.dart';
import 'package:psito_quill/src/plugins/plugin_store.dart';

import 'fake_plugin_process.dart';
import 'harness.dart';

Map<String, Object?> manifestJson({
  Object? id = 'eu.contar',
  Object? name = 'Contador de falas',
  Object? api = 1,
  List<Object?> permissions = const [],
  Object? commands = const [
    {'id': 'contar', 'nome': 'Contar as falas', 'icone': 'lista'},
  ],
}) => {
  'id': id,
  'nome': name,
  'versao': '1.0',
  'autor': 'Uma Pessoa',
  'api': api,
  'permissoes': permissions,
  'comandos': commands,
};

/// Escreve a pasta e diz o caminho.
String writePlugin(
  Directory dir,
  Map<String, Object?> manifest, {
  String source = 'psito.log(1)',
}) {
  dir.createSync(recursive: true);
  File('${dir.path}/plugin.json').writeAsStringSync(jsonEncode(manifest));
  File('${dir.path}/plugin.lua').writeAsStringSync(source);
  return dir.path;
}

/// O gerente numa pasta do [h]; cada processo aberto fica em [opened].
PluginManager pluginManager(
  Harness h, {
  void Function(FakePluginProcess p, String id)? onCommand,
  List<FakePluginProcess>? opened,
  PluginLimits limits = const PluginLimits(),
}) => PluginManager(
  PluginStore(
    Directory('${h.dir.path}/config/plugins'),
    File('${h.dir.path}/config/plugins.json'),
  ),
  h.workspace,
  limits: limits,
  launch: () async {
    final p = FakePluginProcess(onCommand: onCommand);
    opened?.add(p);
    return p;
  },
);
