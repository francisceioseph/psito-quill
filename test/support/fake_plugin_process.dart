import 'dart:async';
import 'dart:convert';

import 'package:psito_quill/src/plugins/plugin_process.dart';
import 'package:psito_quill/src/plugins/plugin_wire.dart';

/// O processo de um plugin de mentira: o teste escreve as respostas.
class FakePluginProcess implements PluginProcess {
  FakePluginProcess({this.onRun});

  /// Chamado a cada pedido, com o código.
  final void Function(FakePluginProcess p, String source)? onRun;

  final _output = StreamController<List<int>>();
  final _exit = Completer<int>();
  final _reader = PluginMessageReader();
  final names = <String>[];
  bool killed = false;

  void say(String text) => reply({'tipo': 'log', 'texto': text});
  void finish([String? error]) => reply({'tipo': 'fim', 'erro': ?error});
  void reply(Map<String, Object?> m) => raw(encodePluginMessage(m));
  void raw(List<int> bytes) => _output.add(bytes);
  void rawBody(String body) {
    final bytes = utf8.encode(body);
    raw([bytes.length, 0, 0, 0, ...bytes]);
  }

  void exit(int code) {
    if (!_exit.isCompleted) _exit.complete(code);
  }

  @override
  Stream<List<int>> get output => _output.stream;
  @override
  Future<int> get exitCode => _exit.future;
  @override
  void send(List<int> bytes) {
    for (final m in _reader.add(bytes)) {
      names.add(m['nome']! as String);
      onRun?.call(this, m['codigo']! as String);
    }
  }

  @override
  void kill() {
    killed = true;
    exit(-9);
  }
}
