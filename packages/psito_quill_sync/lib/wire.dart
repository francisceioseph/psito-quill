// As mensagens no canal (D-129): uma linha de JSON por mensagem e, depois da
// que anuncia um arquivo, os bytes dele. Tudo o que chega tem um teto e um
// prazo.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// O outro lado disse algo que não vale, calou ou foi embora.
class WireException implements Exception {
  const WireException();
}

/// Por onde os bytes passam: um [Socket] (o telefone) ou um soquete cru (o
/// computador, ver [RawPipe]).
abstract interface class Pipe {
  Stream<Uint8List> get input;

  /// Termina quando os bytes saíram: quem não lê não faz a memória daqui
  /// crescer.
  Future<void> send(List<int> bytes);
  void close();
}

class SocketPipe implements Pipe {
  SocketPipe(this._socket) {
    // O erro de escrever volta pelo flush; este é o do fim da conexão.
    unawaited(_socket.done.then((_) {}, onError: (_) {}));
  }
  final Socket _socket;

  @override
  Stream<Uint8List> get input => _socket;

  @override
  Future<void> send(List<int> bytes) {
    _socket.add(bytes);
    return _socket.flush();
  }

  @override
  void close() => _socket.destroy();
}

/// Um soquete cru já com o TLS. O computador usa este porque o [Socket] some
/// durante o aperto de mão do TLS: quem conectasse e calasse ficaria com a
/// conexão aberta para sempre, sem ninguém poder fechá-la.
class RawPipe implements Pipe {
  RawPipe(this._socket) {
    _socket.listen(_on, onError: (Object _) => _end(), onDone: _end);
  }

  final RawSecureSocket _socket;
  late final _input = StreamController<Uint8List>(
    onPause: () => _socket.readEventsEnabled = false,
    onResume: () => _socket.readEventsEnabled = true,
  );
  List<int> _out = const [];
  int _sent = 0;
  Completer<void>? _sending;
  bool _ended = false;

  @override
  Stream<Uint8List> get input => _input.stream;

  void _on(RawSocketEvent e) {
    if (e == RawSocketEvent.read) {
      final b = _socket.read();
      if (b != null && !_input.isClosed) _input.add(b);
    } else if (e == RawSocketEvent.write) {
      _pump();
    } else {
      _end();
    }
  }

  void _end() {
    if (_ended) return;
    _ended = true;
    unawaited(_input.close());
    _finish(const SocketException.closed());
  }

  void _finish([Object? error]) {
    final c = _sending;
    _sending = null;
    _out = const [];
    if (c == null) return;
    error == null ? c.complete() : c.completeError(error);
  }

  @override
  Future<void> send(List<int> bytes) {
    if (_ended) return Future.error(const SocketException.closed());
    if (bytes.isEmpty) return Future.value();
    _out = bytes;
    _sent = 0;
    final c = _sending = Completer<void>();
    _pump();
    return c.future;
  }

  void _pump() {
    if (_sending == null) return;
    try {
      while (_sent < _out.length) {
        final n = _socket.write(_out, _sent);
        if (n == 0) {
          _socket.writeEventsEnabled = true;
          return;
        }
        _sent += n;
      }
      _finish();
    } on Object catch (e) {
      _finish(e);
    }
  }

  @override
  void close() {
    // Com calma: o que já foi escrito ainda sai.
    unawaited(_socket.close().then((_) {}, onError: (_) {}));
    _end();
  }
}

class Wire {
  Wire(this._pipe) : _in = StreamIterator<Uint8List>(_pipe.input);

  final Pipe _pipe;
  final StreamIterator<Uint8List> _in;
  Uint8List _rest = Uint8List(0);

  static const sendTimeout = Duration(seconds: 30);

  Future<bool> _more(Duration timeout) async {
    if (!await _in.moveNext().timeout(timeout)) return false;
    _rest = _in.current;
    return true;
  }

  /// A próxima mensagem; null se o outro lado fechou entre duas mensagens.
  Future<Map<String, Object?>?> read({
    required int max,
    required Duration timeout,
  }) async {
    final line = BytesBuilder(copy: false);
    // O prazo é da mensagem inteira, não de cada pedaço: um byte por vez não
    // segura a conexão aberta.
    final clock = Stopwatch()..start();
    while (true) {
      final end = _rest.indexOf(10);
      final take = end < 0 ? _rest.length : end;
      if (line.length + take > max) throw const WireException();
      line.add(Uint8List.sublistView(_rest, 0, take));
      if (end >= 0) {
        _rest = Uint8List.sublistView(_rest, end + 1);
        break;
      }
      final left = timeout - clock.elapsed;
      if (left <= Duration.zero) throw const WireException();
      if (!await _more(left)) {
        if (line.isEmpty) return null;
        throw const WireException();
      }
    }
    try {
      final j = jsonDecode(utf8.decode(line.takeBytes()));
      if (j is Map<String, Object?>) return j;
    } on FormatException {
      // Cai no erro de baixo.
    }
    throw const WireException();
  }

  /// Os próximos [length] bytes, aos pedaços.
  Future<void> readBytes(
    int length,
    void Function(Uint8List) onChunk, {
    required Duration timeout,
  }) async {
    var left = length;
    while (left > 0) {
      if (_rest.isEmpty && !await _more(timeout)) throw const WireException();
      final n = left < _rest.length ? left : _rest.length;
      if (n > 0) onChunk(Uint8List.sublistView(_rest, 0, n));
      _rest = Uint8List.sublistView(_rest, n);
      left -= n;
    }
  }

  Future<void> send(Map<String, Object?> message, [Uint8List? body]) async {
    await _pipe
        .send(utf8.encode('${jsonEncode(message)}\n'))
        .timeout(sendTimeout);
    if (body == null) return;
    // Aos pedaços: o prazo é de cada um, e não do arquivo inteiro.
    for (var i = 0; i < body.length; i += _chunk) {
      final end = i + _chunk < body.length ? i + _chunk : body.length;
      await _pipe
          .send(Uint8List.sublistView(body, i, end))
          .timeout(sendTimeout);
    }
  }

  static const _chunk = 256 << 10;

  void close() {
    _pipe.close();
    unawaited(_in.cancel().then((_) {}, onError: (_) {}));
  }
}
