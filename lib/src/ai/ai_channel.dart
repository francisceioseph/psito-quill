// O canal com o psito-quill-mcp (D-155): um socket do sistema de arquivos, sem
// porta de rede. Ele mora na pasta da sessão, que só esta conta abre, e só
// existe com a integração ligada. É o único arquivo do app com um socket (o
// `privacy_test` confere).
//
// As mensagens são as dos plugins: 4 bytes com o tamanho e o corpo em JSON, até
// 1 MB. Cada conexão manda um pedido de cada vez e espera a resposta.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

typedef AiRequest = ({String program, String tool, Map<String, Object?> args});
typedef AiAnswer = ({String text, bool failed});

/// A pasta da sessão, como o `mcp/main.cc` a acha; null se ela não existe.
Directory? sessionDir() {
  final dir = Platform.environment['XDG_RUNTIME_DIR'];
  return dir == null || dir.isEmpty ? null : Directory(dir);
}

class AiChannel {
  AiChannel._(this._server, this._path, this._answer, this._onConnections) {
    _server.listen(_accept, onError: (_) {});
  }

  static const maxMessage = 1 << 20, maxConnections = 8;

  final ServerSocket _server;
  final String _path;
  final Future<AiAnswer> Function(AiRequest) _answer;
  final void Function(int connections) _onConnections;
  final _open = <_Connection>{};
  bool _closed = false;

  /// Lança [StateError] se a pasta não é só desta conta, ou se outro Quill já
  /// atende nela.
  static Future<AiChannel> open(
    Directory session, {
    required Future<AiAnswer> Function(AiRequest) answer,
    required void Function(int connections) onConnections,
  }) async {
    if (session.statSync().mode & 0x3f != 0) {
      throw StateError('a pasta da sessão é aberta a outras contas');
    }
    final dir = Directory('${session.path}/psito-quill')..createSync();
    final path = '${dir.path}/ia.sock';
    final address = InternetAddress(path, type: InternetAddressType.unix);
    if (FileSystemEntity.typeSync(path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      // De um Quill que caiu, se ninguém responde.
      Socket? other;
      try {
        other = await Socket.connect(address, 0);
      } on SocketException {
        File(path).deleteSync();
      }
      if (other != null) {
        other.destroy();
        throw StateError('outro Quill já atende');
      }
    }
    return AiChannel._(
      await ServerSocket.bind(address, 0),
      path,
      answer,
      onConnections,
    );
  }

  void _accept(Socket s) {
    if (_closed || _open.length >= maxConnections) return s.destroy();
    late final _Connection c;
    c = _Connection(s, _answer, () {
      if (_open.remove(c) && !_closed) _onConnections(_open.length);
    });
    _open.add(c);
    _onConnections(_open.length);
  }

  /// Corta as conexões na hora: o que ainda se lia não sai.
  Future<void> close() async {
    _closed = true;
    for (final c in [..._open]) {
      c.end();
    }
    _open.clear();
    await _server.close();
    try {
      final f = File(_path);
      if (FileSystemEntity.typeSync(_path, followLinks: false) !=
          FileSystemEntityType.notFound) {
        f.deleteSync();
      }
    } on FileSystemException {
      // Já saiu.
    }
  }
}

class _Connection {
  _Connection(this._socket, this._answer, this._onEnd) {
    // Um erro ao escrever é o outro lado que se foi: o fim da leitura já conta.
    unawaited(_socket.done.then((_) {}, onError: (_) {}));
    _sub = _socket.listen(_read, onError: (_) => end(), onDone: end);
  }

  final Socket _socket;
  final Future<AiAnswer> Function(AiRequest) _answer;
  final void Function() _onEnd;
  late final StreamSubscription<Uint8List> _sub;
  var _bytes = Uint8List(0);
  bool _ended = false;

  void end() {
    if (_ended) return;
    _ended = true;
    unawaited(_sub.cancel());
    _socket.destroy();
    _onEnd();
  }

  Future<void> _read(Uint8List data) async {
    _bytes = _bytes.isEmpty
        ? data
        : (BytesBuilder(copy: false)
                ..add(_bytes)
                ..add(data))
              .takeBytes();
    // Um pedido de cada vez: enquanto se responde, ninguém enche a memória.
    _sub.pause();
    while (!_ended && _bytes.length >= 4) {
      final size = ByteData.sublistView(_bytes).getUint32(0, Endian.little);
      if (size > AiChannel.maxMessage) return end();
      if (_bytes.length < 4 + size) break;
      final request = _parse(Uint8List.sublistView(_bytes, 4, 4 + size));
      _bytes = _bytes.sublist(4 + size);
      if (request == null) return end();
      final a = await _answer(request);
      if (_ended) return;
      _send(a);
    }
    if (!_ended) _sub.resume();
  }

  static AiRequest? _parse(Uint8List body) {
    try {
      final j = jsonDecode(utf8.decode(body, allowMalformed: true));
      if (j case {
        'programa': final String program,
        'ferramenta': final String tool,
        'argumentos': final Map<String, Object?> args,
      }) {
        return (program: program, tool: tool, args: args);
      }
    } on FormatException {
      // Não é do nosso programa.
    }
    return null;
  }

  void _send(AiAnswer a) {
    var body = utf8.encode(
      jsonEncode({'texto': a.text, if (a.failed) 'erro': 'sim'}),
    );
    if (body.length > AiChannel.maxMessage) {
      body = utf8.encode(
        jsonEncode({'texto': 'A resposta passou do limite.', 'erro': 'sim'}),
      );
    }
    final head = ByteData(4)..setUint32(0, body.length, Endian.little);
    _socket
      ..add(head.buffer.asUint8List())
      ..add(body);
  }
}
