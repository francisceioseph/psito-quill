// As contas de um capítulo para quem o edita (D-165), feitas aqui, num isolate:
// a IA recebe os números sem gastar uma leitura do livro inteiro. São pistas, e
// não julgamentos: uma repetição pode ser de propósito.
import 'dart:isolate';

import '../book/book_search.dart' show ChapterSource;
import '../book/notes.dart' show foldName;
import 'ai_pending.dart' show speechIn;
import 'ai_reading.dart' show pendingOf;

/// Uma frase longa: o parágrafo, quantas palavras e o começo dela.
typedef LongSentence = ({int paragraph, int words, String start});

/// Uma palavra com conteúdo, quantas vezes e em que parágrafos.
typedef Repeated = ({String word, int count, List<int> paragraphs});

typedef Diagnosis = ({
  int words,
  int paragraphs,
  int sentences,

  /// As palavras que estão em falas.
  int spoken,
  int long,
  List<LongSentence> longest,
  List<Repeated> often,

  /// As que voltam três vezes ou mais em poucas linhas.
  List<Repeated> close,
});

const longSentence = 40, _closeWithin = 60;

/// null: o capítulo não se leu.
Future<Map<String, Diagnosis?>> diagnoseApart(List<ChapterSource> sources) =>
    Isolate.run(
      () => {
        for (final s in sources)
          s.id: switch (pendingOf(s)) {
            final doc? => diagnose([for (final p in doc.doc.paras) p.text]),
            _ => null,
          },
      },
    );

final _word = RegExp(r"[\p{L}\p{N}]+(?:[-'’][\p{L}\p{N}]+)*", unicode: true);
final _sentence = RegExp(r'[^.!?…]+[.!?…]*[»”"’)]*');

/// As que toda frase tem, em português e em inglês: a repetição delas não diz
/// nada. Sem acento.
final _common = {
  ...'para como mais muito pelo pela pelos pelas esse essa esses essas este esta '
          'estes estas isso isto aquele aquela aqueles aquelas aquilo dele dela deles '
          'delas voce voces nosso nossa seus suas minha meus minhas quando onde porque '
          'entao ainda tambem depois antes sobre entre ate sem com nao sim mas nem '
          'que quem qual quais cada todo toda todos todas tudo nada algo alguem ninguem '
          'algum alguma alguns algumas nenhum nenhuma outro outra outros outras mesmo '
          'mesma apenas agora aqui ali estava estavam estar esta estao era eram ser sido '
          'foram fosse tinha tinham havia haviam tem ter teve seria seriam pode podia '
          'podiam poder fazer fez faz vai iam indo disse numa num duas dois tres '
          'that this with from they them their there then than what when where which '
          'were was have had has been being would could should will into onto over '
          'your you his her hers its our ours not but and the for are all any some '
          'just like only very about said'
      .split(' '),
};

Diagnosis diagnose(List<String> paragraphs, {int most = 12}) {
  var words = 0, sentences = 0, spoken = 0, filled = 0;
  final long = <LongSentence>[];
  // Por palavra sem acento: a grafia da primeira vez, e onde (o parágrafo e a
  // posição no capítulo).
  final seen = <String, ({String word, List<(int, int)> at})>{};
  for (final (i, text) in paragraphs.indexed) {
    if (text.trim().isEmpty) continue;
    filled++;
    for (final m in _sentence.allMatches(text)) {
      final n = _word.allMatches(m[0]!).length;
      if (n == 0) continue;
      sentences++;
      if (n >= longSentence) {
        final s = m[0]!.trim();
        long.add((
          paragraph: i + 1,
          words: n,
          start: s.length > 80 ? '${s.substring(0, 80)}…' : s,
        ));
      }
    }
    final said = speechIn(text);
    for (final m in _word.allMatches(text)) {
      if (said.any((s) => m.start >= s.$1 && m.start < s.$2)) spoken++;
      final key = foldName(m[0]!);
      if (key.length >= 4 && !_common.contains(key)) {
        (seen[key] ??= (
          word: m[0]!.toLowerCase(),
          at: [],
        )).at.add((i + 1, words));
      }
      words++;
    }
  }
  long.sort((a, b) => b.words - a.words);
  Repeated repeated(String word, List<(int, int)> at) => (
    word: word,
    count: at.length,
    paragraphs: {for (final (p, _) in at) p}.toList(),
  );
  final often = [
    for (final s in seen.values)
      if (s.at.length >= 4) repeated(s.word, s.at),
  ]..sort((a, b) => b.count - a.count);
  final close = <Repeated>[];
  for (final (:word, :at) in seen.values) {
    var i = 0;
    while (i < at.length) {
      var k = i;
      while (k + 1 < at.length && at[k + 1].$2 - at[i].$2 <= _closeWithin) {
        k++;
      }
      if (k - i >= 2) {
        close.add(repeated(word, at.sublist(i, k + 1)));
        i = k + 1;
      } else {
        i++;
      }
    }
  }
  close.sort((a, b) => b.count - a.count);
  return (
    words: words,
    paragraphs: filled,
    sentences: sentences,
    spoken: spoken,
    long: long.length,
    longest: long.take(most).toList(),
    often: often.take(most * 2).toList(),
    close: close.take(most * 2).toList(),
  );
}
