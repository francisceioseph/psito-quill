// O acerto com o computador, do lado do telefone (D-129): parear pelo link do
// QR, mandar o que se escreveu aqui (D-132) e trazer os livros escolhidos lá,
// por diferença. Quem junta é o computador; o que se mandou só se esquece
// depois de a cópia nova chegar.
//
//   <pasta particular>/computador.json   a chave deste telefone, a impressão
//     digital do computador, onde ele estava e a pasta de cada livro
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:psito_quill_sync/client.dart';
import 'package:psito_quill_book/merge.dart' show Conflict;
import 'package:psito_quill_sync/link.dart';

import 'library.dart';
import 'phone.dart';

export 'package:psito_quill_sync/client.dart' show SyncError;

enum SyncStep { idle, connecting, confirming, bringing }

/// O computador pareado.
class Computer {
  Computer({
    required this.key,
    required this.fingerprint,
    required this.hosts,
    required this.port,
    this.name = '',
  });

  /// O segredo deste telefone com este computador.
  final String key;
  final List<int> fingerprint;

  /// O que atendeu por último vem na frente.
  List<String> hosts;
  int port;
  String name;
  DateTime? lastSync;

  /// Por id do livro: a pasta dele aqui; null se a pessoa o tirou do
  /// telefone, e ele não volta sozinho.
  final books = <String, String?>{};

  /// Acertar também com o app fechado (D-134).
  bool background = true;
}

class PhoneSync extends ChangeNotifier {
  PhoneSync(this._phone, this._library, this._root) {
    _load();
    _library
      ..isLinked = ((f) => computer?.books.containsValue(f) ?? false)
      // Fechou o texto: o que se escreveu vai logo.
      ..onQuiet = () {
        if (_timer != null && hasUnsent) unawaited(_auto());
      };
  }

  final Phone _phone;
  final Library _library;
  final String _root;

  Computer? computer;
  SyncStep step = SyncStep.idle;

  /// O número para conferir, enquanto o computador espera a resposta.
  String number = '';

  /// Por que o último acerto não deu certo; null se deu.
  SyncError? error;

  /// O disco não aceitou o livro.
  bool diskFailed = false;

  /// O computador não tem nenhum livro escolhido.
  bool nothingShared = false;

  /// Os títulos dos livros que chegaram ou mudaram no último acerto.
  List<String> arrived = const [];

  bool get busy => step != SyncStep.idle;

  /// Há livros do computador que a pessoa tirou daqui.
  bool get hasRemoved =>
      computer?.books.values.any(
        (f) => f == null || _library.dirOf(f) == null,
      ) ??
      false;

  /// Há algo escrito aqui que o computador ainda não tem.
  bool get hasUnsent =>
      computer?.books.values.any(
        (f) => f != null && _library.pending.hasUnsent(f),
      ) ??
      false;

  static const autoEvery = Duration(minutes: 2);
  Timer? _timer;

  File get _file => File('$_root/computador.json');

  /// O app veio para a frente: acerta agora e de tempos em tempos.
  void resume() {
    _timer ??= Timer.periodic(autoEvery, (_) => unawaited(_auto()));
    unawaited(_auto());
    _schedule();
  }

  void pause() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    pause();
    super.dispose();
  }

  Future<void> _auto() async {
    // O texto não muda debaixo de quem lê: fica para a próxima.
    if (computer == null || busy || _library.isReading) return;
    await sync(asked: false);
  }

  /// O trabalho do fundo (D-134): o sistema chamou, com ou sem o app na
  /// memória. Uma leitura esquecida aberta não o segura; um campo, sim.
  Future<void> syncInBackground() async {
    final me = computer;
    if (me == null || !me.background || busy || _library.isWriting) return;
    if (_timer != null && _library.isReading) return;
    await sync(asked: false);
  }

  void setBackground(bool on) {
    final me = computer;
    if (me == null || me.background == on) return;
    me.background = on;
    _save();
    _schedule();
    notifyListeners();
  }

  void _schedule() =>
      unawaited(_phone.scheduleSync(computer?.background ?? false));

  void _go(SyncStep s) {
    step = s;
    notifyListeners();
  }

  /// Pareia pelo [link] do QR e já traz os livros. O [error] diz se falhou; o
  /// computador de antes só é trocado se der certo.
  /// Lê o código com a câmera, sem sair do app.
  Future<String?> scanCode(ScanTexts texts) => _phone.scanCode(texts);

  Future<bool> pair(PairingLink link) async {
    // Voltar ao app já começou uma sincronização com o computador de antes.
    for (var i = 0; busy && i < 100; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (busy) return false;
    final key = newSecret();
    _start();
    SyncClient? c;
    try {
      c = await SyncClient.connect([
        for (final h in link.hosts) (host: h, port: link.port),
      ], link.fingerprint);
      number = checkNumber(digestOf(key));
      _go(SyncStep.confirming);
      await c.pair(link.secret, key, await _phone.deviceName());
      computer = Computer(
        key: key,
        fingerprint: link.fingerprint,
        hosts: _first(c.host, link.hosts),
        port: link.port,
        name: c.computerName,
      )..background = computer?.background ?? true;
      _save();
      _schedule();
      await _bring(c, asked: true);
      return true;
    } on Object catch (e) {
      _failed(e);
      return false;
    } finally {
      c?.close();
      _go(SyncStep.idle);
    }
  }

  /// Traz o que mudou. [asked]: a pessoa pediu, e os livros que ela tinha
  /// tirado voltam.
  Future<void> sync({bool asked = true}) async {
    final me = computer;
    if (me == null || busy) return;
    _start();
    SyncClient? c;
    try {
      c = await _reach(me);
      await c.hello(me.key);
      me
        ..hosts = _first(c.host, me.hosts)
        ..port = c.port
        ..name = c.computerName;
      await _bring(c, asked: asked);
    } on Object catch (e) {
      _failed(e);
    } finally {
      c?.close();
      _go(SyncStep.idle);
    }
  }

  void _start() {
    error = null;
    diskFailed = false;
    arrived = [];
    _go(SyncStep.connecting);
  }

  void _failed(Object e) {
    if (e is SyncException) {
      error = e.error;
    } else if (e is FileSystemException) {
      diskFailed = true;
    } else {
      error = SyncError.broken;
    }
  }

  /// O último endereço que funcionou e, se falhar, o que o computador anuncia.
  Future<SyncClient> _reach(Computer me) async {
    try {
      return await SyncClient.connect([
        for (final h in me.hosts) (host: h, port: me.port),
      ], me.fingerprint);
    } on SyncException {
      final at = await _phone.findComputer(serviceName(me.fingerprint));
      if (at == null) rethrow;
      return SyncClient.connect([at], me.fingerprint);
    }
  }

  static List<String> _first(String host, List<String> all) => [
    host,
    for (final h in all)
      if (h != host) h,
  ].take(PairingLink.maxHosts).toList();

  Future<void> _bring(SyncClient c, {required bool asked}) async {
    final me = computer!;
    _go(SyncStep.bringing);
    final books = await c.books();
    nothingShared = books.isEmpty;
    SyncException? failed;
    me.books.removeWhere((id, _) => !books.any((b) => b.id == id));
    for (final b in books) {
      final folder = me.books[b.id];
      if (me.books.containsKey(b.id) && !asked) {
        // Tirado do telefone: só volta a pedido.
        if (folder == null || _library.dirOf(folder) == null) {
          me.books[b.id] = null;
          continue;
        }
      }
      try {
        await _exchange(c, me, b);
      } on SyncException catch (e) {
        // Um livro com problema não segura os outros.
        if (e.error != SyncError.changed && e.error != SyncError.busy) rethrow;
        failed = e;
      }
    }
    if (failed != null) {
      _save();
      throw failed;
    }
    await c.done();
    me.lastSync = DateTime.now();
    _save();
  }

  /// Um livro: o que se escreveu aqui vai, e a cópia nova vem.
  Future<void> _exchange(SyncClient c, Computer me, RemoteBook b) async {
    final known = me.books[b.id] != null;
    SyncException? later;
    List<Conflict>? answer;
    try {
      answer = await _send(c, me, b);
    } on SyncException catch (e) {
      // O computador não pôde juntar agora: a cópia vem mesmo assim.
      if (e.error != SyncError.busy) rethrow;
      later = e;
    }
    try {
      await _bringOne(c, me, b);
    } on SyncException catch (e) {
      // Mudou no meio: mais uma vez, e o resto fica para o próximo acerto.
      if (e.error != SyncError.changed) rethrow;
      await _bringOne(c, me, b);
    }
    if (answer != null) _library.pending.settle(me.books[b.id]!, answer);
    if (later != null) throw later;
    // Pareado de novo: só agora se sabe de que livro é o que se escreveu.
    if (!known && _library.pending.hasUnsent(me.books[b.id]!)) {
      await _exchange(c, me, b);
    }
  }

  /// Manda o que se escreveu em [b]; null se não há nada.
  Future<List<Conflict>?> _send(SyncClient c, Computer me, RemoteBook b) async {
    final folder = me.books[b.id];
    if (folder == null) return null;
    final packet = _library.pending.toSend(folder, fresh: !_library.isWriting);
    return packet == null ? null : c.sendChanges(b.id, packet);
  }

  Future<void> _bringOne(SyncClient c, Computer me, RemoteBook b) async {
    final folder = me.books[b.id];
    final target = _library.newIncoming();
    // Uma cópia trazida à mão com o mesmo nome também serve de base.
    final base = _library.dirOf(folder ?? b.folder);
    try {
      final n = await c.bringBook(b.id, target, current: base);
      me.books[b.id] = n == null
          ? folder ?? b.folder
          : _library.place(target, current: folder, wanted: b.folder);
      _save();
      if (n != null) {
        final dir = _library.dirOf(me.books[b.id]!);
        for (final s in _library.books) {
          if (s.dir == dir) arrived.add(s.title ?? nameOf(s.dir));
        }
      }
    } on NotABookException {
      throw const SyncException(SyncError.changed);
    } finally {
      final left = Directory(target);
      if (left.existsSync()) left.deleteSync(recursive: true);
    }
  }

  /// Esquece o computador. Os livros ficam.
  void forget() {
    if (busy) return;
    computer = null;
    error = null;
    diskFailed = false;
    nothingShared = false;
    try {
      _file.deleteSync();
    } on FileSystemException {
      // Já não estava lá.
    }
    _schedule();
    notifyListeners();
  }

  void _load() {
    try {
      final fields = jsonDecode(_file.readAsStringSync());
      if (fields is! Map<String, Object?>) return;
      if (fields case {
        'chave': final String key,
        'digital': final String fingerprint,
        'enderecos': final List<Object?> hosts,
        'porta': final int port,
        'nome': final String name,
        'livros': final Map<String, Object?> books,
        'acerto': final int? last,
      }) {
        final f = decodeBytes(fingerprint);
        if (f?.length != 32) return;
        computer =
            Computer(
                key: key,
                fingerprint: f!,
                hosts: hosts.whereType<String>().toList(),
                port: port,
                name: name,
              )
              ..lastSync = last == null
                  ? null
                  : DateTime.fromMillisecondsSinceEpoch(last)
              ..background = fields['fundo'] != false;
        for (final MapEntry(key: id, value: folder) in books.entries) {
          if (folder is String?) computer!.books[id] = folder;
        }
      }
    } on FileSystemException {
      return;
    } on FormatException {
      return;
    }
  }

  void _save() {
    final me = computer;
    if (me == null) return;
    final tmp = File('$_root/.computador.json.tmp');
    tmp.writeAsStringSync(
      jsonEncode({
        'versao': 1,
        'chave': me.key,
        'digital': encodeBytes(me.fingerprint),
        'enderecos': me.hosts,
        'porta': me.port,
        'nome': me.name,
        'livros': me.books,
        'fundo': me.background,
        'acerto': me.lastSync?.millisecondsSinceEpoch,
      }),
      flush: true,
    );
    tmp.renameSync(_file.path);
  }
}
