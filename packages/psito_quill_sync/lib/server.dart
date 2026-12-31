// O lado do computador (D-129): atende os telefones pareados, só na rede
// local, e só entrega os livros que a pessoa escolheu. Nada aqui grava no
// livro: o que o telefone mudou (D-132) vai conferido para o [SyncHost].
//
// Quem conecta não é ninguém até provar: o TLS 1.3, o prazo curto, a primeira
// mensagem pequena e o número de conexões limitado vêm antes de qualquer
// resposta.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:psito_quill_book/book_io.dart' show bookFileName;
import 'package:psito_quill_book/proposals.dart' show Proposal;

import 'fonts.dart';
import 'link.dart';
import 'manifest.dart';
import 'packet.dart';
import 'watch.dart';
import 'wire.dart';

/// 2: o telefone também manda o que mudou (D-132).
const protocolVersion = 2;

/// O que este lado sabe além da versão: o outro só pede o que está aqui, e um
/// aparelho mais velho continua a funcionar.
const abilities = [
  'fontes',
  'espera',
  'notas',
  'metas',
  'comentarios',
  'versoes',
  // Os capítulos, os títulos e a formatação do telefone (D-147).
  'edicao',
  // As sugestões da Revisão, e os comentários novos, editados e apagados
  // (D-161).
  'revisao',
  // As propostas da IA para o livro (D-166).
  'propostas',
];

/// Um livro escolhido para ir ao telefone.
typedef SharedBook = ({String id, String dir});

/// Quem manda no serviço: guarda os telefones e pergunta à pessoa.
abstract mixin class SyncHost {
  /// O nome que o telefone mostra para este computador.
  String get computerName;
  List<SharedBook> get sharedBooks;

  /// O telefone com esta chave está pareado.
  bool knows(List<int> keyDigest);

  /// Um telefone leu o QR: a pessoa confere o número e aceita ou não. Aceito,
  /// quem responde já o guardou.
  Future<bool> confirmPhone(String name, List<int> keyDigest);

  /// Um telefone pareado acabou de se acertar.
  void phoneSynced(List<int> keyDigest);

  /// Junta o que o telefone mudou no livro [book]. O mesmo pacote de novo
  /// recebe a mesma resposta. null: agora não dá (o livro está ocupado, o
  /// motor falhou), e o telefone guarda tudo para a próxima.
  Future<PacketAnswer?> applyChanges(
    SharedBook book,
    List<int> keyDigest,
    ChangePacket packet,
  );

  /// De onde se contam as palavras de hoje; null: não se sabe.
  Future<DayWords?> dayOf(SharedBook book) async => null;

  /// As versões guardadas do documento [doc], da mais nova à mais velha, e o
  /// arquivo de uma (D-142).
  List<DocVersion> versionsOf(SharedBook book, String doc) => const [];
  File? versionFile(SharedBook book, String doc, String file) => null;

  /// Volta o documento à versão [file], guardando a de agora. false: agora
  /// não dá.
  Future<bool> restoreVersion(SharedBook book, String doc, String file) async =>
      false;

  /// As propostas da IA que esperam a pessoa (D-166), da mais nova à mais velha.
  Future<List<Proposal>> proposalsOf(SharedBook book) async => const [];

  /// Aceita ou recusa a proposta [id]. Repetir não muda nada. null: agora não
  /// dá, e o telefone tenta de novo.
  Future<ProposalAnswer?> decideProposal(
    SharedBook book,
    String id, {
    required bool accept,
  }) async => null;

  /// O que mais, fora dos arquivos, muda o que o telefone pode fazer: que livro
  /// está aberto.
  String get stateMark => '';

  /// As famílias que o livro usa, com os arquivos que podem ir.
  Future<List<BookFont>> fontsOf(SharedBook book);

  /// O arquivo da fonte de resumo [hash], se um [fontsOf] o citou.
  File? fontFile(String hash);

  /// Espera uma gravação em andamento terminar.
  Future<void> settled();
}

class SyncServer {
  SyncServer._(
    this._server,
    this._context,
    this._host,
    this._firstTimeout,
    this._can,
  );

  final RawServerSocket _server;
  final SecurityContext _context;
  final SyncHost _host;
  final Duration _firstTimeout;
  final List<String> _can;

  int get port => _server.port;

  static const maxConnections = 8;
  static const maxFirstMessage = 512;
  static const maxRequest = 2 << 20;
  static const idleTimeout = Duration(seconds: 60);
  static const maxNameLength = 40;

  /// Quanto um pedido espera uma mudança; menos que o [idleTimeout].
  static const waitTime = Duration(seconds: 45);

  /// Os que esperam uma mudança, pela chave: um por telefone.
  final _waiting = <String, Completer<void>>{};

  /// As conexões abertas, com a chave de quem já provou quem é.
  final _open = <RawSocket, List<int>?>{};
  bool _closed = false;

  String? _secret;
  DateTime _secretUntil = DateTime(0);

  /// Abre a [port] (ou outra livre, se ela estiver ocupada).
  static Future<SyncServer> start({
    required SyncHost host,
    required List<int> certificate,
    required List<int> privateKey,
    int port = 0,
    Duration firstTimeout = const Duration(seconds: 5),
    InternetAddress? address,
    // Menos que tudo, só nos testes: um computador de antes.
    List<String> can = abilities,
  }) async {
    final context = SecurityContext(withTrustedRoots: false)
      ..minimumTlsProtocolVersion = TlsProtocolVersion.tls1_3
      ..useCertificateChainBytes(certificate)
      ..usePrivateKeyBytes(privateKey);
    final at = address ?? InternetAddress.anyIPv4;
    RawServerSocket s;
    try {
      s = await RawServerSocket.bind(at, port);
    } on SocketException {
      if (port == 0) rethrow;
      s = await RawServerSocket.bind(at, 0);
    }
    final me = SyncServer._(s, context, host, firstTimeout, can);
    s.listen((c) => unawaited(me._serve(c)), onError: (_) {});
    return me;
  }

  /// O segredo de um QR novo: vale por [life] e para uma tentativa só.
  String offer(Duration life) {
    _secretUntil = DateTime.now().add(life);
    return _secret = newSecret();
  }

  void withdrawOffer() => _secret = null;

  /// O [SyncHost.stateMark] mudou: quem espera confere.
  void nudge() {
    for (final w in _waiting.values) {
      if (!w.isCompleted) w.complete();
    }
  }

  /// Corta as conexões do telefone esquecido.
  void drop(List<int> keyDigest) {
    for (final MapEntry(key: s, value: k) in _open.entries.toList()) {
      if (k != null && sameBytes(k, keyDigest)) unawaited(_shut(s));
    }
  }

  Future<void> close() async {
    _closed = true;
    _secret = null;
    nudge();
    await _server.close();
    for (final s in _open.keys.toList()) {
      unawaited(_shut(s));
    }
  }

  static Future<void> _shut(RawSocket s) async {
    try {
      await s.close();
    } on Object {
      // Já fechado.
    }
  }

  Future<void> _serve(RawSocket raw) async {
    bool local() {
      try {
        return isLocalAddress(raw.remoteAddress);
      } on Object {
        return false; // já foi embora
      }
    }

    if (_closed || _open.length >= maxConnections || !local()) {
      return _shut(raw);
    }
    _open[raw] = null;
    try {
      final hands = RawSecureSocket.secureServer(raw, _context);
      // Depois do prazo, ninguém mais espera o aperto de mão.
      unawaited(hands.then((_) {}, onError: (_) {}));
      final wire = Wire(RawPipe(await hands.timeout(_firstTimeout)));
      try {
        if (!_closed) await _talk(wire, raw);
      } finally {
        wire.close();
      }
    } on Object {
      // O que vem da rede não derruba o Quill: a conexão acaba, e só.
    } finally {
      // Um instante para a última resposta sair, e o soquete some mesmo que o
      // outro lado não se despeça.
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await _shut(raw);
      _open.remove(raw);
    }
  }

  Future<void> _talk(Wire wire, RawSocket raw) async {
    final hello = await wire.read(max: maxFirstMessage, timeout: _firstTimeout);
    if (hello == null) return;
    if (hello['quill'] != protocolVersion) {
      return wire.send({'erro': 'versao'});
    }
    final key = await _identify(hello);
    if (key == null) return wire.send({'erro': 'recusado'});
    _open[raw] = key;
    await wire.send({'ok': true, 'nome': _host.computerName, 'pode': _can});
    while (true) {
      final m = await wire.read(max: maxRequest, timeout: idleTimeout);
      // Esquecido no meio da conversa: nada mais sai.
      if (m == null || !_host.knows(key)) return;
      await _answer(wire, m, key);
    }
  }

  /// O resumo da chave de quem provou quem é; null: recusado.
  Future<List<int>?> _identify(Map<String, Object?> hello) async {
    if (hello case {
      'parear': final String secret,
      'chave': final String key,
      'nome': final String name,
    }) {
      final right = _secret;
      _secret = null; // uma tentativa só, certa ou errada
      if (right == null ||
          DateTime.now().isAfter(_secretUntil) ||
          !sameBytes(digestOf(right), digestOf(secret)) ||
          decodeBytes(key)?.length != 32) {
        return null;
      }
      final digest = digestOf(key);
      return await _host.confirmPhone(cleanName(name), digest) ? digest : null;
    }
    if (hello case {'ola': final String key}) {
      final digest = digestOf(key);
      return _host.knows(digest) ? digest : null;
    }
    return null;
  }

  Future<void> _answer(Wire wire, Map<String, Object?> m, List<int> key) async {
    SharedBook? asked() {
      for (final b in _host.sharedBooks) {
        if (b.id == m['livro']) return b;
      }
      return null;
    }

    switch (m['pede']) {
      case 'livros':
        await wire.send({
          'livros': [
            for (final b in _host.sharedBooks)
              // Uma pasta que saiu do lugar não atrapalha os outros livros.
              if (File('${b.dir}/$bookFileName').existsSync())
                {
                  'id': b.id,
                  'pasta': b.dir.substring(b.dir.lastIndexOf('/') + 1),
                },
          ],
        });
      case 'lista':
        final book = asked();
        if (book == null) return wire.send({'erro': 'livro'});
        await _host.settled();
        List<BookFile> files;
        try {
          files = await listBook(book.dir);
        } on Object {
          // A pasta sumiu, ou o livro.json não se lê.
          return wire.send({'erro': 'livro'});
        }
        await wire.send({
          'arquivos': [
            for (final f in files) {'c': f.path, 't': f.size, 'h': f.hash},
          ],
        });
      case 'arquivos':
        final book = asked();
        final wanted = m['caminhos'];
        if (book == null || wanted is! List<Object?>) {
          throw const WireException();
        }
        await _host.settled();
        final allowed = bookPaths(book.dir);
        for (final p in wanted) {
          // Só o que o livro cita: o telefone não escolhe um caminho do disco.
          if (p is! String || !allowed.contains(p)) throw const WireException();
          final f = File('${book.dir}/$p');
          if (!f.existsSync()) {
            await wire.send({'c': p, 'falta': true});
            continue;
          }
          final bytes = await f.readAsBytes();
          await wire.send({'c': p, 't': bytes.length}, bytes);
        }
      case 'mudancas':
        final size = m['t'];
        if (size is! int || size <= 0 || size > maxPacketBytes) {
          throw const WireException();
        }
        // O corpo já vem vindo: lê-se antes de responder qualquer coisa.
        final body = BytesBuilder(copy: true);
        await wire.readBytes(size, body.add, timeout: idleTimeout);
        final book = asked();
        if (book == null) return wire.send({'erro': 'livro'});
        final ChangePacket packet;
        try {
          packet = ChangePacket.fromJson(
            jsonDecode(utf8.decode(body.takeBytes())),
          );
        } on FormatException {
          throw const WireException();
        }
        final answer = await _host.applyChanges(book, key, packet);
        await wire.send(
          answer == null ? {'erro': 'ocupado'} : answerToJson(answer),
        );
      case 'fontes':
        final book = asked();
        if (book == null) return wire.send({'erro': 'livro'});
        final fonts = await _host.fontsOf(book);
        await wire.send({
          'fontes': [for (final f in fonts) f.toJson()],
        });
      case 'fonte':
        final hash = m['h'];
        if (hash is! String) throw const WireException();
        final f = _host.fontFile(hash);
        if (f == null || !f.existsSync()) return wire.send({'erro': 'fonte'});
        final bytes = await f.readAsBytes();
        await wire.send({'t': bytes.length}, bytes);
      case 'metas':
        final book = asked();
        if (book == null) return wire.send({'erro': 'livro'});
        final d = await _host.dayOf(book);
        await wire.send({
          if (d != null) ...{'dia': d.day, 'base': d.base},
        });
      case 'versoes' || 'versao' || 'voltar':
        final book = asked(), doc = m['doc'];
        if (book == null) return wire.send({'erro': 'livro'});
        if (doc is! String || !isDocId(doc)) throw const WireException();
        final all = _host.versionsOf(book, doc);
        if (m['pede'] == 'versoes') {
          return wire.send({
            'versoes': [
              for (final v in all)
                {
                  'a': v.file,
                  'em': v.at.millisecondsSinceEpoch,
                  'nome': v.name,
                  'palavras': v.words,
                },
            ],
          });
        }
        // Só uma das que estão na lista: o telefone não escolhe um caminho.
        final v = all.where((v) => v.file == m['a']).firstOrNull;
        if (v == null) return wire.send({'erro': 'versao-sumiu'});
        if (m['pede'] == 'voltar') {
          final ok = await _host.restoreVersion(book, doc, v.file);
          return wire.send(ok ? {'ok': true} : {'erro': 'ocupado'});
        }
        final f = _host.versionFile(book, doc, v.file);
        if (f == null || !f.existsSync()) {
          return wire.send({'erro': 'versao-sumiu'});
        }
        final bytes = await f.readAsBytes();
        await wire.send({'t': bytes.length}, bytes);
      case 'propostas':
        final book = asked();
        if (book == null) return wire.send({'erro': 'livro'});
        await wire.send({'propostas': _fitting(await _host.proposalsOf(book))});
      case 'decidir':
        final book = asked(), id = m['proposta'], yes = m['aceita'];
        if (book == null) return wire.send({'erro': 'livro'});
        if (id is! String || !isDocId(id) || yes is! bool) {
          throw const WireException();
        }
        final a = await _host.decideProposal(book, id, accept: yes);
        await wire.send(
          a == null
              ? {'erro': 'ocupado'}
              : {'fim': a.outcome.key, 'titulo': a.title},
        );
      case 'espera':
        await _wait(wire, m['marca'], key);
      case 'fim':
        _host.phoneSynced(key);
        await wire.send({'ok': true});
      default:
        throw const WireException();
    }
  }

  /// As que cabem numa resposta; as outras vêm quando estas saírem da frente.
  static List<Object?> _fitting(List<Proposal> all) {
    final out = <Object?>[];
    var left = maxProposalBytes;
    for (final p in all) {
      final j = p.toJson();
      if ((left -= utf8.encode(jsonEncode(j)).length) < 0) break;
      out.add(j);
    }
    return out;
  }

  static const maxProposalBytes = 3 << 20;

  /// Responde quando um livro muda. A marca que o telefone traz é a do último
  /// estado que ele viu: o que mudou entre dois pedidos não se perde.
  Future<void> _wait(Wire wire, Object? seen, List<int> key) async {
    List<String> dirs() => [for (final b in _host.sharedBooks) b.dir];
    String now() => '${booksMark(dirs())}${_host.stateMark}';
    var mark = now();
    if (mark == seen) {
      final id = encodeBytes(key);
      final before = _waiting[id];
      if (before != null && !before.isCompleted) before.complete();
      final me = _waiting[id] = Completer<void>();
      await waitBooks(dirs(), stop: me.future, limit: waitTime);
      if (identical(_waiting[id], me)) _waiting.remove(id);
      mark = now();
    }
    await wire.send({'marca': mark});
  }
}

/// O nome que um aparelho diz ter, para mostrar: curto, numa linha, sem os
/// caracteres que mudam a direção ou se escondem.
String cleanName(String name, {int max = SyncServer.maxNameLength}) {
  final s = name
      .replaceAll(
        RegExp(
          r'[\x00-\x1f\x7f-\x9f\u200b-\u200f\u2028-\u202e\u2060-\u206f\ufeff]',
        ),
        '',
      )
      .trim();
  final r = s.runes;
  return r.length <= max ? s : String.fromCharCodes(r.take(max));
}
