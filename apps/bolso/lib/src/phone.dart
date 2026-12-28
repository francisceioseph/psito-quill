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

abstract interface class Phone {
  /// A pasta particular do app: nenhum outro app a lê.
  Future<String> filesDir();

  /// Abre o seletor de pastas do sistema e copia o livro escolhido para uma
  /// pasta temporária; null se a pessoa desistiu. Lança [NotABookException]
  /// ou [PlatformException].
  Future<BroughtBook?> pickBook();

  /// A marca e o modelo: é o que o computador mostra ao parear.
  Future<String> deviceName();

  /// Quem recebe um link de parear, o que abriu o app e os seguintes.
  void onLink(void Function(String) listener);

  /// O endereço do computador que anuncia [name] na rede local; null se
  /// ninguém responde.
  Future<({String host, int port})?> findComputer(String name);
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
  void onLink(void Function(String) listener) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'link') listener(call.arguments as String);
    });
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
