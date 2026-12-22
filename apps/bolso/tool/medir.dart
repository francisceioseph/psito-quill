// A medição do app no aparelho: o app de sempre, com os tempos dos quadros e
// da leitura dos capítulos no log. Rodar em profile, com um livro já trazido:
//
//   flutter run --profile -t tool/medir.dart
//
// e rolar um capítulo; a cada 5 s com quadros novos, sai uma linha "MEDIDA".
// ignore_for_file: avoid_print
import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:bolso/main.dart' as app;
import 'package:bolso/src/phone.dart';
import 'package:flutter/widgets.dart';
import 'package:psito_quill_book/chapter_text.dart';

String _stats(List<int> micros) {
  micros.sort();
  String at(double p) =>
      (micros[((micros.length - 1) * p).round()] / 1000).toStringAsFixed(1);
  return 'p50 ${at(.5)} p90 ${at(.9)} p99 ${at(.99)} max ${at(1)} ms';
}

Future<void> _measureChapters() async {
  final root = Directory('${await const AndroidPhone().filesDir()}/livros');
  if (!root.existsSync()) return;
  final files = [
    for (final f in root.listSync(recursive: true).whereType<File>())
      if (f.path.contains('/capitulos/')) f.path,
  ];
  if (files.isEmpty) return;
  final times = <int>[];
  var blocks = 0;
  for (final f in files) {
    final w = Stopwatch()..start();
    final t = await Isolate.run(() => readChapterText(f));
    times.add(w.elapsedMicroseconds);
    blocks += t?.blocks.length ?? 0;
  }
  print(
    'MEDIDA ler ${files.length} capítulos, $blocks blocos: ${_stats(times)}',
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final frames = <FrameTiming>[];
  WidgetsBinding.instance.addTimingsCallback(frames.addAll);
  await _measureChapters();
  await app.main();
  Timer.periodic(const Duration(seconds: 5), (_) {
    if (frames.length < 30) return;
    print(
      'MEDIDA ${frames.length} quadros: '
      'montar ${_stats([for (final f in frames) f.buildDuration.inMicroseconds])}; '
      'desenhar ${_stats([for (final f in frames) f.rasterDuration.inMicroseconds])}',
    );
    frames.clear();
  });
}
