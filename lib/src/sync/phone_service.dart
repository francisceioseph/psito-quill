// O acerto com o telefone, do lado do computador (D-129): ligar e desligar o
// serviço, os telefones pareados e os livros que vão para eles.
//
//   ~/.config/psito-quill/telefone/     (só esta conta lê)
//     quill.crt, quill.key   a identidade deste computador
//     telefone.json          ligado, a porta, os telefones e os livros
//     pacotes.json           a resposta do último pacote de cada telefone, e o
//                            que não entrou no livro (D-132)
//
// Desligado (o padrão), nenhuma porta é aberta e nada é anunciado. Do
// telefone fica só o resumo da chave dele: com este arquivo na mão, ninguém se
// passa por ele.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:psito_quill_book/book_io.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/proposals.dart';
import 'package:psito_quill_sync/fonts.dart';
import 'package:psito_quill_sync/link.dart';
import 'package:psito_quill_sync/packet.dart';
import 'package:psito_quill_sync/server.dart';

import '../book/snapshots.dart';
import '../diagnostics/diagnostic_log.dart';
import 'avahi.dart';
import 'book_fonts.dart';
import 'identity.dart';

class PairedPhone {
  PairedPhone(this.name, this.digest, {this.lastSync});
  final String name;
  final List<int> digest;
  DateTime? lastSync;
}

/// Um telefone que leu o QR e espera a pessoa conferir o número.
typedef PhoneRequest = ({String name, String number});

/// Algo que o telefone escreveu e não entrou no livro da pasta [dir].
typedef PhoneConflict = ({String dir, DateTime at, Conflict conflict});

/// O que acabou de chegar: o livro, e quantas coisas não entraram. O [serial]
/// separa duas chegadas iguais.
typedef PhoneArrival = ({String dir, int conflicts, int serial});

enum PhoneServiceState { off, starting, on, failed }

class PhoneService extends ChangeNotifier with SyncHost {
  PhoneService(this.dir, {this.isBusy, this.address, this.announce = true}) {
    _load();
    _loadPackets();
  }

  final Directory dir;

  /// Quem junta o que chega ao livro (o `PhoneApply`); null: agora não dá.
  Future<PacketAnswer?> Function(String bookDir, ChangePacket packet)? applier;

  /// De onde se contam as palavras de hoje (o `PhoneApply`).
  Future<DayWords?> Function(String bookDir)? day;

  /// Volta um documento a uma versão guardada (o `PhoneApply`).
  Future<bool> Function(String bookDir, String doc, String file)? restorer;

  /// Responde a uma proposta da IA (D-166); null: agora não dá.
  Future<ProposalAnswer?> Function(String bookDir, String id, bool accept)?
  decider;

  /// A pasta do livro aberto no Quill: o telefone sabe quando ele abre.
  String? _openBook;
  set openBook(String? dir) {
    if (dir == _openBook) return;
    _openBook = dir;
    _server?.nudge();
  }

  @override
  String get stateMark =>
      _openBook == null || !isShared(_openBook!) ? '' : '-aberto';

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
    _answers.removeWhere((k, _) => k.startsWith(encodeBytes(p.digest)));
    _savePackets();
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
  Future<DayWords?> dayOf(SharedBook book) async {
    try {
      return await day?.call(book.dir);
    } on Object catch (e, st) {
      diagnostics?.error(e, st);
      return null;
    }
  }

  @override
  List<DocVersion> versionsOf(SharedBook book, String doc) => [
    for (final s in listSnapshots(book.dir, doc))
      (file: s.file, at: s.at, name: s.name, words: s.words),
  ];

  @override
  File? versionFile(SharedBook book, String doc, String file) =>
      File('${snapshotDir(book.dir, doc)}/$file');

  /// Um de cada vez com os pacotes: os dois mexem nos mesmos arquivos.
  @override
  Future<bool> restoreVersion(SharedBook book, String doc, String file) {
    final done = Completer<bool>();
    _applying = _applying.then((_) async {
      try {
        done.complete(await restorer?.call(book.dir, doc, file) ?? false);
      } on Object catch (e, st) {
        diagnostics?.error(e, st);
        done.complete(false);
      }
    });
    return done.future;
  }

  @override
  Future<List<Proposal>> proposalsOf(SharedBook book) async {
    try {
      return [
        for (final p in readProposals(book.dir).reversed)
          if (p.state == ProposalState.waiting) p,
      ];
    } on Object catch (e, st) {
      diagnostics?.error(e, st);
      return const [];
    }
  }

  /// Um de cada vez com os pacotes, como a volta de uma versão.
  @override
  Future<ProposalAnswer?> decideProposal(
    SharedBook book,
    String id, {
    required bool accept,
  }) {
    final done = Completer<ProposalAnswer?>();
    _applying = _applying.then((_) async {
      try {
        final run = decider;
        final a = run == null ? null : await run(book.dir, id, accept);
        if (accept && a?.outcome == ProposalOutcome.done) _arrived(book.dir, 0);
        done.complete(a);
      } on Object catch (e, st) {
        diagnostics?.error(e, st);
        done.complete(null);
      }
    });
    return done.future;
  }

  final _fonts = BookFonts();

  @override
  Future<List<BookFont>> fontsOf(SharedBook book) async {
    try {
      return await _fonts.of(book.dir);
    } on Object catch (e, st) {
      // Sem as fontes, o texto vai do mesmo jeito.
      diagnostics?.error(e, st);
      return const [];
    }
  }

  @override
  File? fontFile(String hash) => _fonts.file(hash);

  // ------------------------------------- o que o telefone mudou (D-132) --

  /// Por telefone e livro, o último pacote aplicado e a resposta dele.
  final _answers = <String, ({String packet, PacketAnswer answer})>{};

  /// O que não entrou, do mais novo ao mais velho, até a pessoa dispensar.
  List<PhoneConflict> conflicts = const [];
  static const _maxConflicts = 200;

  /// O último pacote que mudou algo; quem o mostra compara com o que já viu.
  PhoneArrival? lastArrival;

  /// Um pacote de cada vez: o mesmo telefone pode voltar antes de o primeiro
  /// acabar.
  Future<void> _applying = Future.value();

  @override
  Future<PacketAnswer?> applyChanges(
    SharedBook book,
    List<int> keyDigest,
    ChangePacket packet,
  ) {
    final done = Completer<PacketAnswer?>();
    _applying = _applying.then((_) async {
      try {
        done.complete(await _applyOne(book, keyDigest, packet));
      } on Object catch (e, st) {
        diagnostics?.error(e, st);
        done.complete(null);
      }
    });
    return done.future;
  }

  Future<PacketAnswer?> _applyOne(
    SharedBook book,
    List<int> keyDigest,
    ChangePacket packet,
  ) async {
    final slot = '${encodeBytes(keyDigest)}/${book.id}';
    final last = _answers[slot];
    if (last != null && last.packet == packet.id) return last.answer;
    if (packet.isEmpty) return const [];
    final answer = await applier?.call(book.dir, packet);
    if (answer == null) return null;
    _answers[slot] = (packet: packet.id, answer: answer);
    final now = DateTime.now();
    conflicts = [
      for (final c in answer) (dir: book.dir, at: now, conflict: c),
      ...conflicts,
    ].take(_maxConflicts).toList();
    _savePackets();
    _arrived(book.dir, answer.length);
    return answer;
  }

  void _arrived(String dir, int conflicts) {
    lastArrival = (
      dir: dir,
      conflicts: conflicts,
      serial: (lastArrival?.serial ?? 0) + 1,
    );
    notifyListeners();
  }

  void dismissConflicts() {
    if (conflicts.isEmpty) return;
    conflicts = const [];
    _savePackets();
    notifyListeners();
  }

  File get _packetsFile => File('${dir.path}/pacotes.json');

  void _loadPackets() {
    try {
      final j = jsonDecode(_packetsFile.readAsStringSync());
      if (j is! Map<String, Object?>) return;
      if (j['respostas'] case final Map<String, Object?> all) {
        for (final MapEntry(:key, :value) in all.entries) {
          if (value case {'pacote': final String id}) {
            final answer = answerFromJson(value as Map<String, Object?>);
            if (answer != null) _answers[key] = (packet: id, answer: answer);
          }
        }
      }
      if (j['conflitos'] case final List<Object?> all) {
        conflicts = [
          for (final c in all)
            if (c case {
              'livro': final String dir,
              'em': final int at,
              'aviso': final Object raw,
            })
              if (Conflict.fromJson(raw) case final conflict?)
                (
                  dir: dir,
                  at: DateTime.fromMillisecondsSinceEpoch(at),
                  conflict: conflict,
                ),
        ];
      }
    } on FileSystemException {
      return;
    } on FormatException {
      return;
    }
  }

  void _savePackets() {
    if (_answers.isEmpty && conflicts.isEmpty && !_packetsFile.existsSync()) {
      return;
    }
    _write(_packetsFile, {
      'versao': 1,
      'respostas': {
        for (final MapEntry(:key, :value) in _answers.entries)
          key: {'pacote': value.packet, ...answerToJson(value.answer)},
      },
      'conflitos': [
        for (final c in conflicts)
          {
            'livro': c.dir,
            'em': c.at.millisecondsSinceEpoch,
            'aviso': c.conflict.toJson(),
          },
      ],
    });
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

  void _save() => _write(_file, {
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
  });

  /// Grava ao lado e troca, numa pasta que só esta conta lê.
  void _write(File file, Map<String, Object?> json) {
    try {
      if (!dir.existsSync()) makePrivate(dir);
      final name = file.path.substring(file.path.lastIndexOf('/') + 1);
      final tmp = File('${dir.path}/.$name.tmp');
      tmp.writeAsStringSync(jsonEncode(json), flush: true);
      tmp.renameSync(file.path);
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
