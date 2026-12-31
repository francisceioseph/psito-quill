// O pacote que o telefone manda ao computador (D-132): o que mudou em cada
// documento, sempre com a base de onde partiu, e a resposta. Tudo o que chega
// se confere aqui, antes de tocar no livro.
import 'package:psito_quill_book/book.dart' show NoteKind;
import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_book/review.dart';

import 'server.dart' show cleanName;

/// O corpo de um pacote. Um capítulo de 100 páginas tem uns 300 KB.
const maxPacketBytes = 32 << 20;
const maxPacketItems = 2000;

typedef PlanChange = ({String id, NodePlan base, NodePlan now});
typedef NewDraft = ({String id, String title, List<Para> paras});

/// Uma nota nascida no telefone (D-140). Só vai a um computador que sabe das
/// `notas` (`abilities`): um mais velho a deixaria cair calado.
typedef NewNote = ({String id, String name, NoteKind kind, List<Para> paras});

/// De onde se contam as palavras de hoje (D-141): o dia ("2026-12-26") e as
/// de cada capítulo no começo dele.
typedef DayWords = ({String day, Map<String, int> base});

/// Um capítulo nascido no telefone (D-147), depois do [after] (vazio: no fim).
/// Com [source], é o resto de um capítulo dividido: só aí [paras] pode ter
/// travados, que se copiam de lá.
typedef NewChapter = ({
  String id,
  String title,
  String after,
  String? source,
  List<Para> paras,
});

/// Um título mudado no telefone, e o que ele era.
typedef TitleChange = ({String id, String base, String now});
typedef TextChange = ({String id, TextEdit edit});

final _id = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

/// Um id que veio da rede vira nome de pasta (`versoes/<id>`).
bool isDocId(String id) => _id.hasMatch(id);

class ChangePacket {
  const ChangePacket(
    this.id, {
    this.drafts = const [],
    this.texts = const [],
    this.plans = const [],
    this.notes = const [],
    this.comments = const [],
    this.reviews = const [],
    this.chapters = const [],
    this.titles = const [],
  });

  /// Sorteado pelo telefone: o mesmo pacote de novo recebe a mesma resposta.
  final String id;
  final List<NewDraft> drafts;
  final List<TextChange> texts;
  final List<PlanChange> plans;
  final List<NewNote> notes;
  final List<CommentChange> comments;

  /// As sugestões decididas (D-161). Elas e os [CommentAction.isNew] só vão a
  /// um computador que sabe da `revisao`.
  final List<ReviewChange> reviews;
  final List<NewChapter> chapters;
  final List<TitleChange> titles;

  /// Só um computador que sabe da `edicao` (D-147) o aplica: um mais velho o
  /// recusaria, ou deixaria cair um pedaço calado.
  bool get needsEditing =>
      chapters.isNotEmpty ||
      titles.isNotEmpty ||
      texts.any((t) => t.edit.needsFormats) ||
      [
        for (final d in drafts) ...d.paras,
        for (final n in notes) ...n.paras,
      ].any(
        (p) =>
            (p.align ?? ParaAlign.style) != ParaAlign.style ||
            p.runs.any((r) => r.underline || r.strike),
      );

  bool get isEmpty =>
      drafts.isEmpty &&
      texts.isEmpty &&
      plans.isEmpty &&
      notes.isEmpty &&
      comments.isEmpty &&
      reviews.isEmpty &&
      chapters.isEmpty &&
      titles.isEmpty;

  ChangePacket copyWith({
    String? id,
    List<NewDraft>? drafts,
    List<TextChange>? texts,
    List<PlanChange>? plans,
    List<NewNote>? notes,
    List<CommentChange>? comments,
    List<ReviewChange>? reviews,
    List<NewChapter>? chapters,
    List<TitleChange>? titles,
  }) => ChangePacket(
    id ?? this.id,
    drafts: drafts ?? this.drafts,
    texts: texts ?? this.texts,
    plans: plans ?? this.plans,
    notes: notes ?? this.notes,
    comments: comments ?? this.comments,
    reviews: reviews ?? this.reviews,
    chapters: chapters ?? this.chapters,
    titles: titles ?? this.titles,
  );

  Map<String, Object?> toJson() => {
    'pacote': id,
    'rascunhos': [
      for (final d in drafts)
        {
          'id': d.id,
          'titulo': d.title,
          'texto': [for (final p in d.paras) p.toJson()],
        },
    ],
    'textos': [
      for (final t in texts) {'id': t.id, ...t.edit.toJson()},
    ],
    'planos': [
      for (final p in plans)
        {'id': p.id, 'base': p.base.toJson(), 'agora': p.now.toJson()},
    ],
    if (notes.isNotEmpty)
      'notas': [
        for (final n in notes)
          {
            'id': n.id,
            'titulo': n.name,
            'tipo': n.kind.key,
            'texto': [for (final p in n.paras) p.toJson()],
          },
      ],
    if (chapters.isNotEmpty)
      'capitulos': [
        for (final c in chapters)
          {
            'id': c.id,
            'titulo': c.title,
            'depois': c.after,
            'de': ?c.source,
            'texto': [for (final p in c.paras) p.toJson()],
          },
      ],
    if (titles.isNotEmpty)
      'titulos': [
        for (final t in titles) {'id': t.id, 'base': t.base, 'agora': t.now},
      ],
    if (comments.isNotEmpty)
      'comentarios': [
        for (final c in comments)
          {
            'id': c.id,
            'doc': c.doc,
            'autor': c.at.author,
            'data': c.at.date,
            'texto': c.at.text,
            'acao': c.action.key,
            'resposta': c.text,
            'em': c.when,
            if (c.anchor case final a?)
              'lugar': {
                'para': a.para,
                'texto': a.text,
                'trecho': a.quote,
                'em': a.offset,
              },
          },
      ],
    if (reviews.isNotEmpty)
      'revisoes': [
        for (final r in reviews)
          {
            'id': r.id,
            'doc': r.doc,
            'tipo': r.at.kind,
            'autor': r.at.author,
            'data': r.at.date,
            'sai': r.at.was,
            'entra': r.at.now,
            'vez': r.at.nth,
            'iguais': r.at.of,
            'decisao': r.verdict.key,
            'texto': r.text,
          },
      ],
  };

  /// Lança [FormatException] se algo não vale: um pacote torto não se aplica
  /// pela metade.
  static ChangePacket fromJson(Object? j) {
    const bad = FormatException('pacote');
    List<Para> parasOf(List<Object?> raw, {bool locked = false}) => [
      for (final p in raw)
        switch (Para.fromJson(p)) {
          final x when !x.locked || locked => x,
          _ => throw bad,
        },
    ];
    if (j
        case {
          'pacote': final String id,
          'rascunhos': final List<Object?> drafts,
          'textos': final List<Object?> texts,
          'planos': final List<Object?> plans,
        }
        when isDocId(id) &&
            drafts.length + texts.length + plans.length <= maxPacketItems) {
      final notes = (j as Map)['notas'] ?? const <Object?>[];
      if (notes is! List<Object?> || notes.length > maxPacketItems) throw bad;
      final comments = j['comentarios'] ?? const <Object?>[];
      if (comments is! List<Object?> || comments.length > maxPacketItems) {
        throw bad;
      }
      final reviews = j['revisoes'] ?? const <Object?>[];
      if (reviews is! List<Object?> || reviews.length > maxPacketItems) {
        throw bad;
      }
      final chapters = j['capitulos'] ?? const <Object?>[];
      final titles = j['titulos'] ?? const <Object?>[];
      if (chapters is! List<Object?> ||
          titles is! List<Object?> ||
          chapters.length + titles.length > maxPacketItems) {
        throw bad;
      }
      return ChangePacket(
        id,
        chapters: [
          for (final c in chapters)
            if (c
                case {
                  'id': final String id,
                  'titulo': final String title,
                  'depois': final String after,
                  'texto': final List<Object?> paras,
                }
                when isDocId(id) &&
                    (after.isEmpty || isDocId(after)) &&
                    (c['de'] == null ||
                        c['de'] is String && isDocId(c['de']! as String)))
              (
                id: id,
                title: cleanName(title, max: maxTitle),
                after: after,
                source: c['de'] as String?,
                paras: parasOf(paras, locked: c['de'] != null),
              )
            else
              throw bad,
        ],
        titles: [
          for (final t in titles)
            if (t
                case {
                  'id': final String id,
                  'base': final String base,
                  'agora': final String now,
                }
                when isDocId(id) && cleanName(now, max: maxTitle).isNotEmpty)
              (id: id, base: base, now: cleanName(now, max: maxTitle))
            else
              throw bad,
        ],
        drafts: [
          for (final d in drafts)
            if (d
                case {
                  'id': final String id,
                  'titulo': final String title,
                  'texto': final List<Object?> paras,
                }
                when isDocId(id))
              (
                id: id,
                title: cleanName(title, max: maxTitle),
                paras: parasOf(paras),
              )
            else
              throw bad,
        ],
        texts: [
          for (final t in texts)
            if (t case {'id': final String id} when isDocId(id))
              (id: id, edit: TextEdit.fromJson(t))
            else
              throw bad,
        ],
        plans: [
          for (final p in plans)
            if (p
                case {
                  'id': final String id,
                  'base': final Object base,
                  'agora': final Object now,
                }
                when isDocId(id))
              (
                id: id,
                base: NodePlan.fromJson(base),
                now: NodePlan.fromJson(now),
              )
            else
              throw bad,
        ],
        notes: [
          for (final n in notes)
            if (n
                case {
                  'id': final String id,
                  'titulo': final String name,
                  'tipo': final String kind,
                  'texto': final List<Object?> paras,
                }
                when isDocId(id))
              (
                id: id,
                name: cleanName(name, max: maxTitle),
                kind: NoteKind.parse(kind),
                paras: parasOf(paras),
              )
            else
              throw bad,
        ],
        comments: [for (final c in comments) _comment(c) ?? (throw bad)],
        reviews: [for (final r in reviews) _review(r) ?? (throw bad)],
      );
    }
    throw bad;
  }
}

final _when = RegExp(r'^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d$');

CommentChange? _comment(Object? j) {
  if (j case {
    'id': final String id,
    'doc': final String doc,
    'autor': final String author,
    'data': final String date,
    'texto': final String text,
    'acao': final String action,
    'resposta': final String reply,
    'em': final String time,
  }) {
    final kind = CommentAction.values.where((a) => a.key == action).firstOrNull;
    final words = cleanText(reply).trim();
    if (kind == null ||
        !isDocId(id) ||
        !isDocId(doc) ||
        !_when.hasMatch(time) ||
        (words.isEmpty &&
            const {
              CommentAction.reply,
              CommentAction.create,
              CommentAction.edit,
            }.contains(kind))) {
      return null;
    }
    CommentAnchor? anchor;
    if (kind == CommentAction.create) {
      if ((j as Map)['lugar']
          case {
            'para': final int para,
            'texto': final String text,
            'trecho': final String quote,
            'em': final int offset,
          }
          when para >= 0 && offset >= 0) {
        anchor = (para: para, text: text, quote: quote, offset: offset);
      } else {
        return null;
      }
    }
    return (
      id: id,
      doc: doc,
      at: (author: author, date: date, text: text),
      action: kind,
      text: words,
      when: time,
      anchor: anchor,
    );
  }
  return null;
}

ReviewChange? _review(Object? j) {
  if (j
      case {
        'id': final String id,
        'doc': final String doc,
        'tipo': final String kind,
        'autor': final String author,
        'data': final String date,
        'sai': final String was,
        'entra': final String now,
        'vez': final int nth,
        'iguais': final int of,
        'decisao': final String how,
        'texto': final String raw,
      }
      when isDocId(id) && isDocId(doc) && nth >= 1 && nth <= of) {
    final verdict = Verdict.values.where((v) => v.key == how).firstOrNull;
    final text = cleanText(raw);
    // O texto de uma sugestão não abre um parágrafo.
    if (verdict == null ||
        (verdict == Verdict.edit) != text.trim().isNotEmpty ||
        text.contains('\n')) {
      return null;
    }
    return (
      id: id,
      doc: doc,
      at: (
        kind: kind,
        author: author,
        date: date,
        was: was,
        now: now,
        nth: nth,
        of: of,
      ),
      verdict: verdict,
      text: text,
    );
  }
  return null;
}

/// Uma versão guardada de um documento (D-142): o arquivo, só o nome.
typedef DocVersion = ({String file, DateTime at, String name, int words});

const maxTitle = 120;

/// O que o computador fez da resposta a uma proposta da IA (D-166).
enum ProposalOutcome {
  /// Entrou no livro, foi recusada ou já tinha resposta: não espera mais.
  done('feita'),

  /// O livro não está aberto no Quill: a resposta espera no telefone.
  closed('fechado'),

  /// Nada mudou: o livro já é outro, há alterações por aceitar no capítulo, ou
  /// o texto não sairia inteiro. A proposta continua à espera.
  stale('mudou'),
  tracked('revisao'),
  failed('falhou');

  const ProposalOutcome(this.key);
  final String key;
}

/// O [title] é o capítulo de que se fala, se há um.
typedef ProposalAnswer = ({ProposalOutcome outcome, String title});

/// O que não entrou, para o telefone mostrar.
typedef PacketAnswer = List<Conflict>;

Map<String, Object?> answerToJson(PacketAnswer a) => {
  'avisos': [for (final c in a) c.toJson()],
};

PacketAnswer? answerFromJson(Map<String, Object?> j) => switch (j['avisos']) {
  final List<Object?> l => [for (final c in l) ?Conflict.fromJson(c)],
  _ => null,
};
