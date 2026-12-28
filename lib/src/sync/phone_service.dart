// O acerto com o telefone, do lado do computador (D-129): ligar e desligar o
// serviço, os telefones pareados e os livros que vão para eles.
//
//   ~/.config/psito-quill/telefone/     (só esta conta lê)
//     quill.crt, quill.key   a identidade deste computador
//     telefone.json          ligado, a porta, os telefones e os livros
//
// Desligado (o padrão), nenhuma porta é aberta e nada é anunciado. Do
// telefone fica só o resumo da chave dele: com este arquivo na mão, ninguém se
// passa por ele.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:psito_quill_book/book_io.dart';
import 'package:psito_quill_sync/link.dart';
import 'package:psito_quill_sync/server.dart';

import '../diagnostics/diagnostic_log.dart';
import 'avahi.dart';
import 'identity.dart';

class PairedPhone {
  PairedPhone(this.name, this.digest, {this.lastSync});
  final String name;
  final List<int> digest;
  DateTime? lastSync;
}

/// Um telefone que leu o QR e espera a pessoa conferir o número.
typedef PhoneRequest = ({String name, String number});

enum PhoneServiceState { off, starting, on, failed }

class PhoneService extends ChangeNotifier implements SyncHost {
  PhoneService(this.dir, {this.isBusy, this.address, this.announce = true}) {
    _load();
  }

  final Directory dir;

  /// O motor está gravando ou abrindo: a lista do livro espera.
  final bool Function()? isBusy;

  /// Onde atender; null: em todas as placas (os testes usam o 127.0.0.1).
  final InternetAddress? address;
  final bool announce;

  /// A porta de costume. Fixa, para dar para liberá-la num firewall.
  static const defaultPort = 48231;
  static const offerLife = Duration(minutes: 2);

  PhoneServiceState state = PhoneServiceState.off;
  bool _enabled = false;
  int _port = defaultPort;
  final _phones = <PairedPhone>[];
  final _books = <SharedBook>[];
  SyncServer? _server;
  Identity? _identity;
  Announcement? _announcement;

  bool get enabled => _enabled;
  int get port => _server?.port ?? _port;
  List<PairedPhone> get phones => List.unmodifiable(_phones);

  @override
  List<SharedBook> get sharedBooks => List.unmodifiable(_books);

  @override
  String get computerName => Platform.localHostname;

  File get _file => File('${dir.path}/telefone.json');

  /// Liga o serviço, se a pessoa o deixou ligado.
  Future<void> resume() async {
    if (_enabled) await _start();
  }

  Future<void> setEnabled(bool on) async {
    if (on == _enabled) return;
    _enabled = on;
    if (on) {
      await _start();
    } else {
      await _stop();
    }
    _save();
  }

  /// Uma ligação ou um desligamento de cada vez.
  Future<void> _turn = Future.value();

  Future<void> _start() => _turn = _turn.then((_) async {
    if (_server != null || !_enabled) return;
    state = PhoneServiceState.starting;
    notifyListeners();
    try {
      final me = _identity ??= Identity.load(dir);
      final s = _server = await SyncServer.start(
        host: this,
        certificate: me.certificate,
        privateKey: me.privateKey,
        port: _port,
        address: address,
      );
      state = PhoneServiceState.on;
      if (announce) {
        _announcement = await Announcement.publish(
          serviceName(me.fingerprint),
          s.port,
        );
      }
    } on Object catch (e, st) {
      // Sem o GnuTLS, sem onde gravar ou sem porta: o resto do Quill segue.
      diagnostics?.error(e, st);
      if (_server == null) state = PhoneServiceState.failed;
    }
    notifyListeners();
  });

  Future<void> _stop() => _turn = _turn.then((_) async {
    cancelPairing();
    final s = _server, a = _announcement;
    _server = null;
    _announcement = null;
    state = PhoneServiceState.off;
    notifyListeners();
    await s?.close();
    await a?.withdraw();
  });

  // ------------------------------------------------------- o pareamento --

  /// O telefone que espera a resposta da pessoa.
  PhoneRequest? request;
  Completer<bool>? _answer;

  /// O link do QR, com um segredo novo; null se o serviço não está ligado ou
  /// se não há rede.
  Future<PairingLink?> beginPairing() async {
    final hosts = address == null ? await _localHosts() : [address!.address];
    final s = _server;
    if (s == null || hosts.isEmpty) return null;
    return PairingLink(
      hosts: hosts,
      port: s.port,
      fingerprint: _identity!.fingerprint,
      secret: s.offer(offerLife),
    );
  }

  /// A janela fechou: o QR não vale mais, e quem esperava é recusado.
  void cancelPairing() {
    _server?.withdrawOffer();
    answerRequest(false);
  }

  void answerRequest(bool accept) {
    final c = _answer;
    if (c == null) return;
    _answer = null;
    request = null;
    c.complete(accept);
    notifyListeners();
  }

  /// Os endereços desta máquina na rede de casa, sem as redes das máquinas
  /// virtuais e dos contêineres, que o telefone não alcança.
  static Future<List<String>> _localHosts() async {
    final virtual = RegExp(
      r'^(docker|br-|veth|virbr|vmnet|vboxnet|lxc|tun|tap)',
    );
    return [
      for (final i in await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      ))
        if (!virtual.hasMatch(i.name))
          for (final a in i.addresses)
            if (isLocalAddress(a)) a.address,
    ].take(PairingLink.maxHosts).toList();
  }

  void forget(PairedPhone p) {
    _phones.remove(p);
    _server?.drop(p.digest);
    _save();
    notifyListeners();
  }

  // ----------------------------------------------------------- os livros --

  bool isShared(String bookDir) => _books.any((b) => b.dir == bookDir);

  /// Escolhe se o livro de [bookDir] vai para o telefone.
  void share(String bookDir, bool on) {
    if (on == isShared(bookDir)) return;
    if (on) {
      _books.add((id: newSecret().substring(0, 16), dir: bookDir));
    } else {
      _books.removeWhere((b) => b.dir == bookDir);
    }
    _save();
    notifyListeners();
  }

  // -------------------------------------------------------- o SyncHost --

  PairedPhone? _phone(List<int> digest) {
    for (final p in _phones) {
      if (sameBytes(p.digest, digest)) return p;
    }
    return null;
  }

  @override
  bool knows(List<int> keyDigest) => _phone(keyDigest) != null;

  @override
  Future<bool> confirmPhone(String name, List<int> keyDigest) async {
    if (_answer != null) return false;
    final c = _answer = Completer<bool>();
    request = (name: name, number: checkNumber(keyDigest));
    notifyListeners();
    // Sem resposta, o telefone desiste antes: a janela não fica à toa.
    final yes = await c.future.timeout(
      offerLife,
      onTimeout: () {
        answerRequest(false);
        return false;
      },
    );
    if (!yes || _server == null) return false;
    _phones.add(PairedPhone(name, keyDigest));
    _save();
    notifyListeners();
    return true;
  }

  @override
  void phoneSynced(List<int> keyDigest) {
    final p = _phone(keyDigest);
    if (p == null) return;
    p.lastSync = DateTime.now();
    _save();
    notifyListeners();
  }

  @override
  Future<void> settled() async {
    for (var i = 0; i < 100 && (isBusy?.call() ?? false); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  // ---------------------------------------------------------- o arquivo --

  void _load() {
    try {
      final j = jsonDecode(_file.readAsStringSync());
      if (j is! Map<String, Object?>) return;
      _enabled = j['ligado'] == true;
      if (j['porta'] case final int p when p > 1023 && p < 65536) _port = p;
      if (j['telefones'] case final List<Object?> list) {
        for (final p in list) {
          if (p case {'nome': final String name, 'chave': final String key}) {
            final digest = decodeBytes(key);
            if (digest?.length != 32) continue;
            _phones.add(
              PairedPhone(
                name,
                digest!,
                lastSync: switch (p['acerto']) {
                  final int ms => DateTime.fromMillisecondsSinceEpoch(ms),
                  _ => null,
                },
              ),
            );
          }
        }
      }
      if (j['livros'] case final List<Object?> list) {
        for (final b in list) {
          if (b case {'id': final String id, 'pasta': final String dir}) {
            _books.add((id: id, dir: dir));
          }
        }
      }
    } on FileSystemException {
      return;
    } on FormatException {
      return;
    }
  }

  void _save() {
    try {
      if (!dir.existsSync()) makePrivate(dir);
      final tmp = File('${dir.path}/.telefone.json.tmp');
      tmp.writeAsStringSync(
        jsonEncode({
          'versao': 1,
          'ligado': _enabled,
          'porta': _port,
          'telefones': [
            for (final p in _phones)
              {
                'nome': p.name,
                'chave': encodeBytes(p.digest),
                'acerto': ?p.lastSync?.millisecondsSinceEpoch,
              },
          ],
          'livros': [
            for (final b in _books) {'id': b.id, 'pasta': b.dir},
          ],
        }),
        flush: true,
      );
      tmp.renameSync(_file.path);
    } on FileSystemException catch (e, st) {
      diagnostics?.error(e, st);
    }
  }

  @override
  void dispose() {
    cancelPairing();
    unawaited(_server?.close());
    super.dispose();
  }
}

/// O nome de um livro escolhido, pela pasta: "Dustland".
String sharedBookName(String dir) {
  final n = dir.substring(dir.lastIndexOf('/') + 1);
  return n.endsWith(bookExtension)
      ? n.substring(0, n.length - bookExtension.length)
      : n;
}
