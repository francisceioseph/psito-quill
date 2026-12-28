// O que vai no QR (D-129): onde está o computador, a impressão digital do
// certificado dele e um segredo que serve uma vez. E o que os dois lados
// calculam do mesmo jeito.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Um segredo novo: 256 bits do gerador do sistema.
String newSecret() {
  final r = Random.secure();
  return encodeBytes([for (var i = 0; i < 32; i++) r.nextInt(256)]);
}

String encodeBytes(List<int> b) => base64Url.encode(b).replaceAll('=', '');

/// null: não é um base64url que vale.
List<int>? decodeBytes(String s) {
  try {
    return base64Url.decode(base64Url.normalize(s));
  } on FormatException {
    return null;
  }
}

List<int> digestOf(String key) => sha256.convert(utf8.encode(key)).bytes;

/// A impressão digital de um certificado (o DER dele).
List<int> fingerprintOf(List<int> der) => sha256.convert(der).bytes;

/// Compara sem parar no primeiro byte diferente: o tempo não diz onde.
bool sameBytes(List<int> a, List<int> b) {
  var d = a.length ^ b.length;
  for (var i = 0; i < min(a.length, b.length); i++) {
    d |= a[i] ^ b[i];
  }
  return d == 0;
}

/// O número que aparece nos dois aparelhos ao parear ("482 913"). Sai do
/// resumo da chave do telefone: outro app que tenha pegado o link mostra outro.
String checkNumber(List<int> keyDigest) {
  var n = 0;
  for (final b
      in sha256
          .convert([...utf8.encode('numero:'), ...keyDigest])
          .bytes
          .take(6)) {
    n = n * 256 + b;
  }
  final s = (n % 1000000).toString().padLeft(6, '0');
  return '${s.substring(0, 3)} ${s.substring(3)}';
}

/// Um endereço da rede de casa (ou deste aparelho): só com ele se fala. As
/// redes de fora e as das operadoras (100.64/10) ficam de fora.
bool isLocalAddress(InternetAddress a) {
  if (a.type != InternetAddressType.IPv4) return false;
  final b = a.rawAddress;
  return b[0] == 10 ||
      b[0] == 127 ||
      (b[0] == 172 && b[1] >= 16 && b[1] < 32) ||
      (b[0] == 192 && b[1] == 168) ||
      (b[0] == 169 && b[1] == 254);
}

/// O tipo do serviço no mDNS, e o nome dele: um pedaço da impressão digital,
/// que não diz de quem é o computador.
const serviceType = '_psitoquill._tcp';
String serviceName(List<int> fingerprint) =>
    'quill-${[for (final b in fingerprint.take(6)) b.toRadixString(16).padLeft(2, '0')].join()}';

/// `psitoquill://parear?v=1&h=192.168.0.5,10.0.0.3&p=48231&d=...&s=...`
class PairingLink {
  const PairingLink({
    required this.hosts,
    required this.port,
    required this.fingerprint,
    required this.secret,
  });

  final List<String> hosts;
  final int port;
  final List<int> fingerprint;
  final String secret;

  static const scheme = 'psitoquill';
  static const maxHosts = 4;

  @override
  String toString() =>
      '$scheme://parear?v=1&h=${hosts.join(',')}&p=$port'
      '&d=${encodeBytes(fingerprint)}&s=$secret';

  /// null: não é um link de parear, ou aponta para fora da rede local. O
  /// texto vem de fora (a câmera, outro app): nada dele é confiado.
  static PairingLink? parse(String text) {
    if (text.length > 600) return null;
    final Uri u;
    final Map<String, String> q;
    try {
      u = Uri.parse(text.trim());
      q = u.queryParameters;
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
    if (u.scheme != scheme || u.host != 'parear' || q['v'] != '1') return null;
    final hosts = (q['h'] ?? '').split(',');
    final port = int.tryParse(q['p'] ?? '') ?? 0;
    final fingerprint = decodeBytes(q['d'] ?? '');
    final secret = q['s'] ?? '';
    if (hosts.length > maxHosts ||
        !hosts.every(isLocalHost) ||
        port < 1 ||
        port > 65535 ||
        fingerprint?.length != 32 ||
        decodeBytes(secret)?.length != 32) {
      return null;
    }
    return PairingLink(
      hosts: hosts,
      port: port,
      fingerprint: fingerprint!,
      secret: secret,
    );
  }
}

/// [host] é um endereço IPv4 da rede local, escrito em números: um nome
/// poderia levar a qualquer lugar.
bool isLocalHost(String host) {
  final a = InternetAddress.tryParse(host);
  return a != null && isLocalAddress(a);
}
