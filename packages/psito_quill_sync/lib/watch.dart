// Saber na hora que um livro escolhido mudou (D-137): o telefone, com o app
// aberto, deixa um pedido esperando, e o computador responde quando algo muda.
// O disco só é vigiado enquanto há quem espere.
import 'dart:async';
import 'dart:io';

import 'package:psito_quill_book/book_io.dart' show bookFileName;
import 'package:psito_quill_book/proposals.dart' show proposalsFileName;

import 'manifest.dart';

/// Uma marca do estado dos livros em [dirs]: muda quando um arquivo que vai
/// ao telefone muda.
String booksMark(List<String> dirs) {
  var h = 17;
  for (final dir in dirs) {
    h = Object.hash(h, dir);
    Set<String> paths;
    try {
      paths = bookPaths(dir);
    } on Object {
      // Um livro que não se lê agora conta como outro estado.
      paths = {bookFileName};
    }
    // As propostas da IA (D-166) não vão na lista, mas também são novidade.
    for (final p in [...paths, proposalsFileName]) {
      final s = FileStat.statSync('$dir/$p');
      h = Object.hash(h, p, s.size, s.modified.microsecondsSinceEpoch);
    }
  }
  return h.toRadixString(16);
}

/// Espera um arquivo dos livros em [dirs] mudar, ou [stop], ou [limit].
Future<void> waitBooks(
  List<String> dirs, {
  required Future<void> stop,
  required Duration limit,
  Duration settle = const Duration(milliseconds: 700),
}) async {
  final done = Completer<void>();
  Timer? calm;
  void end() {
    if (!done.isCompleted) done.complete();
  }

  final watches = <StreamSubscription<void>>[];
  for (final dir in dirs) {
    for (final (path, prefix) in [
      (dir, ''),
      for (final d in const ['capitulos', 'rascunhos', 'referencia', 'notas'])
        ('$dir/$d', '$d/'),
    ]) {
      try {
        if (!Directory(path).existsSync()) continue;
        watches.add(
          Directory(path).watch().listen((e) {
            final to = e is FileSystemMoveEvent ? e.destination : null;
            bool ours(String? p) =>
                p != null &&
                (isBookFile('$prefix${p.substring(p.lastIndexOf('/') + 1)}') ||
                    p == '$dir/$proposalsFileName');
            if (!ours(e.path) && !ours(to)) return;
            // Uma gravação mexe em vários arquivos: espera ela acabar.
            calm?.cancel();
            calm = Timer(settle, end);
          }, onError: (_) {}),
        );
      } on FileSystemException {
        // Sem como vigiar: fica o prazo.
      }
    }
  }
  final late = Timer(limit, end);
  unawaited(stop.then((_) => end()));
  try {
    await done.future;
  } finally {
    calm?.cancel();
    late.cancel();
    for (final w in watches) {
      unawaited(w.cancel());
    }
  }
}
