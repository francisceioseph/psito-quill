// Dizer à rede local onde o computador está (mDNS, D-129), pelo Avahi do
// sistema: o telefone acha o endereço novo quando o roteador o troca. O pedido
// vai pelo D-Bus, com o GIO que o GTK já traz, por FFI.
//
// Sem o Avahi, nada é anunciado, e o telefone usa o último endereço que
// funcionou. O nome anunciado sai da impressão digital do certificado: não diz
// de quem é o computador.
import 'dart:ffi';
import 'dart:isolate';

import 'package:ffi/ffi.dart';
import 'package:psito_quill_sync/link.dart';

/// Um anúncio no ar. Vale enquanto o Quill vive: a conexão com o D-Bus é a do
/// processo, e o Avahi o recolhe quando ela cai.
class Announcement {
  Announcement._(this._group);
  final String _group;

  /// null: não há Avahi, ou ele recusou. [interface]: só nesta placa (os
  /// testes); -1, em todas. As chamadas esperam o Avahi, por isso o isolate.
  static Future<Announcement?> publish(
    String name,
    int port, {
    int interface = -1,
  }) async {
    final group = await Isolate.run(() => _publish(name, port, interface));
    return group == null ? null : Announcement._(group);
  }

  Future<void> withdraw() {
    final group = _group;
    return Isolate.run(() => _Bus.open()?.call(group, _groupIface, 'Free'));
  }

  static const _groupIface = 'org.freedesktop.Avahi.EntryGroup';

  static String? _publish(String name, int port, int interface) {
    // Vão num texto do GVariant: só o que o [serviceName] escreve.
    if (!RegExp(r'^[a-z0-9-]+$').hasMatch(name)) return null;
    final bus = _Bus.open();
    final made = bus?.call(
      '/',
      'org.freedesktop.Avahi.Server',
      'EntryGroupNew',
    );
    final group = RegExp(r"'(/[A-Za-z0-9_/]+)'").firstMatch(made ?? '')?[1];
    if (bus == null || group == null) return null;
    const ipv4 = 0;
    final added = bus.call(
      group,
      _groupIface,
      'AddService',
      '(iiussssqaay)',
      "($interface, $ipv4, 0, '$name', '$serviceType', '', '', $port, [])",
    );
    if (added == null || bus.call(group, _groupIface, 'Commit') == null) {
      bus.call(group, _groupIface, 'Free');
      return null;
    }
    return group;
  }
}

typedef _P = Pointer<Void>;
typedef _S = Pointer<Utf8>;

/// O D-Bus do sistema, só com o que o anúncio usa.
class _Bus {
  _Bus._(this._gio, this._conn);
  final DynamicLibrary _gio;
  final _P _conn;

  static const _system = 1, _timeoutMs = 2000;

  static _Bus? open() {
    try {
      final gio = DynamicLibrary.open('libgio-2.0.so.0');
      final get = gio
          .lookupFunction<_P Function(Int, _P, _P), _P Function(int, _P, _P)>(
            'g_bus_get_sync',
          );
      final conn = get(_system, nullptr, nullptr);
      if (conn == nullptr) return null;
      // O padrão do GIO é encerrar o processo se o barramento cair: nunca.
      gio.lookupFunction<Void Function(_P, Int), void Function(_P, int)>(
        'g_dbus_connection_set_exit_on_close',
      )(conn, 0);
      return _Bus._(gio, conn);
    } on ArgumentError {
      return null;
    }
  }

  /// Chama e espera. Devolve a resposta escrita como texto; null: um erro.
  String? call(
    String path,
    String interface,
    String method, [
    String? type,
    String? args,
  ]) => using((a) {
    _S c(String s) => s.toNativeUtf8(allocator: a);
    var params = nullptr.cast<Void>();
    if (type != null) {
      final parse = _gio
          .lookupFunction<
            _P Function(_S, _S, _S, _P, _P),
            _P Function(_S, _S, _S, _P, _P)
          >('g_variant_parse');
      // Um GVariantType é o próprio texto do tipo.
      params = parse(c(type), c(args!), nullptr, nullptr, nullptr);
      if (params == nullptr) return null;
    }
    final send = _gio
        .lookupFunction<
          _P Function(_P, _S, _S, _S, _S, _P, _P, Int, Int, _P, _P),
          _P Function(_P, _S, _S, _S, _S, _P, _P, int, int, _P, _P)
        >('g_dbus_connection_call_sync');
    final r = send(
      _conn,
      c('org.freedesktop.Avahi'),
      c(path),
      c(interface),
      c(method),
      params,
      nullptr,
      0,
      _timeoutMs,
      nullptr,
      nullptr,
    );
    final unref = _gio.lookupFunction<Void Function(_P), void Function(_P)>(
      'g_variant_unref',
    );
    if (params != nullptr) unref(params);
    if (r == nullptr) return null;
    final print = _gio
        .lookupFunction<_S Function(_P, Int), _S Function(_P, int)>(
          'g_variant_print',
        );
    final text = print(r, 0);
    final out = text.toDartString();
    _gio.lookupFunction<Void Function(_S), void Function(_S)>('g_free')(text);
    unref(r);
    return out;
  });
}
