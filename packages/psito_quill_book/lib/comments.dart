// Os comentários de um documento fechado (D-142): lidos do `content.xml`, em
// conversas, com o parágrafo e o trecho, e o que o telefone muda neles. Puro:
// quem grava é o motor, e aqui se confere o que ele fez.
//
// Um comentário se acha pelo autor, pela data e pelo texto: o nome dele no
// arquivo ("__Annotation__12") o motor pode trocar a cada gravação.
import 'dart:convert';
import 'dart:io';

import 'merge.dart' show sameList;
import 'odf_text.dart';
import 'odt_zip.dart';
import 'paragraphs.dart';

/// Quem é um comentário. [date] é "2026-12-26T09:00:00", sem a fração.
typedef CommentKey = ({String author, String date, String text});

enum CommentAction {
  reply('responder'),
  resolve('resolver'),
  reopen('reabrir'),

  // Os do D-161: um computador de antes não os conhece.
  create('comentar'),
  edit('editar'),
  remove('apagar');

  const CommentAction(this.key);
  final String key;
  bool get isNew => index >= create.index;
}

/// Onde um comentário novo vai: o parágrafo como o telefone o mostrava, e o
/// trecho dele, a [offset] letras do começo. Sem trecho, é do parágrafo todo.
typedef CommentAnchor = ({int para, String text, String quote, int offset});

/// O que se fez num comentário no telefone. Na resposta e num comentário novo,
/// [text] é ele e [when] é a hora dele: por ela se sabe que já entrou. Num
/// editado, [text] é o que ele passa a dizer.
typedef CommentChange = ({
  String id,
  String doc,
  CommentKey at,
  CommentAction action,
  String text,
  String when,
  CommentAnchor? anchor,
});

class BookComment {
  const BookComment(this.key, {this.quote = ''});
  final CommentKey key;

  /// O trecho comentado; vazio num ponto do texto.
  final String quote;
}

class BookThread {
  const BookThread(
    this.root,
    this.replies, {
    required this.resolved,
    required this.para,
    this.offset = 0,
    this.was,
  });
  final BookComment root;

  /// Quem ele é na cópia, se o texto mudou no telefone.
  final CommentKey? was;
  CommentKey get origin => was ?? root.key;
  final List<BookComment> replies;
  final bool resolved;

  /// O parágrafo, na conta do `readParagraphs`; −1 se está fora deles.
  final int para;

  /// Quanto texto do parágrafo vem antes do comentário.
  final int offset;

  BookThread copyWith({
    BookComment? root,
    List<BookComment>? replies,
    bool? resolved,
    int? para,
  }) => BookThread(
    root ?? this.root,
    replies ?? this.replies,
    resolved: resolved ?? this.resolved,
    para: para ?? this.para,
    offset: offset,
    was: root == null ? was : origin,
  );
}

/// Uma data do arquivo ou de um [DateTime], até o segundo.
String commentDate(String iso) => iso.length > 19 ? iso.substring(0, 19) : iso;

final _open = RegExp(r'<office:annotation(\s[^>]*?)?(/?)>');
const _close = '</office:annotation>';
final _creator = RegExp(r'<dc:creator>([\s\S]*?)</dc:creator>');
final _date = RegExp(r'<dc:date>([\s\S]*?)</dc:date>');
final _para = RegExp(r'<text:p(?:\s[^>]*?)?(?:/>|>([\s\S]*?)</text:p>)');
final _all = RegExp(
  r'<office:annotation(?=[\s>])[\s\S]*?</office:annotation>|<office:annotation-end\b[^>]*/>',
);

String _without(String xml) => xml.replaceAll(_all, '');

/// As conversas de [xml] (um `content.xml`), na ordem do texto. Uma resposta
/// cujo comentário sumiu vira uma conversa sozinha.
List<BookThread> parseThreads(String xml) {
  if (!xml.contains('<office:annotation')) return const [];
  final spans = <(int, int)>[];
  parseParagraphs(xml, spans: spans);
  final found =
      <
        ({String? name, String? parent, bool resolved, int at, BookComment c})
      >[];
  for (final m in _open.allMatches(xml)) {
    final stop = m[2]!.isNotEmpty ? -1 : xml.indexOf(_close, m.end);
    if (stop < 0) continue;
    final attrs = odfAttrs(m[1] ?? ''), inner = xml.substring(m.end, stop);
    final name = attrs['office:name'];
    var quote = '';
    if (name != null) {
      final from = stop + _close.length;
      for (final e in RegExp(
        r'<office:annotation-end\b([^>]*)/>',
      ).allMatches(xml, from)) {
        if (odfAttrs(e[1]!)['office:name'] != name) continue;
        quote = odfParagraphText(
          odfWithoutNotes(_without(xml.substring(from, e.start)))
              .replaceAll(RegExp('</text:(p|h)>'), ' '),
        ).trim();
        break;
      }
    }
    found.add((
      name: name,
      parent: attrs['loext:parent-name'],
      resolved: attrs['loext:resolved'] == 'true',
      at: m.start,
      c: BookComment((
        author: odfUnescape(_creator.firstMatch(inner)?[1] ?? ''),
        date: commentDate(_date.firstMatch(inner)?[1] ?? ''),
        text: [
          for (final p in _para.allMatches(inner)) odfParagraphText(p[1] ?? ''),
        ].join('\n'),
      ), quote: quote),
    ));
  }
  final byName = {for (final f in found) ?f.name: f};
  // A resposta de uma resposta é da conversa do comentário de cima.
  int top(int i) {
    var f = found[i];
    for (var hops = 0; hops < found.length; hops++) {
      final up = byName[f.parent];
      if (up == null) break;
      f = up;
    }
    return found.indexWhere((x) => x.at == f.at);
  }

  final tops = [for (var i = 0; i < found.length; i++) top(i)];
  int paraOf(int at) => spans.indexWhere((s) => at >= s.$1 && at < s.$2);
  int before(int at) => switch (paraOf(at)) {
    -1 => 0,
    final p => odfParagraphText(
      _without(xml.substring(spans[p].$1, at)),
    ).length,
  };
  return [
    for (final (i, f) in found.indexed)
      if (tops[i] == i)
        BookThread(
          f.c,
          [
            for (final (k, r) in found.indexed)
              if (k != i && tops[k] == i) r.c,
          ],
          resolved: f.resolved,
          para: paraOf(f.at),
          offset: before(f.at),
        ),
  ];
}

/// As conversas do ODT em [path]; null se não se lê. É para um isolate.
List<BookThread>? readThreads(String path) {
  final xml = _contentOf(path);
  return xml == null ? null : parseThreads(xml);
}

String? _contentOf(String path) {
  try {
    final b = readZipEntry(File(path).readAsBytesSync(), 'content.xml');
    return b == null ? null : utf8.decode(b, allowMalformed: true);
  } on FileSystemException {
    return null;
  }
}

/// O texto e as conversas de um ODT, cada um à parte: o motor renumera os nomes
/// internos dos comentários, e um parágrafo com um deles nunca sairia igual.
({ParaDoc text, List<BookThread> threads})? readApart(String path) {
  final xml = _contentOf(path), threads = readThreads(path);
  return xml == null || threads == null
      ? null
      : (text: parseParagraphs(_without(xml)), threads: threads);
}

/// O documento sem os comentários é o mesmo em [a] e em [b]?
bool sameBesideComments(String a, String b) {
  final x = _contentOf(a), y = _contentOf(b);
  if (x == null || y == null) return false;
  return sameList(
    parseParagraphs(_without(x)).signatures,
    parseParagraphs(_without(y)).signatures,
  );
}

/// A conversa [t] já tem o que [c] pede.
bool commentDone(BookThread t, CommentChange c) => switch (c.action) {
  CommentAction.reply => t.replies.any(
    (r) => r.key.date == c.when && r.key.text == c.text,
  ),
  CommentAction.resolve => t.resolved,
  CommentAction.reopen => !t.resolved,
  CommentAction.create =>
    t.root.key.date == c.when && t.root.key.text == c.text,
  CommentAction.edit => t.root.key.text == c.text,
  CommentAction.remove => false,
};

/// As conversas com o que se fez no telefone por cima; [me] assina as
/// respostas e os comentários novos.
List<BookThread> withChanges(
  List<BookThread> threads,
  Iterable<CommentChange> changes,
  String me,
) {
  final out = <BookThread>[];
  for (var t in threads) {
    var gone = false;
    for (final c in changes) {
      if (c.at != t.origin || commentDone(t, c)) continue;
      switch (c.action) {
        case CommentAction.reply:
          t = t.copyWith(
            replies: [
              ...t.replies,
              BookComment((author: me, date: c.when, text: c.text)),
            ],
          );
        case CommentAction.resolve || CommentAction.reopen:
          t = t.copyWith(resolved: c.action == CommentAction.resolve);
        case CommentAction.edit:
          final k = t.root.key;
          t = t.copyWith(
            root: BookComment((
              author: k.author,
              date: k.date,
              text: c.text,
            ), quote: t.root.quote),
          );
        case CommentAction.remove:
          gone = true;
        case CommentAction.create:
      }
    }
    if (!gone) out.add(t);
  }
  for (final c in changes) {
    final a = c.anchor;
    if (c.action != CommentAction.create ||
        a == null ||
        out.any((t) => commentDone(t, c))) {
      continue;
    }
    out.add(
      BookThread(
        BookComment((author: me, date: c.when, text: c.text), quote: a.quote),
        const [],
        resolved: false,
        para: a.para,
        offset: a.offset,
      ),
    );
  }
  return out;
}
