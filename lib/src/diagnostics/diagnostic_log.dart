// O registro de diagnóstico (D-118): desligado por padrão, só neste
// computador, e sem como dizer de quem é.
//
// A segurança vem do formato, não de um filtro: nenhuma função daqui aceita
// um texto livre para gravar. O que entra é um [DiagEvent], o id de um comando
// (uma constante do código), um número de erro do sistema, o tipo de uma
// exceção e o lugar no código do Quill. A mensagem de uma exceção nunca entra:
// ela traz caminhos e, num FormatException, o próprio texto do livro.
//
// O tempo é contado do começo da sessão: não há data nem hora, para o registro
// não dizer quando a pessoa escreve. Também não há nome da máquina, da conta,
// do arquivo ou do livro, nem um número que ligue uma sessão a outra.
//
//   ~/.config/psito-quill/diagnostico/
//     atual.log         a sessão aberta (até 64 KB: o começo velho sai)
//     problema-1.log    a última sessão com um problema; até a 5
//
// Uma sessão sem problema se apaga ao fechar. O `atual.log` que sobra é de uma
// sessão que caiu, e vira um "problema" na próxima vez.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../settings/config_dir.dart';

/// Tudo o que o registro sabe dizer, além de um comando e de um erro.
enum DiagEvent {
  started('inicio'),
  engineReady('motor-pronto'),
  engineFailed('motor-falhou', problem: true),
  opened('documento-abriu'),
  openFailed('documento-nao-abriu', problem: true),
  activated('aba-na-tela'),
  closed('documento-fechou'),
  saved('salvou'),
  saveFailed('nao-salvou', problem: true),
  copyFailed('copia-falhou', problem: true),
  convertFailed('conversao-falhou', problem: true),
  printFailed('impressao-falhou', problem: true),
  pluginFailed('plugin-falhou', problem: true),
  bookFailed('livro-falhou', problem: true),
  chapterFailed('capitulo-falhou', problem: true),
  marked('marcado-pela-pessoa', problem: true),
  crashed('a-sessao-caiu', problem: true),
  ended('fim');

  const DiagEvent(this.tag, {this.problem = false});
  final String tag;

  /// A sessão fica guardada ao fechar.
  final bool problem;
}

/// O registro da sessão, ou null: desligado (o padrão). Um só para o app, como
/// o motor; trocado nos testes.
DiagnosticLog? diagnostics;

/// `~/.config/psito-quill/diagnostico`.
Directory diagnosticsDir() => Directory('${quillConfigDir().path}/diagnostico');

/// Liga ou desliga o registro no meio da sessão (a preferência).
void setDiagnostics(bool on, {Directory? dir}) {
  if (on == (diagnostics != null)) return;
  if (on) {
    diagnostics = DiagnosticLog.start(dir ?? diagnosticsDir());
  } else {
    diagnostics?.end();
    diagnostics = null;
  }
}

class DiagnosticLog {
  DiagnosticLog._(this.dir, this._file);

  final Directory dir;
  final RandomAccessFile _file;
  final _clock = Stopwatch()..start();
  bool _problem = false, _open = true;

  static const maxBytes = 64 << 10;
  static const maxKept = 5;

  static File _current(Directory dir) => File('${dir.path}/atual.log');
  static File _kept(Directory dir, int n) =>
      File('${dir.path}/problema-$n.log');

  /// null: sem onde gravar, ou outro Quill aberto já grava aqui. O registro
  /// nunca impede o Quill de abrir.
  static DiagnosticLog? start(Directory dir, {String? appVersion}) {
    RandomAccessFile? file;
    try {
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
        Process.runSync('chmod', ['700', dir.path]);
      }
      file = _current(dir).openSync(mode: FileMode.append);
      file.lockSync();
      if (file.lengthSync() > 0) {
        // Sobrou de uma sessão que caiu.
        file.writeStringSync('${DiagEvent.crashed.tag}\n');
        _keep(dir);
        file.closeSync();
        file = _current(dir).openSync(mode: FileMode.append)..lockSync();
      }
      final log = DiagnosticLog._(dir, file);
      log._write(
        DiagEvent.started.tag,
        'quill=${versionOf(appVersion ?? _bundledVersion())}',
      );
      return log;
    } on FileSystemException {
      try {
        file?.closeSync();
      } on FileSystemException {
        // Já fechado.
      }
      return null;
    }
  }

  /// O `atual.log` vira o `problema-1.log`; o mais velho sai.
  static void _keep(Directory dir) {
    for (var n = maxKept; n >= 1; n--) {
      final f = _kept(dir, n);
      if (!f.existsSync()) continue;
      n == maxKept ? f.deleteSync() : f.renameSync(_kept(dir, n + 1).path);
    }
    _current(dir).renameSync(_kept(dir, 1).path);
  }

  /// Há registros guardados de outras sessões.
  static bool hasKept(Directory dir) =>
      [for (var n = 1; n <= maxKept; n++) _kept(dir, n)]
          .any((f) => f.existsSync());

  /// Apaga os guardados (os nossos, pelo nome). O da sessão aberta continua.
  static void deleteKept(Directory dir) {
    for (var n = 1; n <= maxKept; n++) {
      try {
        final f = _kept(dir, n);
        if (f.existsSync()) f.deleteSync();
      } on FileSystemException {
        // Sem acesso: fica.
      }
    }
  }

  void event(DiagEvent e) => _event(e);

  /// O motor ligou; [version] é o JSON dele, e só o número da versão entra.
  void engineReady(String version) =>
      _event(DiagEvent.engineReady, 'versao=${versionOf(version)}');

  void _event(DiagEvent e, [String detail = '']) {
    if (e.problem) _problem = true;
    _write(e.tag, detail);
  }

  /// Um comando do registro (nunca o que foi digitado: tecla não é comando).
  void command(String id) => _write('comando', _commandId(id));

  String? _lastError;
  int _repeats = 0;

  /// Um erro: o tipo, o número do sistema e onde, no código. Um erro que se
  /// repete a cada quadro entra na 1ª, na 10ª, na 100ª vez...
  void error(Object error, StackTrace? stack) {
    _problem = true;
    final code = switch (error) {
      FileSystemException(:final osError?) => ' errno=${osError.errorCode}',
      ProcessException(:final errorCode) => ' errno=$errorCode',
      _ => '',
    };
    final line = '${_typeName(error)}$code ${stackPlaces(stack).join(' < ')}'
        .trim();
    _repeats = line == _lastError ? _repeats + 1 : 1;
    _lastError = line;
    if (_isPowerOfTen(_repeats)) {
      _write('erro', _repeats == 1 ? line : '$line vezes=$_repeats');
    }
  }

  /// Fecha: a sessão sem problema se apaga.
  void end() {
    if (!_open) return;
    _write(DiagEvent.ended.tag);
    _open = false;
    try {
      _problem ? _keep(dir) : _current(dir).deleteSync();
      _file.closeSync();
    } on FileSystemException {
      // Sem acesso: fica como está.
    }
  }

  void _write(String tag, [String detail = '']) {
    if (!_open) return;
    try {
      if (_file.lengthSync() > maxBytes) _dropOldHalf();
      _file.writeStringSync(
        '+${_clock.elapsedMilliseconds} $tag${detail.isEmpty ? '' : ' $detail'}\n',
      );
    } on FileSystemException {
      // Disco cheio ou sem acesso: o registro para, o Quill não.
      _open = false;
    }
  }

  /// O fim é o que interessa: fica a primeira linha (a versão) e a metade nova.
  void _dropOldHalf() {
    // Pelo mesmo arquivo aberto: abrir e fechar outro soltaria a trava.
    _file.setPositionSync(0);
    final text = ascii.decode(_file.readSync(_file.lengthSync()));
    final head = text.substring(0, text.indexOf('\n') + 1);
    final cut = text.indexOf('\n', text.length ~/ 2) + 1;
    _file
      ..truncateSync(0)
      ..setPositionSync(0)
      ..writeStringSync('$head...\n${text.substring(cut)}');
  }

  // -------------------------------------------- o que pode entrar --

  static final _idShape = RegExp(r'^[a-zA-Z][a-zA-Z0-9]*(\.[a-zA-Z0-9]+)+$');
  static String _commandId(String id) {
    // O id de um plugin é um texto de outra pessoa (D-122): nem ele nem o do
    // comando entram.
    if (id.startsWith('plugin:')) return 'plugin';
    return _idShape.hasMatch(id) ? id : '?';
  }

  static final _typeShape = RegExp(
    r'^_?[A-Za-z][A-Za-z0-9_]*(<[A-Za-z?, ]*>)?$',
  );
  static String _typeName(Object e) {
    final name = '${e.runtimeType}';
    return _typeShape.hasMatch(name) ? name : '?';
  }

  static final _version = RegExp(r'\d+(\.\d+){1,3}');

  /// Só os números da versão ("24.2.7.2"), do que o motor ou o pacote disser.
  @visibleForTesting
  static String versionOf(String text) => _version.stringMatch(text) ?? '?';

  static bool _isPowerOfTen(int n) {
    while (n % 10 == 0) {
      n ~/= 10;
    }
    return n == 1;
  }

  // Só `package:` (o do Quill e o dos pacotes): um `file:///home/...` traria
  // o nome da conta.
  static final _place = RegExp(
    r'\(package:([a-z0-9_]+/[A-Za-z0-9_/.]+\.dart)(?::(\d+))?(?::\d+)?\)',
  );

  /// Até 8 lugares: os dois do topo (quem lançou) e os do Quill.
  @visibleForTesting
  static List<String> stackPlaces(StackTrace? stack) {
    if (stack == null) return const [];
    final all = [
      for (final m in _place.allMatches('$stack'))
        '${m[1]}${m[2] == null ? '' : ':${m[2]}'}',
    ];
    final top = all.take(2);
    return {
      ...top,
      ...all.where((p) => p.startsWith('psito_quill')).take(6),
    }.toList();
  }

  static String _bundledVersion() {
    try {
      final exe = File(Platform.resolvedExecutable).parent.path;
      final json = jsonDecode(
        File('$exe/data/flutter_assets/version.json').readAsStringSync(),
      );
      return json is Map ? '${json['version']}' : '';
    } on Object {
      return '';
    }
  }
}
