// O lado do telefone (D-129): acha o computador, confere que é ele, manda o
// que se mudou aqui (D-132) e traz o que mudou do livro.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:psito_quill_book/book_io.dart';
import 'package:psito_quill_book/proposals.dart' show Proposal;

import 'fonts.dart';
import 'link.dart';
import 'manifest.dart';
import 'packet.dart';
import 'server.dart' show SyncServer, cleanName, protocolVersion;
import 'wire.dart';

enum SyncError {
  /// Ninguém atendeu: outra rede, o computador desligado ou o Quill fechado.
  unreachable,

  /// Quem atendeu não é o computador pareado.
  impostor,

  /// O computador não conhece mais este telefone, ou a pessoa recusou.
  refused,

  /// Um dos dois lados precisa de uma versão mais nova.
  version,

  /// A conexão caiu, ou veio algo que não vale.
  broken,

  /// O livro mudou no meio: a próxima vez resolve.
  changed,

  /// O computador não pôde juntar agora; o que se escreveu aqui continua.
  busy,
}

class SyncException implements Exception {
  const SyncException(this.error);
  final SyncError error;
  @override
  String toString() => 'SyncException(${error.name})';
}

typedef RemoteBook = ({String id, String folder});

class SyncClient {
  SyncClient._(this._wire, this.host, this.port);
  final Wire _wire;

  /// O endereço que atendeu.
  final String host;
  final int port;

  /// O nome do computador, depois do [pair] ou do [hello].
  String computerName = '';

  /// O que o computador sabe fazer além da versão (`abilities`).
  Set<String> _can = const {};
  bool can(String what) => _can.contains(what);
  Set<String> get abilities => _can;

  /// A lista do último [bringBook]: o que o livro tem agora.
  List<BookFile> lastList = const [];

  static const _wait = Duration(seconds: 30);
  static const _maxAnswer = 4 << 20;

  /// Tenta cada endereço, em ordem. Só vale o computador com esta impressão
  /// digital; nada é mandado antes de conferir. Lança [SyncException].
  static Future<SyncClient> connect(
    List<({String host, int port})> places,
    List<int> fingerprint, {
    Duration timeout = const Duration(seconds: 3),
  }) async {
    var error = SyncError.unreachable;
    for (final p in places) {
      if (!isLocalHost(p.host)) continue;
      try {
        final s = await SecureSocket.connect(
          p.host,
          p.port,
          // Sem as raízes do sistema: um certificado de uma autoridade
          // conhecida passaria sem chamar o onBadCertificate.
          context: SecurityContext(withTrustedRoots: false)
            ..minimumTlsProtocolVersion = TlsProtocolVersion.tls1_3,
          onBadCertificate: (c) => sameBytes(fingerprintOf(c.der), fingerprint),
          timeout: timeout,
        ).timeout(timeout * 2);
        // O onBadCertificate pode ser chamado com um certificado do meio da
        // cadeia, e não com o de quem atende: confere-se o dele outra vez.
        final peer = s.peerCertificate;
        if (peer == null || !sameBytes(fingerprintOf(peer.der), fingerprint)) {
          s.destroy();
          error = SyncError.impostor;
          continue;
        }
        return SyncClient._(Wire(SocketPipe(s)), p.host, p.port);
      } on HandshakeException {
        error = SyncError.impostor;
      } on TlsException {
        error = SyncError.impostor;
      } on SocketException {
        // O próximo endereço.
      } on TimeoutException {
        // O próximo endereço.
      }
    }
    throw SyncException(error);
  }

  void close() => _wire.close();

  /// Pareia com o [secret] do QR. Espera a pessoa aceitar no computador.
  Future<void> pair(String secret, String key, String name) => _enter({
    'quill': protocolVersion,
    'parear': secret,
    'chave': key,
    'nome': cleanName(name),
  }, const Duration(minutes: 3));

  Future<void> hello(String key) =>
      _enter({'quill': protocolVersion, 'ola': key}, _wait);

  Future<void> _enter(Map<String, Object?> m, Duration wait) async {
    final r = await _ask(m, wait);
    if (r['nome'] case final String n) computerName = cleanName(n);
    if (r['pode'] case final List<Object?> l) _can = {...l.whereType<String>()};
  }

  Future<List<RemoteBook>> books() async {
    final r = await _ask({'pede': 'livros'});
    final list = r['livros'];
    if (list is! List<Object?>) throw const SyncException(SyncError.broken);
    return [
      for (final b in list)
        if (b case {'id': final String id, 'pasta': final String folder})
          (id: id, folder: folder),
    ];
  }

  /// Manda o que se mudou no livro [book] e espera o computador juntar: ele
  /// abre cada capítulo no motor, então pode demorar. Uma queda aqui não diz
  /// se ele aplicou: mandar o mesmo pacote de novo é seguro.
  Future<PacketAnswer> sendChanges(String book, ChangePacket packet) async {
    final body = utf8.encode(jsonEncode(packet.toJson()));
    if (body.length > maxPacketBytes) {
      throw const SyncException(SyncError.broken);
    }
    final r = await _ask(
      {'pede': 'mudancas', 'livro': book, 't': body.length},
      const Duration(minutes: 10),
      body,
    );
    return answerFromJson(r) ?? (throw const SyncException(SyncError.broken));
  }

  /// Diz ao computador que terminou.
  Future<void> done() async {
    await _ask({'pede': 'fim'});
  }

  /// Traz o livro [id] para [target] (uma pasta que ainda não existe). O que
  /// for igual em [current] é copiado dali. Devolve quantos arquivos vieram
  /// pela rede; null se nada mudou, e aí [target] não é criada. Lança
  /// [SyncException] ou [FileSystemException]; [target] pode sobrar pela
  /// metade, e quem chama a apaga.
  ///
  /// [onlyChanged]: só o que mudou fica em [target], para trocar no lugar.
  /// [known]: os resumos do que está em [current], se já se sabem.
  Future<int?> bringBook(
    String id,
    String target, {
    String? current,
    bool onlyChanged = false,
    Map<String, String>? known,
  }) async {
    final files = lastList = _checkedList(
      await _ask({'pede': 'lista', 'livro': id}),
    );
    final have = current == null
        ? const <String, String>{}
        : known ?? await hashFiles(current, [for (final f in files) f.path]);
    final wanted = [
      for (final f in files)
        if (have[f.path] != f.hash) f,
    ];
    if (wanted.isEmpty) return null;
    for (final f in onlyChanged ? wanted : files) {
      final to = File('$target/${f.path}')..parent.createSync(recursive: true);
      if (have[f.path] == f.hash) {
        await File('$current/${f.path}').copy(to.path);
      }
    }
    await _guard(
      () => _wire.send({
        'pede': 'arquivos',
        'livro': id,
        'caminhos': [for (final f in wanted) f.path],
      }),
    );
    for (final f in wanted) {
      await _receive(f, target);
    }
    return wanted.length;
  }

  /// As fontes que o livro [id] usa.
  Future<List<BookFont>> fonts(String id) async {
    // O computador lê o livro inteiro na primeira vez.
    final r = await _ask({
      'pede': 'fontes',
      'livro': id,
    }, const Duration(minutes: 2));
    final list = r['fontes'];
    if (list is! List<Object?> || list.length > BookFont.maxFamilies) {
      throw const SyncException(SyncError.broken);
    }
    return [for (final f in list) ?BookFont.fromJson(f)];
  }

  /// Traz o arquivo [f] de uma fonte; null se o computador não o tem mais.
  Future<Uint8List?> font(FontFile f) async {
    final Map<String, Object?> head;
    try {
      head = await _ask({'pede': 'fonte', 'h': f.hash});
    } on SyncException catch (e) {
      if (e.error == SyncError.changed) return null;
      rethrow;
    }
    if (head['t'] != f.size) throw const SyncException(SyncError.broken);
    final out = BytesBuilder(copy: true);
    await _guard(() => _wire.readBytes(f.size, out.add, timeout: _wait));
    final bytes = out.takeBytes();
    return sha256.convert(bytes).toString() == f.hash ? bytes : null;
  }

  /// De onde se contam as palavras de hoje no livro [id]; null: não se sabe.
  Future<DayWords?> day(String id) async {
    // O computador pode ter de recontar o livro.
    final r = await _ask({
      'pede': 'metas',
      'livro': id,
    }, const Duration(minutes: 2));
    if (r
        case {'dia': final String day, 'base': final Map<String, Object?> base}
        when day.length == 10 && base.length <= maxFiles) {
      return (
        day: day,
        base: {
          for (final MapEntry(:key, :value) in base.entries)
            if (value case final int n when n >= 0) key: n,
        },
      );
    }
    return null;
  }

  /// As propostas da IA que esperam a pessoa no livro [id] (D-166).
  Future<List<Proposal>> proposals(String id) async {
    final r = await _ask({'pede': 'propostas', 'livro': id});
    final list = r['propostas'];
    if (list is! List<Object?>) throw const SyncException(SyncError.broken);
    return [
      for (final j in list)
        // Uma de um tipo que este telefone não conhece fica no computador.
        if (Proposal.fromJson(j) case final p? when p.body != null) p,
    ];
  }

  /// Responde à proposta [proposal]. O computador aplica antes de dizer, e isso
  /// passa pelo motor. Mandar de novo é seguro.
  Future<ProposalAnswer> decide(
    String id,
    String proposal, {
    required bool accept,
  }) async {
    final r = await _ask({
      'pede': 'decidir',
      'livro': id,
      'proposta': proposal,
      'aceita': accept,
    }, const Duration(minutes: 10));
    final outcome = ProposalOutcome.values
        .where((o) => o.key == r['fim'])
        .firstOrNull;
    if (outcome == null) throw const SyncException(SyncError.broken);
    return (
      outcome: outcome,
      title: switch (r['titulo']) {
        final String t => cleanName(t, max: maxTitle),
        _ => '',
      },
    );
  }

  /// As versões guardadas do documento [doc] do livro [id] (D-142).
  Future<List<DocVersion>> versions(String id, String doc) async {
    final r = await _ask({'pede': 'versoes', 'livro': id, 'doc': doc});
    final list = r['versoes'];
    if (list is! List<Object?>) throw const SyncException(SyncError.broken);
    return [
      for (final v in list)
        if (v case {
          'a': final String file,
          'em': final int at,
          'nome': final String name,
          'palavras': final int words,
        })
          (
            file: file,
            at: DateTime.fromMillisecondsSinceEpoch(at),
            name: cleanName(name, max: maxTitle),
            words: words,
          ),
    ];
  }

  /// O arquivo de uma versão.
  Future<Uint8List> version(String id, String doc, String file) async {
    final head = await _ask({
      'pede': 'versao',
      'livro': id,
      'doc': doc,
      'a': file,
    });
    final size = head['t'];
    if (size is! int || size < 0 || size > maxFileBytes) {
      throw const SyncException(SyncError.broken);
    }
    final out = BytesBuilder(copy: true);
    await _guard(() => _wire.readBytes(size, out.add, timeout: _wait));
    return out.takeBytes();
  }

  /// Pede ao computador que volte o documento à versão [file].
  Future<void> restore(String id, String doc, String file) => _ask({
    'pede': 'voltar',
    'livro': id,
    'doc': doc,
    'a': file,
  }, const Duration(minutes: 2));

  /// Espera um livro mudar desde a marca [seen] (a primeira é vazia). Devolve
  /// a marca nova, ou a mesma se o prazo passou.
  Future<String> waitChange(String seen) async {
    final r = await _ask({
      'pede': 'espera',
      'marca': seen,
    }, SyncServer.waitTime + _wait);
    return switch (r['marca']) {
      final String m => m,
      _ => throw const SyncException(SyncError.broken),
    };
  }

  static List<BookFile> _checkedList(Map<String, Object?> r) {
    const bad = SyncException(SyncError.broken);
    final list = r['arquivos'];
    if (list is! List<Object?> || list.length > maxFiles) throw bad;
    final out = <BookFile>[];
    final seen = <String>{};
    var total = 0;
    for (final f in list) {
      if (f
          case {
            'c': final String path,
            't': final int size,
            'h': final String hash,
          }
          when isBookFile(path) &&
              size >= 0 &&
              size <= maxFileBytes &&
              seen.add(path)) {
        total += size;
        out.add((path: path, size: size, hash: hash));
      } else {
        throw bad;
      }
    }
    if (!seen.contains(bookFileName) || total > maxBookBytes) throw bad;
    return out;
  }

  Future<void> _receive(BookFile f, String target) async {
    final head = await _guard(
      () => _wire.read(max: _maxAnswer, timeout: _wait),
    );
    // Mudou ou sumiu depois da lista.
    if (head?['c'] != f.path) throw const SyncException(SyncError.broken);
    if (head!['t'] != f.size) throw const SyncException(SyncError.changed);
    final out = File('$target/${f.path}').openSync(mode: FileMode.writeOnly);
    Digest? got;
    final hash = sha256.startChunkedConversion(_DigestSink((d) => got = d));
    try {
      await _guard(
        () => _wire.readBytes(f.size, (b) {
          out.writeFromSync(b);
          hash.add(b);
        }, timeout: _wait),
      );
      hash.close();
      out.flushSync();
    } finally {
      out.closeSync();
    }
    if (got.toString() != f.hash) throw const SyncException(SyncError.changed);
  }

  Future<Map<String, Object?>> _ask(
    Map<String, Object?> m, [
    Duration wait = _wait,
    Uint8List? body,
  ]) async {
    final r = await _guard(() async {
      await _wire.send(m, body);
      return _wire.read(max: _maxAnswer, timeout: wait);
    });
    if (r == null) throw const SyncException(SyncError.broken);
    switch (r['erro']) {
      case null:
        return r;
      case 'recusado':
        throw const SyncException(SyncError.refused);
      case 'versao':
        throw const SyncException(SyncError.version);
      case 'ocupado':
        throw const SyncException(SyncError.busy);
      default:
        throw const SyncException(SyncError.changed);
    }
  }

  /// O que a rede lança vira [SyncError.broken]; o do disco passa.
  static Future<T> _guard<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on WireException {
      throw const SyncException(SyncError.broken);
    } on SocketException {
      throw const SyncException(SyncError.broken);
    } on TimeoutException {
      throw const SyncException(SyncError.broken);
    } on StateError {
      // Escrever num canal que já fechou.
      throw const SyncException(SyncError.broken);
    }
  }
}

/// Entrega o único valor de uma conversão aos pedaços.
class _DigestSink implements Sink<Digest> {
  _DigestSink(this.onValue);
  final void Function(Digest) onValue;
  @override
  void add(Digest d) => onValue(d);
  @override
  void close() {}
}
