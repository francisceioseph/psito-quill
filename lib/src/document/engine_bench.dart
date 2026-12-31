// A bancada de quem muda um capítulo por macros e confere pelo próprio motor: as
// sugestões da IA (D-157) e as decisões do telefone (D-161).
import '../book/docx_import.dart' show KitConverter;

/// Os arquivos de um trabalho. O motor nunca abre o capítulo mesmo: aberto numa
/// aba, ele viria só para leitura, e os comandos da Revisão não fariam nada,
/// calados (D-159).
class EngineBench {
  EngineBench(this.copy, this._convert) : files = [copy];
  static const acceptAll = '.uno:AcceptAllTrackedChanges',
      rejectAll = '.uno:RejectAllTrackedChanges';
  final String copy;
  final KitConverter _convert;
  final List<String> files;

  /// O que a última macro deixou.
  String? last;
  String? _saved;
  final _whole = <String, String>{};

  String _next() {
    final to = '$copy.${files.length}.odt';
    files.add(to);
    return to;
  }

  /// A [macro] numa cópia de [on]; null se ela não rodou.
  Future<String?> run(String macro, {String author = '', String? on}) async {
    final to = _next();
    final ok = await _convert.convertWith(
      on ?? copy,
      to,
      'odt',
      command: macro,
      args: '',
      author: author,
    );
    return last = ok ? to : null;
  }

  /// O que a última macro deixou, reaberto e gravado: o motor junta as marcas
  /// vizinhas de mesmo dono, hora e motivo só ao abrir. Sem isto, o arquivo diria
  /// duas onde a pessoa e o motor veem uma (D-164).
  Future<String?> settle() async {
    final from = last;
    if (from == null) return null;
    final to = _next();
    return last = await _convert.convert(from, to, 'odt') ? to : null;
  }

  /// [of] com tudo aceito ou rejeitado. O do capítulo de antes serve a todas as
  /// tentativas.
  Future<String?> all(String of, String command) async {
    if (of == copy) {
      if (_whole[command] case final done?) return done;
    }
    final to = _next();
    final ok = await _convert.convertWith(
      of,
      to,
      'odt',
      command: command,
      args: '',
    );
    if (ok && of == copy) _whole[command] = to;
    return ok ? to : null;
  }

  /// O capítulo de antes, regravado por este motor.
  Future<String?> saved() async {
    if (_saved case final s?) return s;
    final to = _next();
    return await _convert.convert(copy, to, 'odt') ? _saved = to : null;
  }
}
