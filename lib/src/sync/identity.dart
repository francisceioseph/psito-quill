// A identidade deste computador para o telefone (D-129): uma chave e um
// certificado que nascem aqui e ficam só aqui. Quem os cria é o GnuTLS do
// sistema, que o GTK já traz (pelo CUPS), aberto na hora por FFI: sem ele, o
// acerto com o telefone não liga, e o resto do Quill segue igual.
//
// O nome dentro do certificado é só "quill": ele não diz de quem é o
// computador.
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:psito_quill_sync/link.dart';

/// O sistema não tem o GnuTLS, ou ele recusou.
class IdentityException implements Exception {
  const IdentityException();
}

class Identity {
  Identity(this.certificate, this.privateKey)
    : fingerprint = fingerprintOf(_derOf(certificate));

  /// Em PEM.
  final Uint8List certificate, privateKey;
  final List<int> fingerprint;

  /// A de [dir]; na primeira vez, cria e guarda. Só esta conta lê a pasta.
  static Identity load(Directory dir) {
    final crt = File('${dir.path}/quill.crt');
    final key = File('${dir.path}/quill.key');
    if (crt.existsSync() && key.existsSync()) {
      try {
        return Identity(crt.readAsBytesSync(), key.readAsBytesSync());
      } on FormatException {
        // Um arquivo estragado: nasce outra, e os telefones pareiam de novo.
      }
    }
    final me = create();
    makePrivate(dir);
    crt.writeAsBytesSync(me.certificate, flush: true);
    key.writeAsBytesSync(me.privateKey, flush: true);
    return me;
  }

  static List<int> _derOf(Uint8List pem) {
    final body = utf8
        .decode(pem)
        .split('\n')
        .where((l) => !l.startsWith('-----'))
        .join()
        .trim();
    if (body.isEmpty) throw const FormatException();
    return base64.decode(body);
  }

  /// Uma chave ECDSA P-256 e um certificado assinado por ela mesma.
  static Identity create() {
    final DynamicLibrary lib;
    try {
      lib = DynamicLibrary.open('libgnutls.so.30');
    } on ArgumentError {
      throw const IdentityException();
    }
    final g = _GnuTls(lib);
    return using((a) {
      final key = a<Pointer<Void>>(), crt = a<Pointer<Void>>();
      _ok(g.keyInit(key));
      try {
        _ok(g.keyGenerate(key.value, _ecdsa, 256, 0));
        _ok(g.crtInit(crt));
        try {
          final serial = a<Uint8>(16);
          final random = Random.secure();
          for (var i = 0; i < 16; i++) {
            serial[i] = random.nextInt(256);
          }
          serial[0] = serial[0] & 0x7f | 1;
          final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
          const day = 86400;
          final c = crt.value;
          _ok(g.setVersion(c, 3));
          _ok(g.setSerial(c, serial.cast(), 16));
          // Um dia de folga: o relógio do telefone pode estar atrasado.
          _ok(g.setActivation(c, now - day));
          _ok(g.setExpiration(c, now + 20 * 365 * day));
          _ok(g.setDn(c, 'CN=quill'.toNativeUtf8(allocator: a), nullptr));
          _ok(g.setKey(c, key.value));
          _ok(g.sign(c, c, key.value, _sha256, 0));
          final out = a<_Datum>();
          _ok(g.crtExport(c, _pem, out));
          final certificate = out.ref.copy();
          _ok(g.keyExport(key.value, _pem, nullptr, _plain, out));
          return Identity(certificate, out.ref.copy());
        } finally {
          g.crtDeinit(crt.value);
        }
      } finally {
        g.keyDeinit(key.value);
      }
    });
  }

  static const _ecdsa = 4, _sha256 = 6, _pem = 1, _plain = 1;

  static void _ok(int r) {
    if (r < 0) throw const IdentityException();
  }
}

/// Cria [dir] (se falta) e a deixa só para esta conta.
void makePrivate(Directory dir) {
  dir.createSync(recursive: true);
  final r = Process.runSync('chmod', ['700', dir.path]);
  if (r.exitCode != 0) throw FileSystemException('chmod', dir.path);
}

final class _Datum extends Struct {
  external Pointer<Uint8> data;
  @Uint32()
  external int size;

  Uint8List copy() => Uint8List.fromList(data.asTypedList(size));
}

typedef _P = Pointer<Void>;
typedef _PP = Pointer<Pointer<Void>>;

class _GnuTls {
  _GnuTls(DynamicLibrary l)
    : keyInit = l.lookupFunction<Int Function(_PP), int Function(_PP)>(
        'gnutls_x509_privkey_init',
      ),
      keyDeinit = l.lookupFunction<Void Function(_P), void Function(_P)>(
        'gnutls_x509_privkey_deinit',
      ),
      keyGenerate = l
          .lookupFunction<
            Int Function(_P, Int, UnsignedInt, UnsignedInt),
            int Function(_P, int, int, int)
          >('gnutls_x509_privkey_generate'),
      keyExport = l
          .lookupFunction<
            Int Function(_P, Int, Pointer<Utf8>, UnsignedInt, Pointer<_Datum>),
            int Function(_P, int, Pointer<Utf8>, int, Pointer<_Datum>)
          >('gnutls_x509_privkey_export2_pkcs8'),
      crtInit = l.lookupFunction<Int Function(_PP), int Function(_PP)>(
        'gnutls_x509_crt_init',
      ),
      crtDeinit = l.lookupFunction<Void Function(_P), void Function(_P)>(
        'gnutls_x509_crt_deinit',
      ),
      setVersion = l
          .lookupFunction<Int Function(_P, UnsignedInt), int Function(_P, int)>(
            'gnutls_x509_crt_set_version',
          ),
      setSerial = l
          .lookupFunction<
            Int Function(_P, _P, Size),
            int Function(_P, _P, int)
          >('gnutls_x509_crt_set_serial'),
      setActivation = l
          .lookupFunction<Int Function(_P, Long), int Function(_P, int)>(
            'gnutls_x509_crt_set_activation_time',
          ),
      setExpiration = l
          .lookupFunction<Int Function(_P, Long), int Function(_P, int)>(
            'gnutls_x509_crt_set_expiration_time',
          ),
      setDn = l
          .lookupFunction<
            Int Function(_P, Pointer<Utf8>, _P),
            int Function(_P, Pointer<Utf8>, _P)
          >('gnutls_x509_crt_set_dn'),
      setKey = l.lookupFunction<Int Function(_P, _P), int Function(_P, _P)>(
        'gnutls_x509_crt_set_key',
      ),
      sign = l
          .lookupFunction<
            Int Function(_P, _P, _P, Int, UnsignedInt),
            int Function(_P, _P, _P, int, int)
          >('gnutls_x509_crt_sign2'),
      crtExport = l
          .lookupFunction<
            Int Function(_P, Int, Pointer<_Datum>),
            int Function(_P, int, Pointer<_Datum>)
          >('gnutls_x509_crt_export2');

  final int Function(_PP) keyInit, crtInit;
  final void Function(_P) keyDeinit, crtDeinit;
  final int Function(_P, int, int, int) keyGenerate;
  final int Function(_P, int, Pointer<Utf8>, int, Pointer<_Datum>) keyExport;
  final int Function(_P, int) setVersion, setActivation, setExpiration;
  final int Function(_P, _P, int) setSerial;
  final int Function(_P, Pointer<Utf8>, _P) setDn;
  final int Function(_P, _P) setKey;
  final int Function(_P, _P, _P, int, int) sign;
  final int Function(_P, int, Pointer<_Datum>) crtExport;
}
