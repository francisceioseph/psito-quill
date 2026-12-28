// O que o app pede ao Android (a porta) e quem fala com ele pelo canal
// (`MainActivity.kt`). Os testes usam um telefone falso.
import 'dart:async';

import 'package:flutter/services.dart';

/// Um livro recém-copiado para a pasta particular do app: a pasta temporária
/// e o nome que a original tinha.
typedef BroughtBook = ({String dir, String name});

/// A pasta escolhida não tem um `livro.json`.
class NotABookException implements Exception {
  const NotABookException();
}

/// O que a tela da câmera diz.
typedef ScanTexts = ({String aim, String wrong, String cancel});

/// A câmera não abriu; [denied] se a pessoa não deu a permissão.
class NoCameraException implements Exception {
  const NoCameraException({required this.denied});
  final bool denied;
}

abstract interface class Phone {
  /// A pasta particular do app: nenhum outro app a lê.
  Future<String> filesDir();

  /// Abre o seletor de pastas do sistema e copia o livro escolhido para uma
  /// pasta temporária; null se a pessoa desistiu. Lança [NotABookException]
  /// ou [PlatformException].
  Future<BroughtBook?> pickBook();

  /// A marca e o modelo: é o que o computador mostra ao parear.
  Future<String> deviceName();

  /// Lê um código de parear com a câmera; null se a pessoa desistiu. Lança
  /// [NoCameraException].
  Future<String?> scanCode(ScanTexts texts);

  /// Quem recebe um link de parear, o que abriu o app e os seguintes.
  void onLink(void Function(String) listener);

  /// O endereço do computador que anuncia [name] na rede local; null se
  /// ninguém responde.
  Future<({String host, int port})?> findComputer(String name);

  /// Liga ou desliga o acerto de tempos em tempos com o app fechado (D-134).
  Future<void> scheduleSync(bool on);

  /// Quem acerta quando o sistema chama, com o app na memória.
  void onBackground(Future<void> Function() sync);
}

class AndroidPhone implements Phone {
  const AndroidPhone();

  static const _channel = MethodChannel('org.psito.quill.bolso/telefone');

  @override
  Future<String> filesDir() async =>
      (await _channel.invokeMethod<String>('filesDir'))!;

  @override
  Future<BroughtBook?> pickBook() async {
    try {
      final r = await _channel.invokeMapMethod<String, String>('pickBook');
      return r == null ? null : (dir: r['dir']!, name: r['name']!);
    } on PlatformException catch (e) {
      if (e.code == 'not-a-book') throw const NotABookException();
      rethrow;
    }
  }

  @override
  Future<String> deviceName() async =>
      await _channel.invokeMethod<String>('deviceName') ?? 'Android';

  @override
  Future<String?> scanCode(ScanTexts texts) async {
    try {
      return await _channel.invokeMethod<String>('scanCode', {
        'aim': texts.aim,
        'wrong': texts.wrong,
        'cancel': texts.cancel,
      });
    } on PlatformException catch (e) {
      throw NoCameraException(denied: e.code == 'camera-denied');
    }
  }

  static void Function(String)? _link;
  static Future<void> Function()? _sync;

  static void _listen() => _channel.setMethodCallHandler((call) async {
    switch (call.method) {
      case 'link':
        _link?.call(call.arguments as String);
      case 'sync':
        await _sync?.call();
    }
  });

  @override
  Future<void> scheduleSync(bool on) async {
    try {
      await _channel.invokeMethod<void>('scheduleSync', on);
    } on PlatformException {
      // Sem o fundo, o acerto com o app aberto continua.
    }
  }

  @override
  void onBackground(Future<void> Function() sync) {
    _sync = sync;
    _listen();
  }

  /// O motor sem tela terminou: o sistema pode encerrar o trabalho.
  Future<void> backgroundDone() => _channel.invokeMethod<void>('syncDone');

  @override
  void onLink(void Function(String) listener) {
    _link = listener;
    _listen();
    unawaited(
      _channel.invokeMethod<String>('takeLink').then((l) {
        if (l != null) listener(l);
      }),
    );
  }

  @override
  Future<({String host, int port})?> findComputer(String name) async {
    try {
      final at = await _channel.invokeMethod<String>('findComputer', name);
      final cut = at?.lastIndexOf(':') ?? -1;
      final port = cut < 0 ? null : int.tryParse(at!.substring(cut + 1));
      return port == null ? null : (host: at!.substring(0, cut), port: port);
    } on PlatformException {
      return null;
    }
  }
}
