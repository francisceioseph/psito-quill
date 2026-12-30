// O que se escreveu no telefone e o computador ainda não tem (D-132, D-133).
//
//   <pasta particular>/escrito/<livro>.json
//
// Por livro, dois pacotes: o enviado, congelado até a cópia nova chegar, e o
// de agora, que parte dele. A cópia do livro nunca muda: a tela mostra o que
// está aqui por cima dela. Cada gravação é atômica, para uma queda não levar
// o que se escreveu.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/odf_text.dart' show textWordCount;
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_book/review.dart';
import 'package:psito_quill_sync/packet.dart';

class _BookPending {
  ChangePacket? sent;
  ChangePacket now = _nothing;

  /// O que o computador não pôde juntar, até a pessoa dispensar.
  List<Conflict> lost = const [];

  bool get isEmpty => sent == null && now.isEmpty && lost.isEmpty;
}

const _nothing = ChangePacket('agora');

String _newId(String prefix) {
  final r = Random.secure();
  return prefix +
      [
        for (var i = 0; i < 8; i++)
          r.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ].join();
}

/// Onde está o que se escreveu num documento.
enum DocState {
  /// Só no telefone.
  here,

  /// Foi mandado, e a cópia nova ainda não voltou.
  going,

  /// O computador já o tem.
  there,
}

final _wordsOf = Expando<int>();

/// As palavras de [paras], pela conta do computador. Um parágrafo não muda: o
/// dele se conta uma vez.
int wordsIn(Iterable<Para> paras) =>
    paras.fold(0, (n, p) => n + (_wordsOf[p] ??= textWordCount(p.text)));

class Pending extends ChangeNotifier {
  Pending(String root) : _dir = '$root/escrito';
  final String _dir;
  final _books = <String, _BookPending>{};

  /// O disco não aceitou a última gravação: a tela avisa.
  bool failed = false;

  _BookPending _of(String folder) => _books[folder] ??= _read(folder);

  // -------------------------------------------------------------- o plano --

  /// O plano que vale agora, com [node] da cópia por baixo.
  NodePlan planOf(String folder, BookNode node) {
    final b = _of(folder);
    return _plan(b.now, node.id)?.now ??
        _plan(b.sent, node.id)?.now ??
        NodePlan.of(node);
  }

  static PlanChange? _plan(ChangePacket? p, String id) =>
      p?.plans.where((x) => x.id == id).firstOrNull;

  /// Guarda o plano [now]; [before] é o que a tela mostrava antes de a pessoa
  /// começar.
  void putPlan(String folder, String id, NodePlan before, NodePlan now) {
    final b = _of(folder);
    final base = _plan(b.now, id)?.base ?? before;
    _replace(
      folder,
      plans: [
        for (final p in b.now.plans)
          if (p.id != id) p,
        if (!now.sameAs(base)) (id: id, base: base, now: now),
      ],
    );
  }

  // -------------------------------------------------------- os rascunhos --

  /// Os rascunhos nascidos aqui, que a cópia ainda não tem.
  List<NewDraft> draftsOf(String folder) {
    final b = _of(folder);
    return [...?b.sent?.drafts, ...b.now.drafts];
  }

  String addDraft(String folder, String title) {
    final id = _newId('d');
    _replace(
      folder,
      drafts: [
        ..._of(folder).now.drafts,
        (id: id, title: title, paras: [Para('Text body', const [])]),
      ],
    );
    return id;
  }

  // --------------------------------------------- os capítulos (D-147) --

  /// O livro [book] da cópia com os capítulos e os títulos daqui. O mesmo
  /// objeto, se não há nada.
  Book over(String folder, Book book) {
    final b = _of(folder);
    final packets = [?b.sent, b.now];
    if (packets.every((p) => p.chapters.isEmpty && p.titles.isEmpty)) {
      return book;
    }
    final out = Book.fromJson(
      jsonDecode(jsonEncode(book.toJson())) as Map<String, Object?>,
    );
    for (final p in packets) {
      for (final c in p.chapters) {
        if (out.findAny(c.id) != null) continue;
        final node = BookNode(
          id: c.id,
          kind: BookNodeKind.chapter,
          title: c.title,
        );
        final at = out.find(c.after);
        at == null
            ? out.nodes.add(node)
            : at.$2.insert(at.$2.indexOf(at.$1) + 1, node);
      }
      for (final t in p.titles) {
        out.findAny(t.id)?.title = t.now;
      }
    }
    return out;
  }

  /// Um capítulo novo depois do [after]. Com [source], é o fim dele.
  String addChapter(
    String folder,
    String title, {
    required String after,
    String? source,
    required List<Para> paras,
  }) {
    final id = _newId('c'), now = _of(folder).now;
    // O de onde ele sai ainda não foi: os travados vêm de mais atrás.
    final mother = now.chapters.where((c) => c.id == source).firstOrNull;
    _replace(
      folder,
      chapters: [
        ...now.chapters,
        (
          id: id,
          title: title,
          after: after,
          source: mother == null ? source : mother.source,
          paras: paras,
        ),
      ],
    );
    return id;
  }

  /// De que documento é o resto que o capítulo [id] traz, se ele ainda não
  /// está na cópia.
  String? sourceOf(String folder, String id) {
    final b = _of(folder);
    for (final p in [b.now, ?b.sent]) {
      for (final c in p.chapters) {
        if (c.id == id) return c.source;
      }
    }
    return null;
  }

  /// Troca o título de [id], que a tela mostra como [before].
  void putTitle(String folder, String id, String before, String title) {
    final now = _of(folder).now;
    if (now.chapters.any((c) => c.id == id)) {
      return _replace(
        folder,
        chapters: [
          for (final c in now.chapters)
            c.id == id
                ? (
                    id: id,
                    title: title,
                    after: c.after,
                    source: c.source,
                    paras: c.paras,
                  )
                : c,
        ],
      );
    }
    final base =
        now.titles.where((t) => t.id == id).firstOrNull?.base ?? before;
    _replace(
      folder,
      titles: [
        for (final t in now.titles)
          if (t.id != id) t,
        if (title != base) (id: id, base: base, now: title),
      ],
    );
  }

  // ----------------------------------------------------------- as notas --

  /// As notas nascidas aqui, que a cópia ainda não tem.
  List<NewNote> notesOf(String folder) {
    final b = _of(folder);
    return [...?b.sent?.notes, ...b.now.notes];
  }

  /// Uma ideia guardada (D-140): um rascunho ou, com [kind], uma nota.
  String addIdea(
    String folder,
    String title,
    List<Para> paras, {
    NoteKind? kind,
  }) {
    final id = _newId(kind == null ? 'd' : 'n'), now = _of(folder).now;
    if (kind == null) {
      _replace(
        folder,
        drafts: [...now.drafts, (id: id, title: title, paras: paras)],
      );
    } else {
      _replace(
        folder,
        notes: [...now.notes, (id: id, name: title, kind: kind, paras: paras)],
      );
    }
    return id;
  }

  // ------------------------------------------------------------- o texto --

  /// Quantas palavras o documento [id] ganhou aqui desde a cópia (D-141).
  int grewOf(String folder, String id) {
    final b = _of(folder);
    var n = 0;
    for (final p in [?b.sent, b.now]) {
      for (final t in p.texts) {
        if (t.id == id) n += wordsIn(t.edit.paras) - wordsIn(t.edit.base);
      }
      for (final c in p.chapters) {
        if (c.id == id) n += wordsIn(c.paras);
      }
    }
    return n;
  }

  /// O texto de [id] como está agora, e de onde ele partiu; null: vale o da
  /// cópia.
  TextEdit? textOf(String folder, String id) {
    final b = _of(folder);
    TextEdit same(List<Para> paras) => TextEdit(paras, [
      for (final (i, p) in paras.indexed) (origin: i, para: p),
    ]);
    List<Para>? born(ChangePacket? p) =>
        p?.drafts.where((d) => d.id == id).firstOrNull?.paras ??
        p?.notes.where((n) => n.id == id).firstOrNull?.paras ??
        p?.chapters.where((c) => c.id == id).firstOrNull?.paras;
    TextEdit? text(ChangePacket? p) =>
        p?.texts.where((t) => t.id == id).firstOrNull?.edit;
    if (text(b.now) case final t?) return t;
    if (born(b.now) case final p?) return same(p);
    if (text(b.sent) case final t?) return same(t.paras);
    if (born(b.sent) case final p?) return same(p);
    return null;
  }

  void putText(String folder, String id, TextEdit edit) {
    final now = _of(folder).now;
    // Um rascunho ou uma nota que ainda não foi é o próprio texto.
    if (now.notes.any((n) => n.id == id)) {
      return _replace(
        folder,
        notes: [
          for (final n in now.notes)
            n.id == id
                ? (id: id, name: n.name, kind: n.kind, paras: edit.paras)
                : n,
        ],
      );
    }
    if (now.chapters.any((c) => c.id == id)) {
      return _replace(
        folder,
        chapters: [
          for (final c in now.chapters)
            c.id == id
                ? (
                    id: id,
                    title: c.title,
                    after: c.after,
                    source: c.source,
                    paras: edit.paras,
                  )
                : c,
        ],
      );
    }
    if (now.drafts.any((d) => d.id == id)) {
      return _replace(
        folder,
        drafts: [
          for (final d in now.drafts)
            d.id == id ? (id: id, title: d.title, paras: edit.paras) : d,
        ],
      );
    }
    _replace(
      folder,
      texts: [
        for (final t in now.texts)
          if (t.id != id) t,
        if (!edit.isEmpty) (id: id, edit: edit),
      ],
    );
  }

  /// Há texto de [id] que ainda não foi: dá para desistir dele.
  bool canDiscard(String folder, String id) {
    final now = _of(folder).now;
    return now.texts.any((t) => t.id == id) ||
        now.drafts.any((d) => d.id == id) ||
        // O resto de um dividido não: o texto dele só está aqui.
        now.chapters.any((c) => c.id == id && c.source == null) ||
        now.notes.any((n) => n.id == id);
  }

  void discard(String folder, String id) {
    final now = _of(folder).now;
    _replace(
      folder,
      texts: [
        for (final t in now.texts)
          if (t.id != id) t,
      ],
      drafts: [
        for (final d in now.drafts)
          if (d.id != id) d,
      ],
      chapters: [
        for (final c in now.chapters)
          if (c.id != id || c.source != null) c,
      ],
      notes: [
        for (final n in now.notes)
          if (n.id != id) n,
      ],
    );
  }

  // ----------------------------------------------------- os comentários --

  /// As conversas [threads] da cópia, com o que se fez aqui por cima (D-142).
  /// As respostas daqui vêm sem autor: quem assina é o computador.
  List<BookThread> commentsOver(
    String folder,
    String doc,
    List<BookThread> threads,
  ) {
    final mine = commentsIn(folder, doc);
    return mine.isEmpty ? threads : withChanges(threads, mine, '');
  }

  /// O que se fez nos comentários de [doc] e o computador ainda não tem.
  List<CommentChange> commentsIn(String folder, String doc) {
    final b = _of(folder);
    return [
      for (final p in [?b.sent, b.now])
        for (final c in p.comments)
          if (c.doc == doc) c,
    ];
  }

  /// Faz [action] na conversa [t] (a da cópia) do documento [doc].
  void putComment(
    String folder,
    String doc,
    BookThread t,
    CommentAction action, {
    String text = '',
    DateTime? at,
  }) {
    final b = _of(folder), when = at ?? DateTime.now();
    final reply = action == CommentAction.reply;
    CommentChange change(int late) => (
      id: _newId('k'),
      doc: doc,
      at: t.origin,
      action: action,
      text: text.trim(),
      // Duas iguais no mesmo segundo seriam a mesma.
      when: commentDate(when.add(Duration(seconds: late)).toIso8601String()),
      anchor: null,
    );
    var c = change(0);
    // Resolver e reabrir antes de ir se anulam, e do que se editou vale a última.
    // Apagar leva o que se fez nele aqui.
    bool replaced(CommentAction was) => switch (action) {
      CommentAction.resolve || CommentAction.reopen =>
        was == CommentAction.resolve || was == CommentAction.reopen,
      CommentAction.edit => was == CommentAction.edit,
      CommentAction.remove => true,
      _ => false,
    };
    final rest = [
      for (final x in b.now.comments)
        if (x.doc != doc || x.at != t.origin || !replaced(x.action)) x,
    ];
    BookThread over(Iterable<CommentChange> now) =>
        withChanges(
          [t],
          [
            for (final x in [...?b.sent?.comments, ...now])
              if (x.doc == doc) x,
          ],
          '',
        ).firstOrNull ??
        t;
    final there = over(rest);
    for (var i = 1; reply && commentDone(there, c); i++) {
      c = change(i);
    }
    _replace(
      folder,
      comments: [...rest, if (reply || !commentDone(there, c)) c],
    );
  }

  /// Um comentário novo em [anchor], no documento [doc].
  void addComment(
    String folder,
    String doc,
    CommentAnchor anchor,
    String text, {
    DateTime? at,
  }) {
    final now = _of(folder).now.comments;
    var when = at ?? DateTime.now();
    String said() => commentDate(when.toIso8601String());
    while (now.any((c) => c.when == said())) {
      when = when.add(const Duration(seconds: 1));
    }
    _replace(
      folder,
      comments: [
        ...now,
        (
          id: _newId('k'),
          doc: doc,
          at: (author: '', date: said(), text: text.trim()),
          action: CommentAction.create,
          text: text.trim(),
          when: said(),
          anchor: anchor,
        ),
      ],
    );
  }

  /// Muda o texto de um comentário daqui que ainda não foi.
  void rewriteComment(String folder, String id, String text) => _replace(
    folder,
    comments: [
      for (final c in _of(folder).now.comments)
        c.id == id
            ? (
                id: id,
                doc: c.doc,
                at: (
                  author: c.at.author,
                  date: c.at.date,
                  text: c.action == CommentAction.create
                      ? text.trim()
                      : c.at.text,
                ),
                action: c.action,
                text: text.trim(),
                when: c.when,
                anchor: c.anchor,
              )
            : c,
    ],
  );

  /// O id da resposta ou do comentário daqui, se ainda não foi; vazio se está a
  /// caminho.
  String replyId(String folder, String doc, String when, String text) =>
      _of(folder).now.comments
          .where((c) => c.doc == doc && c.when == when && c.text == text)
          .firstOrNull
          ?.id ??
      '';

  void dropComment(String folder, String id) => _replace(
    folder,
    comments: [
      for (final c in _of(folder).now.comments)
        if (c.id != id) c,
    ],
  );

  // ----------------------------------------------- as sugestões (D-161) --

  /// O que se decidiu das sugestões de [doc], pela chave de cada uma.
  Map<ReviewKey, ReviewChange> verdictsOf(String folder, String doc) {
    final b = _of(folder);
    return {
      for (final p in [?b.sent, b.now])
        for (final r in p.reviews)
          if (r.doc == doc) r.at: r,
    };
  }

  /// Decide as sugestões [keys]; com [text], ele entra no lugar.
  void putVerdict(
    String folder,
    String doc,
    Iterable<ReviewKey> keys,
    Verdict verdict, {
    String text = '',
  }) {
    final all = keys.toSet();
    _replace(
      folder,
      reviews: [
        for (final r in _of(folder).now.reviews)
          if (r.doc != doc || !all.contains(r.at)) r,
        for (final k in all)
          (id: _newId('r'), doc: doc, at: k, verdict: verdict, text: text),
      ],
    );
  }

  /// O que se decidiu até agora e ainda não foi, para o desfazer voltar a ele.
  ({List<ReviewChange> reviews, List<CommentChange> comments}) decidedNow(
    String folder,
  ) {
    final now = _of(folder).now;
    return (reviews: now.reviews, comments: now.comments);
  }

  /// Volta ao que estava em [was]. false: já foi para o computador.
  bool undoTo(
    String folder,
    ({List<ReviewChange> reviews, List<CommentChange> comments}) was,
    ({List<ReviewChange> reviews, List<CommentChange> comments}) then,
  ) {
    final now = _of(folder).now;
    if (!identical(now.reviews, then.reviews) ||
        !identical(now.comments, then.comments)) {
      return false;
    }
    _replace(folder, reviews: was.reviews, comments: was.comments);
    return true;
  }

  // ------------------------------------------------------------- a troca --

  bool hasUnsent(String folder) {
    final b = _of(folder);
    return b.sent != null || !b.now.isEmpty;
  }

  /// Há algo novo, ainda fora de um pacote.
  bool hasFresh(String folder) => !_of(folder).now.isEmpty;

  /// O mesmo, sem contar os comentários e as sugestões: eles não têm base.
  bool hasFreshText(String folder) =>
      !_of(folder).now.copyWith(comments: const [], reviews: const []).isEmpty;

  DocState stateOf(String folder, String id) {
    bool has(ChangePacket? p) =>
        p != null &&
        (p.texts.any((x) => x.id == id) ||
            p.drafts.any((x) => x.id == id) ||
            p.chapters.any((x) => x.id == id) ||
            p.titles.any((x) => x.id == id) ||
            p.notes.any((x) => x.id == id) ||
            p.comments.any((x) => x.doc == id) ||
            p.reviews.any((x) => x.doc == id) ||
            p.plans.any((x) => x.id == id));
    final b = _of(folder);
    return has(b.now)
        ? DocState.here
        : has(b.sent)
        ? DocState.going
        : DocState.there;
  }

  /// O pacote a mandar: o que ficou de antes ou, com [fresh], o de agora, que
  /// se congela. null: nada. Um computador que não sabe de [notes] as recebe
  /// como rascunhos: cair caladas, nunca. Um que não sabe de [comments] não os
  /// recebe, e eles esperam aqui; o mesmo com a [review] (D-161): as sugestões e
  /// os comentários novos, editados e apagados.
  ChangePacket? toSend(
    String folder, {
    bool fresh = true,
    bool notes = true,
    bool comments = true,
    bool review = true,
  }) {
    final b = _of(folder);
    final sent = b.sent, now = b.now;
    var next = sent, rest = now;
    if (sent == null && fresh && !now.isEmpty) {
      next = now.copyWith(id: _newId('p'));
      rest = _nothing;
    }
    if (next != null && !comments && next.comments.isNotEmpty) {
      rest = rest.copyWith(comments: [...next.comments, ...rest.comments]);
      next = next.copyWith(comments: const []);
      if (next.isEmpty) next = null;
    }
    if (next != null && !review) {
      final held = [
        for (final c in next.comments)
          if (c.action.isNew) c,
      ];
      if (held.isNotEmpty || next.reviews.isNotEmpty) {
        rest = rest.copyWith(
          comments: [...held, ...rest.comments],
          reviews: [...next.reviews, ...rest.reviews],
        );
        next = next.copyWith(
          comments: [
            for (final c in next.comments)
              if (!c.action.isNew) c,
          ],
          reviews: const [],
        );
        if (next.isEmpty) next = null;
      }
    }
    if (next != null && !notes && next.notes.isNotEmpty) {
      next = next.copyWith(
        drafts: [
          ...next.drafts,
          for (final n in next.notes) (id: n.id, title: n.name, paras: n.paras),
        ],
        notes: const [],
      );
    }
    if (identical(next, sent)) return sent;
    b
      ..sent = next
      ..now = rest;
    // Sem ficar gravado, mandá-lo podia aplicá-lo duas vezes com outro id.
    if (!_write(folder)) {
      b
        ..sent = sent
        ..now = now;
      throw const FileSystemException('escrito');
    }
    return next;
  }

  /// O computador juntou o pacote enviado e a cópia nova já está aqui.
  void settle(String folder, List<Conflict> lost) {
    final b = _of(folder)..sent = null;
    b.lost = [...lost, ...b.lost];
    _save(folder);
  }

  List<Conflict> lostOf(String folder) => _of(folder).lost;
  void dismissLost(String folder) {
    _of(folder).lost = const [];
    _save(folder);
  }

  /// A pessoa tirou o livro do telefone.
  void drop(String folder) {
    _books[folder] = _BookPending();
    _save(folder);
    _books.remove(folder);
  }

  // ------------------------------------------------------------- o disco --

  void _replace(
    String folder, {
    List<NewDraft>? drafts,
    List<TextChange>? texts,
    List<PlanChange>? plans,
    List<NewNote>? notes,
    List<CommentChange>? comments,
    List<ReviewChange>? reviews,
    List<NewChapter>? chapters,
    List<TitleChange>? titles,
  }) {
    final b = _of(folder);
    b.now = b.now.copyWith(
      drafts: drafts,
      texts: texts,
      plans: plans,
      notes: notes,
      comments: comments,
      reviews: reviews,
      chapters: chapters,
      titles: titles,
    );
    _save(folder);
  }

  void _save(String folder) {
    _write(folder);
    notifyListeners();
  }

  File _file(String folder) => File('$_dir/$folder.json');

  bool _write(String folder) {
    final b = _of(folder), file = _file(folder);
    try {
      if (b.isEmpty) {
        if (file.existsSync()) file.deleteSync();
      } else {
        file.parent.createSync(recursive: true);
        final tmp = File('$_dir/.$folder.tmp');
        tmp.writeAsStringSync(
          jsonEncode({
            'versao': 1,
            'enviado': b.sent?.toJson(),
            'agora': b.now.toJson(),
            ...answerToJson(b.lost),
          }),
          flush: true,
        );
        tmp.renameSync(file.path);
      }
      failed = false;
    } on FileSystemException {
      failed = true;
    }
    return !failed;
  }

  _BookPending _read(String folder) {
    final b = _BookPending(), file = _file(folder);
    if (!file.existsSync()) return b;
    try {
      final j = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      final sent = j['enviado'];
      return b
        ..sent = sent == null ? null : ChangePacket.fromJson(sent)
        ..now = ChangePacket.fromJson(j['agora'])
        ..lost = answerFromJson(j) ?? const [];
    } on Object catch (e) {
      if (e is! FormatException && e is! TypeError) rethrow;
      // Ilegível: fica de lado, e não se escreve por cima.
      file.renameSync('${file.path}.ilegivel-${_newId('')}');
      return _BookPending();
    }
  }
}
