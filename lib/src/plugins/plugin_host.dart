// O lado Dart dos plugins Lua (D-121): cada plugin roda num processo próprio,
// que nasce na primeira chamada e sai depois de um tempo parado. Quem passa do
// tempo ou fala errado é morto, e o editor segue.
import 'dart:async';

import 'package:flutter/services.dart';

import '../diagnostics/diagnostic_log.dart';
import 'plugin_process.dart';
import 'plugin_wire.dart';

class PluginLimits {
  const PluginLimits({
    this.call = const Duration(seconds: 5),
    this.idle = const Duration(seconds: 60),
  });

  /// O tempo de trabalho de uma chamada.
  final Duration call;

  /// Quanto um processo parado espera antes de sair.
  final Duration idle;
}

enum PluginFailure {
  /// O processo não abriu, ou não ligou as travas dele.
  notStarted,

  /// O código do plugin deu erro, ou passou do teto de instruções ou de
  /// memória. O processo continua.
  script,

  /// Passou do tempo, e foi morto.
  timedOut,

  /// Mandou uma mensagem grande demais, quebrada ou fora de hora, e foi morto.
  badMessage,

  /// O processo acabou no meio da chamada.
  died,

  /// O Quill o parou.
  stopped,
}

class PluginResult {
  const PluginResult.ok() : failure = null, detail = '';
  const PluginResult.failed(PluginFailure this.failure, [this.detail = '']);

  final PluginFailure? failure;

  /// O erro do Lua, para quem escreve o plugin: é um texto dele, e nunca vai
  /// ao registro de diagnóstico.
  final String detail;

  bool get ok => failure == null;
}

class PluginHost {
  PluginHost({
    this.launch = launchPluginProcess,
    this.limits = const PluginLimits(),
    this.onLog,
    AssetBundle? bundle,
  }) : _bundle = bundle ?? rootBundle;

  final PluginLauncher launch;
  final PluginLimits limits;

  /// O que o plugin escreveu com o `psito.log`.
  final void Function(String id, String text)? onLog;

  final AssetBundle _bundle;
  final _running = <String, _RunningPlugin>{};
  bool _disposed = false;

  /// Os plugins com um processo aberto agora.
  Iterable<String> get running => _running.keys;

  /// Roda o plugin.lua de `plugins/<id>/`, que vem nos assets.
  Future<PluginResult> runBundled(String id) async =>
      run(id, await _bundle.loadString('plugins/$id/plugin.lua'));

  /// Roda [source] no processo do plugin [id]. Uma chamada de cada vez: a
  /// seguinte espera a anterior.
  Future<PluginResult> run(String id, String source) async {
    if (_disposed) return const PluginResult.failed(PluginFailure.stopped);
    final plugin = _running[id] ??= _RunningPlugin(
      launch,
      limits,
      onLog: (text) => onLog?.call(id, text),
      onGone: (p) {
        if (identical(_running[id], p)) _running.remove(id);
      },
    );
    final result = await plugin.run('$id/plugin.lua', source);
    if (!result.ok && result.failure != PluginFailure.stopped) {
      diagnostics?.event(DiagEvent.pluginFailed);
    }
    return result;
  }

  /// Mata o processo do plugin (desligado, removido).
  void stop(String id) => _running[id]?.end(PluginFailure.stopped);

  void dispose() {
    _disposed = true;
    for (final p in _running.values.toList()) {
      p.end(PluginFailure.stopped);
    }
  }
}

class _RunningPlugin {
  _RunningPlugin(
    this._launch,
    this._limits, {
    required this.onLog,
    required this.onGone,
  });

  /// O processo já corta em 200 linhas por chamada; mais que isto é um
  /// processo que não é mais o nosso.
  static const _maxLogs = 1000;

  final PluginLauncher _launch;
  final PluginLimits _limits;
  final void Function(String text) onLog;
  final void Function(_RunningPlugin) onGone;

  final _reader = PluginMessageReader();
  Future<void> _queue = Future.value();
  PluginProcess? _process;
  StreamSubscription<List<int>>? _output;
  Completer<PluginResult>? _call;
  Timer? _timer;
  PluginFailure? _ended;
  int _logs = 0;

  Future<PluginResult> run(String name, String source) {
    final result = _queue.then((_) => _run(name, source));
    _queue = result.then((_) {});
    return result;
  }

  Future<PluginResult> _run(String name, String source) async {
    // Parado, ou morto pela chamada que estava na frente.
    if (_ended != null) return const PluginResult.failed(PluginFailure.stopped);
    final Uint8List message;
    try {
      message = encodePluginMessage({
        'tipo': 'rodar',
        'nome': name,
        'codigo': source,
      });
    } on FormatException {
      return const PluginResult.failed(PluginFailure.badMessage);
    }
    _timer?.cancel();
    if (_process == null && !await _start()) {
      return PluginResult.failed(_ended ?? PluginFailure.notStarted);
    }
    final call = _call = Completer();
    _logs = 0;
    _timer = Timer(_limits.call, () => end(PluginFailure.timedOut));
    _process!.send(message);
    return call.future;
  }

  Future<bool> _start() async {
    final PluginProcess process;
    try {
      process = await _launch();
    } catch (_) {
      end(PluginFailure.notStarted);
      return false;
    }
    if (_ended != null) {
      process.kill(); // parado enquanto abria
      return false;
    }
    _process = process;
    _output = process.output.listen(_read, onError: (_) {});
    unawaited(
      process.exitCode.then(
        (code) => end(
          code == pluginExitNotConfined
              ? PluginFailure.notStarted
              : PluginFailure.died,
        ),
      ),
    );
    return true;
  }

  void _read(List<int> chunk) {
    try {
      for (final m in _reader.add(chunk)) {
        if (_ended != null) return;
        _handle(m);
      }
    } on FormatException {
      end(PluginFailure.badMessage);
    }
  }

  void _handle(Map<String, Object?> m) {
    final call = _call;
    if (call == null) throw const FormatException('mensagem sem chamada');
    switch (m) {
      case {'tipo': 'log', 'texto': final String text}:
        if (++_logs > _maxLogs) throw const FormatException('linhas demais');
        onLog(text);
      case {'tipo': 'fim', 'erro': final String error}:
        _finish(PluginResult.failed(PluginFailure.script, error));
      case {'tipo': 'fim'} when m.length == 1:
        _finish(const PluginResult.ok());
      default:
        throw const FormatException('mensagem desconhecida');
    }
  }

  void _finish(PluginResult result) {
    _timer?.cancel();
    _timer = Timer(_limits.idle, () => end(PluginFailure.stopped));
    final call = _call;
    _call = null;
    call?.complete(result);
  }

  /// O fim do processo, pelo motivo que chegar primeiro.
  void end(PluginFailure reason) {
    if (_ended != null) return;
    _ended = reason;
    _timer?.cancel();
    unawaited(_output?.cancel());
    _process?.kill();
    onGone(this);
    final call = _call;
    _call = null;
    call?.complete(PluginResult.failed(reason));
  }
}
