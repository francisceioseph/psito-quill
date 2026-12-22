// As mensagens entre o Quill e o processo de um plugin (D-121): 4 bytes com o
// tamanho (o menos significativo primeiro) e um objeto JSON, até 1 MB. O outro
// lado é o `core/plugin_wire.cc`.
import 'dart:convert';
import 'dart:typed_data';

const maxPluginMessage = 1 << 20;

Uint8List encodePluginMessage(Map<String, Object?> message) {
  final body = utf8.encode(jsonEncode(message));
  if (body.length > maxPluginMessage) {
    throw const FormatException('mensagem maior que 1 MB');
  }
  final out = Uint8List(4 + body.length);
  ByteData.sublistView(out).setUint32(0, body.length, Endian.little);
  out.setRange(4, out.length, body);
  return out;
}

/// Junta os pedaços da saída do plugin em mensagens inteiras. Um tamanho acima
/// do limite ou um corpo que não é um objeto JSON lança [FormatException],
/// antes de guardar o corpo.
class PluginMessageReader {
  final _header = Uint8List(4);
  Uint8List? _body;
  int _filled = 0;

  Iterable<Map<String, Object?>> add(List<int> chunk) sync* {
    var i = 0;
    while (i < chunk.length) {
      final target = _body ?? _header;
      final n = (target.length - _filled).clamp(0, chunk.length - i);
      target.setRange(_filled, _filled + n, chunk, i);
      _filled += n;
      i += n;
      if (_filled < target.length) return;
      _filled = 0;
      if (_body == null) {
        final size = ByteData.sublistView(_header).getUint32(0, Endian.little);
        if (size == 0 || size > maxPluginMessage) {
          throw FormatException('mensagem de $size bytes');
        }
        _body = Uint8List(size);
      } else {
        _body = null;
        final message = jsonDecode(utf8.decode(target));
        if (message is! Map<String, Object?>) {
          throw const FormatException('a mensagem não é um objeto');
        }
        yield message;
      }
    }
  }
}
