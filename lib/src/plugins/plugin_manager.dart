// Os plugins do Quill (D-122), para a tela e para os comandos. Facade: junta a
// pasta (PluginStore), os processos (PluginHost) e quem responde (PluginBroker).
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../document/workspace.dart';
import 'plugin_broker.dart';
import 'plugin_host.dart';
import 'plugin_manifest.dart';
import 'plugin_process.dart';
import 'plugin_store.dart';

class PluginManager extends ChangeNotifier {
  PluginManager(
    this.store,
    this.workspace, {
    PluginLauncher launch = launchPluginProcess,
    PluginLimits limits = const PluginLimits(),
  }) {
    _host = PluginHost(launch: launch, limits: limits, onLog: _log);
    reload();
  }

  final PluginStore store;
  final Workspace workspace;
  late final PluginHost _host;

  /// Quem abre as janelas; a página do editor se põe aqui.
  PluginWindows? windows;

  List<InstalledPlugin> _plugins = const [];

  /// Os instalados, pelo nome.
  List<InstalledPlugin> get plugins => _plugins;

  InstalledPlugin? find(String id) =>
      _plugins.where((p) => p.id == id).firstOrNull;

  /// Os que têm um processo aberto agora (o teste de desligar olha).
  @visibleForTesting
  Iterable<String> get processes => _host.running;

  final _busy = <String>{};

  static const maxMessages = 50;
  final _messages = <String, ListQueue<String>>{};

  /// Avisa que chegou uma mensagem. Separado: só a tela Plugins ouve.
  final messagesChanged = ValueNotifier(0);

  /// As últimas mensagens do plugin, só na memória.
  Iterable<String> messagesOf(String id) => _messages[id] ?? const [];

  void _log(String id, String text) {
    final q = _messages[id] ??= ListQueue();
    if (q.length == maxMessages) q.removeFirst();
    q.add(plainText(text, 500));
    messagesChanged.value++;
  }

  /// Lê a pasta de novo.
  void reload() {
    _plugins = store.load();
    notifyListeners();
  }

  /// Lê e confere uma pasta, sem copiar nada. Lança [PluginRefused].
  PluginFiles inspect(String folder) {
    final files = PluginStore.read(Directory(folder));
    if (find(files.manifest.id) != null) {
      throw const PluginRefused(PluginProblem.repeatedId);
    }
    return files;
  }

  /// Instala o que o [inspect] leu e a pessoa aceitou. Lança [PluginRefused].
  void install(PluginFiles files) {
    store.install(files);
    reload();
  }

  /// O que está no disco agora, para a pessoa aceitar de novo.
  PluginFiles current(String id) => PluginStore.read(store.folderOf(id));

  /// Liga com os arquivos [files], os que a pessoa viu.
  void enable(PluginFiles files) {
    store.setMark(files.manifest.id, files.mark);
    _host.stop(files.manifest.id); // um processo com o código velho
    reload();
  }

  /// Desliga: o processo morre na hora, e os comandos saem.
  void disable(String id) {
    _host.stop(id);
    store.setMark(id, null);
    reload();
  }

  void remove(String id) {
    _host.stop(id);
    _messages.remove(id);
    store.remove(id);
    reload();
  }

  /// Roda um comando do plugin, conferindo os arquivos antes.
  Future<PluginResult> run(String id, String command) async {
    if (_busy.contains(id)) {
      return const PluginResult.failed(PluginFailure.busy);
    }
    if (!(find(id)?.on ?? false)) {
      return const PluginResult.failed(PluginFailure.stopped);
    }
    final PluginFiles files;
    try {
      files = current(id);
    } on PluginRefused {
      _host.stop(id);
      reload();
      return const PluginResult.failed(PluginFailure.changed);
    }
    if (store.markOf(id) != files.mark) {
      _host.stop(id);
      reload();
      return const PluginResult.failed(PluginFailure.changed);
    }
    _busy.add(id);
    var running = true;
    final broker = PluginBroker(
      files.manifest,
      workspace,
      windows,
      alive: () => running && (find(id)?.on ?? false),
    );
    try {
      final r = await _host.command(id, files.source, command, broker.answer);
      if (r.detail.isNotEmpty) _log(id, r.detail);
      return r;
    } finally {
      running = false;
      _busy.remove(id);
    }
  }

  @override
  void dispose() {
    _host.dispose();
    messagesChanged.dispose();
    super.dispose();
  }
}
