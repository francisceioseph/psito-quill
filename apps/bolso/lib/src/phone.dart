// O que o app pede ao Android (a porta) e quem fala com ele pelo canal
// (`MainActivity.kt`). Os testes usam um telefone falso.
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
}
