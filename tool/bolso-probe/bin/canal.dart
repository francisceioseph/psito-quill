// Sonda B0: o canal pelo TLS do Dart, com o certificado fixado pelo QR. Só no
// 127.0.0.1. Uso: canal <pasta com quill.{crt,key} e falso.{crt,key}>
// ignore_for_file: avoid_print
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

const maxPrimeira = 256; // o que se aceita ler de quem ainda não provou nada
const prazoPrimeira = Duration(milliseconds: 500);

String novoSegredo() {
  final r = Random.secure();
  return base64Url.encode([for (var i = 0; i < 32; i++) r.nextInt(256)]);
}

bool iguais(List<int> a, List<int> b) {
  var d = a.length ^ b.length;
  for (var i = 0; i < min(a.length, b.length); i++) {
    d |= a[i] ^ b[i];
  }
  return d == 0;
}

/// O computador: guarda só o resumo da chave de cada telefone.
class Servidor {
  Servidor(this.porta, this._s);
  final int porta;
  final SecureServerSocket _s;
  String? segredoDoQr;
  DateTime validoAte = DateTime(0);
  final pareados = <List<int>>[];

  static Future<Servidor> abre(String base) async {
    final c = SecurityContext(withTrustedRoots: false)
      ..minimumTlsProtocolVersion = TlsProtocolVersion.tls1_3
      ..useCertificateChain('$base.crt')
      ..usePrivateKey('$base.key');
    final s = await SecureServerSocket.bind(InternetAddress.loopbackIPv4, 0, c);
    final eu = Servidor(s.port, s);
    s.listen((x) => unawaited(eu._atende(x)), onError: (_) {});
    return eu;
  }

  void mostraQr({Duration vale = const Duration(minutes: 2)}) {
    segredoDoQr = novoSegredo();
    validoAte = DateTime.now().add(vale);
  }

  Future<void> _atende(SecureSocket x) async {
    final buf = BytesBuilder(copy: false);
    var provado = false;
    var bytes = 0;
    final prazo = Timer(prazoPrimeira, x.destroy);
    try {
      await for (final b in x) {
        if (provado) {
          bytes += b.length;
          continue;
        }
        buf.add(b);
        // O corpo pode chegar grudado na primeira linha: só ela tem o limite.
        final tudo = buf.toBytes();
        final fim = tudo.indexOf(10);
        if (fim > maxPrimeira || (fim < 0 && tudo.length > maxPrimeira)) {
          return x.destroy();
        }
        if (fim < 0) continue;
        bytes = tudo.length - fim - 1;
        buf.clear();
        final p = utf8
            .decode(tudo.sublist(0, fim), allowMalformed: true)
            .split(' ');
        if (p case ['parear', final segredo, final chave]) {
          final s = segredoDoQr;
          segredoDoQr = null; // uma tentativa só, certa ou errada
          provado =
              s != null &&
              DateTime.now().isBefore(validoAte) &&
              iguais(utf8.encode(s), utf8.encode(segredo));
          if (provado) pareados.add(sha256.convert(utf8.encode(chave)).bytes);
        } else if (p case ['ola', final chave]) {
          final h = sha256.convert(utf8.encode(chave)).bytes;
          provado = pareados.any((q) => iguais(q, h));
        }
        if (!provado) return x.destroy();
        prazo.cancel();
        x.write('ok\n');
      }
      if (provado) {
        x.write('$bytes\n');
        await x.close();
      } else {
        // O outro lado fechou a metade dele sem provar nada: solta a nossa.
        x.destroy();
      }
    } on Exception {
      x.destroy();
    } finally {
      prazo.cancel();
    }
  }

  Future<void> fecha() => _s.close();
}

/// O telefone: manda [linha] só depois de conferir a impressão digital.
Future<String> fala(
  int porta,
  List<int> digital,
  String linha, {
  int corpo = 0,
}) async {
  SecureSocket x;
  try {
    x = await SecureSocket.connect(
      InternetAddress.loopbackIPv4,
      porta,
      // Sem as raízes do sistema: um certificado de uma autoridade conhecida
      // passaria sem chamar o onBadCertificate.
      context: SecurityContext(withTrustedRoots: false)
        ..minimumTlsProtocolVersion = TlsProtocolVersion.tls1_3,
      onBadCertificate: (c) => iguais(sha256.convert(c.der).bytes, digital),
      timeout: const Duration(seconds: 3),
    );
  } on HandshakeException {
    return 'certificado recusado';
  }
  try {
    x.write(linha);
    final pedaco = Uint8List(64 * 1024);
    for (var n = 0; n < corpo; n += pedaco.length) {
      x.add(pedaco);
      if (n % (1 << 20) == 0) await x.flush();
    }
    await x.flush();
    unawaited(x.close().then((_) {}, onError: (_) {}));
    final r = await utf8.decodeStream(x).timeout(const Duration(seconds: 15));
    return r.isEmpty ? 'fechado' : r.trim().replaceAll('\n', ' ');
  } on Exception {
    return 'fechado';
  } finally {
    x.destroy();
  }
}

List<int> digitalDe(String pem) => sha256
    .convert(
      base64.decode(
        pem.split('\n').where((l) => !l.startsWith('-----')).join(),
      ),
    )
    .bytes;

int rss() => ProcessInfo.currentRss ~/ 1024;

Future<void> main(List<String> a) async {
  final d = a[0];
  final digital = digitalDe(File('$d/quill.crt').readAsStringSync());
  var falhas = 0;
  void confere(String nome, String veio, String quer) {
    final ok = veio == quer;
    if (!ok) falhas++;
    print('${ok ? "ok   " : "FALHA"} $nome: $veio');
  }

  await Future<void>.delayed(const Duration(milliseconds: 300));
  final m0 = rss();
  final s = await Servidor.abre('$d/quill');
  final falso = await Servidor.abre('$d/falso');
  await Future<void>.delayed(const Duration(milliseconds: 300));
  final m1 = rss();

  final chave = novoSegredo();
  confere(
    'sem QR na tela, parear',
    await fala(s.porta, digital, 'parear x y\n'),
    'fechado',
  );
  s.mostraQr();
  final qr = s.segredoDoQr!;
  final qrTexto =
      'psitoquill:parear?h=192.168.100.100:45678'
      '&d=${base64Url.encode(digital)}&s=$qr';
  confere(
    'segredo certo',
    await fala(s.porta, digital, 'parear $qr $chave\n'),
    'ok 0',
  );
  confere(
    'o mesmo QR de novo',
    await fala(s.porta, digital, 'parear $qr outra\n'),
    'fechado',
  );
  s.mostraQr();
  final qr2 = s.segredoDoQr!;
  confere(
    'segredo errado',
    await fala(s.porta, digital, 'parear ${novoSegredo()} outra\n'),
    'fechado',
  );
  confere(
    'o certo depois do errado (queimado)',
    await fala(s.porta, digital, 'parear $qr2 outra\n'),
    'fechado',
  );
  s.mostraQr(vale: const Duration(milliseconds: -1));
  confere(
    'QR vencido',
    await fala(s.porta, digital, 'parear ${s.segredoDoQr} outra\n'),
    'fechado',
  );
  confere(
    'telefone pareado',
    await fala(s.porta, digital, 'ola $chave\n'),
    'ok 0',
  );
  confere(
    'telefone desconhecido',
    await fala(s.porta, digital, 'ola ${novoSegredo()}\n'),
    'fechado',
  );
  confere(
    'computador falso',
    await fala(falso.porta, digital, 'ola $chave\n'),
    'certificado recusado',
  );
  confere(
    'primeira mensagem grande demais',
    await fala(s.porta, digital, 'x' * 5000),
    'fechado',
  );
  final mudo = Stopwatch()..start();
  confere(
    'conecta e fica mudo',
    await fala(s.porta, digital, 'ola'),
    'fechado',
  );
  confere(
    '  e cai em menos de 1 s',
    '${mudo.elapsedMilliseconds < 1000}',
    'true',
  );
  // Mudo, mas sem fechar: o prazo o derruba.
  final parado = await SecureSocket.connect(
    InternetAddress.loopbackIPv4,
    s.porta,
    context: SecurityContext(withTrustedRoots: false),
    onBadCertificate: (_) => true,
  );
  mudo.reset();
  await parado.drain<void>().catchError((_) {});
  confere(
    'mudo e aberto cai pelo prazo',
    '${mudo.elapsedMilliseconds < 1500}',
    'true',
  );
  parado.destroy();
  // Alguém que nem fala TLS.
  final cru = await Socket.connect(InternetAddress.loopbackIPv4, s.porta);
  cru.write('GET / HTTP/1.0\r\n\r\n');
  await cru.drain<void>().catchError((_) {});
  cru.destroy();
  confere(
    'depois do lixo, o serviço vive',
    await fala(s.porta, digital, 'ola $chave\n'),
    'ok 0',
  );

  const mb = 20;
  final t = Stopwatch()..start();
  confere(
    '$mb MB',
    await fala(s.porta, digital, 'ola $chave\n', corpo: mb << 20),
    'ok ${mb << 20}',
  );
  print('      (${t.elapsedMilliseconds} ms)');
  s.pareados.clear();
  confere(
    'depois de "Esquecer"',
    await fala(s.porta, digital, 'ola $chave\n'),
    'fechado',
  );
  print('QR: ${qrTexto.length} letras');
  print(
    'RSS (KB): antes $m0, dois serviços parados $m1 (+${m1 - m0}), no fim ${rss()}',
  );
  if (a.length > 1) {
    print('PORTA ${s.porta}');
    await Future<void>.delayed(const Duration(seconds: 4));
  }
  await s.fecha();
  await falso.fecha();
  print(falhas == 0 ? 'TUDO CERTO' : '$falhas FALHAS');
  exit(falhas == 0 ? 0 : 1);
}
