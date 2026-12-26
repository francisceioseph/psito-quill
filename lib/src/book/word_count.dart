// As palavras dos capítulos e as do dia (D-083), para o livro aberto (o
// `BookController`) e para o fechado, quando o telefone o muda (D-141).
import 'dart:io';
import 'dart:math' as math;

import 'book.dart';
import 'book_io.dart';
import 'goals.dart';

/// Os capítulos de [book] cujo arquivo mudou desde a última contagem, pelo
/// caminho absoluto.
Map<String, BookNode> staleChapters(Book book, String dir) {
  final stale = <String, BookNode>{};
  for (final c in book.chapters) {
    final f = c.file == null ? null : File('$dir/${c.file}');
    if (f == null || !f.existsSync()) continue;
    if (f.lastModifiedSync().millisecondsSinceEpoch != c.wordsStamp) {
      stale[f.path] = c;
    }
  }
  return stale;
}

/// Põe as contagens nos capítulos [stale]. Devolve se a base de [log] mudou.
bool applyCounts(
  Map<String, BookNode> stale,
  Map<String, ChapterCount> counts,
  GoalLog? log,
) {
  var rebased = false;
  for (final MapEntry(:key, :value) in counts.entries) {
    final node = stale[key];
    if (node == null) continue;
    // Contado antes com outra regra (a data zerada, e já havia palavras):
    // a base do dia anda junto, para o que se escreveu hoje não mudar.
    if (node.wordsStamp == 0 && node.words > 0 && log != null) {
      final base = log.base[node.id];
      if (base != null) {
        log.base[node.id] = math.max(0, base + value.words - node.words);
        rebased = true;
      }
    }
    node
      ..words = value.words
      ..wordsStamp = value.stamp
      ..scenes = value.scenes
      ..comments = value.comments;
  }
  return rebased;
}

/// Põe as palavras de hoje de [book] em [log]; num dia novo, a base vira as de
/// agora. Devolve se mudou.
bool recordDay(Book book, GoalLog log, DateTime now) {
  var changed = log.roll(book, now);
  changed = log.adopt(book) || changed;
  final key = dayKey(now), today = log.written(book);
  if (log.days[key] != today && (today > 0 || log.days.containsKey(key))) {
    log.days[key] = today;
    changed = true;
  }
  return changed;
}

/// Reconta o livro fechado em [dir] e grava o que mudou. [closed] diz se ele
/// ainda está fechado depois de contar; null: abriu no meio, e quem o abriu
/// conta.
Future<GoalLog?> recountClosed(
  String dir,
  DateTime now, {
  required bool Function() closed,
}) async {
  final counts = await countChapterWords(
    staleChapters(readBook(dir), dir).keys.toList(),
  );
  if (!closed()) return null;
  // De novo: o arquivo pode ter mudado enquanto se contava.
  final book = readBook(dir), log = GoalLog.read(dir);
  var changed = false;
  if (counts.isNotEmpty) {
    changed = applyCounts(staleChapters(book, dir), counts, log);
    writeBook(dir, book);
  }
  if (recordDay(book, log, now) || changed) log.write(dir);
  return log;
}
