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
    this.requests = 5000,
  });

  /// O tempo de trabalho de uma chamada, sem a espera pelo Quill e pela pessoa.
  final Duration call;

  /// Quanto um processo parado espera antes de sair.
  final Duration idle;

  /// Quantos pedidos cabem numa chamada: um plugin que pede sem parar não gasta
  /// o tempo dele, gasta o do Quill.
  final int requests;
}

/// Responde um pedido do plugin (o PluginBroker). Um [PluginDenied] vira um
/// erro no Lua, com a mensagem dele.
typedef PluginAnswer = Future<Object?> Function(
  String name,
  Map<String, Object?> args,
);

/// O pedido não pode: a mensagem é para quem escreve o plugin.
class PluginDenied implements Exception {
  const PluginDenied(this.message);
  final String message;

  @override
  String toString() => 'PluginDenied';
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

  /// Os arquivos mudaram desde que a pessoa o ligou: nada rodou.
  changed,

  /// Ainda trabalha na chamada anterior.
  busy,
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
  Future<PluginResult> run(String id, String source) =>
      _use(id, (p) => p.run('$id/plugin.lua', source));

  /// Roda o [command] do plugin [id]. O [source] só vai na primeira vez: o
  /// processo aberto já o tem.
  Future<PluginResult> command(
    String id,
    String source,
    String command,
    PluginAnswer answer,
  ) => _use(id, (p) => p.command('$id/plugin.lua', source, command, answer));

  Future<PluginResult> _use(
    String id,
    Future<PluginResult> Function(_RunningPlugin) work,
  ) async {
    if (_disposed) return const PluginResult.failed(PluginFailure.stopped);
    final plugin = _running[id] ??= _RunningPlugin(
      launch,
      limits,
      onLog: (text) => onLog?.call(id, text),
      onGone: (p) {
        if (identical(_running[id], p)) _running.remove(id);
      },
    );
    final result = await work(plugin);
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

  /// Quem responde a chamada de agora; null: ela não pode pedir nada.
  PluginAnswer? _answer;
  final _work = Stopwatch();
  int _requests = 0;
  bool _waiting = false; // o plugin espera uma resposta
  bool _loaded = false;

  Future<PluginResult> run(String name, String source) =>
      _queued(() => _send(_load(name, source)));

  Future<PluginResult> command(
    String name,
    String source,
    String id,
    PluginAnswer answer,
  ) => _queued(() async {
    if (!_loaded) {
      final r = await _send(_load(name, source), answer);
      if (!r.ok) {
        // Pela metade, ele não serve: a chamada seguinte começa de novo.
        end(PluginFailure.stopped);
        return r;
      }
      _loaded = true;
    }
    return _send({'tipo': 'comando', 'id': id}, answer);
  });

  static Map<String, Object?> _load(String name, String source) => {
    'tipo': 'rodar',
    'nome': name,
    'codigo': source,
  };

  Future<PluginResult> _queued(Future<PluginResult> Function() work) {
    final result = _queue.then((_) => work());
    _queue = result.then((_) {});
    return result;
  }

  Future<PluginResult> _send(
    Map<String, Object?> request, [
    PluginAnswer? answer,
  ]) async {
    // Parado, ou morto pela chamada que estava na frente.
    if (_ended != null) return const PluginResult.failed(PluginFailure.stopped);
    final Uint8List message;
    try {
      message = encodePluginMessage(request);
    } on FormatException {
      return const PluginResult.failed(PluginFailure.badMessage);
    }
    _timer?.cancel();
    if (_process == null && !await _start()) {
      return PluginResult.failed(_ended ?? PluginFailure.notStarted);
    }
    final call = _call = Completer();
    _answer = answer;
    _logs = _requests = 0;
    _work.reset();
    _process!.send(message);
    _countTime();
    return call.future;
  }

  void _countTime() {
    _work.start();
    _timer = Timer(
      _limits.call - _work.elapsed,
      () => end(PluginFailure.timedOut),
    );
  }

  /// Responde um pedido. Enquanto isso, o tempo do plugin não corre.
  Future<void> _ask(String name, Object? args) async {
    _waiting = true;
    _work.stop();
    _timer?.cancel();
    Uint8List message;
    try {
      final answer = _answer;
      if (answer == null) throw const PluginDenied('aqui não dá para pedir');
      if (args is! Map<String, Object?>) {
        throw const PluginDenied('esperava uma tabela com campos');
      }
      message = encodePluginMessage({'valor': ?await answer(name, args)});
    } on PluginDenied catch (e) {
      message = encodePluginMessage({'erro': e.message});
    } on FormatException {
      message = encodePluginMessage({'erro': 'a resposta passou de 1 MB'});
    } on Object catch (e, stack) {
      diagnostics?.error(e, stack);
      message = encodePluginMessage({'erro': 'o Quill não pôde responder'});
    }
    if (_ended != null) return; // desligado enquanto a pessoa respondia
    _waiting = false;
    _process!.send(message);
    _countTime();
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
    if (call == null || _waiting) {
      throw const FormatException('mensagem fora de hora');
    }
    switch (m) {
      case {'tipo': 'log', 'texto': final String text}:
        if (++_logs > _maxLogs) throw const FormatException('linhas demais');
        onLog(text);
      case {'tipo': 'pedir', 'funcao': final String name, 'args': final args}
          when m.length == 3:
        if (++_requests > _limits.requests) {
          throw const FormatException('pedidos demais');
        }
        unawaited(_ask(name, args));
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
    _work.stop();
    _answer = null;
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
    _answer = null;
    unawaited(_output?.cancel());
    _process?.kill();
    onGone(this);
    final call = _call;
    _call = null;
    call?.complete(PluginResult.failed(reason));
  }
}
