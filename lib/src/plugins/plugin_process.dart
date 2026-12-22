// O processo de um plugin (D-121), atrás de uma porta: os testes de unidade
// põem um de mentira no lugar.
import 'dart:async';
import 'dart:io';

/// O executável não ligou as travas do processo, e por isso não rodou nada
/// (o `kExitNotConfined` do `plugin/main.cc`).
const pluginExitNotConfined = 78;

abstract interface class PluginProcess {
  Stream<List<int>> get output;
  Future<int> get exitCode;
  void send(List<int> bytes);
  void kill();
}

typedef PluginLauncher = Future<PluginProcess> Function();

/// O executável vai no bundle, ao lado das bibliotecas.
String pluginExecutable() =>
    '${File(Platform.resolvedExecutable).parent.path}/lib/psito-quill-plugin';

/// Abre o executável sem o ambiente do Quill (a pasta da pessoa, a sessão) e
/// sem pasta de trabalho.
Future<PluginProcess> launchPluginProcess([String? executable]) async =>
    _SystemPluginProcess(
      await Process.start(
        executable ?? pluginExecutable(),
        const [],
        workingDirectory: '/',
        environment: const {},
        includeParentEnvironment: false,
      ),
    );

class _SystemPluginProcess implements PluginProcess {
  _SystemPluginProcess(this._process) {
    // O plugin que morreu antes de ler não é um erro daqui: o fim do processo
    // já conta a história.
    unawaited(_process.stdin.done.then((_) {}, onError: (_) {}));
    unawaited(_process.stderr.drain<void>());
  }

  final Process _process;

  @override
  Stream<List<int>> get output => _process.stdout;

  @override
  Future<int> get exitCode => _process.exitCode;

  @override
  void send(List<int> bytes) => _process.stdin.add(bytes);

  @override
  void kill() => _process.kill(ProcessSignal.sigkill);
}
