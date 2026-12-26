// O pacote que o telefone manda ao computador (D-132): o que mudou em cada
// documento, sempre com a base de onde partiu, e a resposta. Tudo o que chega
// se confere aqui, antes de tocar no livro.
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/paragraphs.dart';

import 'server.dart' show cleanName;

/// O corpo de um pacote. Um capítulo de 100 páginas tem uns 300 KB.
const maxPacketBytes = 32 << 20;
const maxPacketItems = 2000;

typedef PlanChange = ({String id, NodePlan base, NodePlan now});
typedef NewDraft = ({String id, String title, List<Para> paras});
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
  });

  /// Sorteado pelo telefone: o mesmo pacote de novo recebe a mesma resposta.
  final String id;
  final List<NewDraft> drafts;
  final List<TextChange> texts;
  final List<PlanChange> plans;

  bool get isEmpty => drafts.isEmpty && texts.isEmpty && plans.isEmpty;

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
  };

  /// Lança [FormatException] se algo não vale: um pacote torto não se aplica
  /// pela metade.
  static ChangePacket fromJson(Object? j) {
    const bad = FormatException('pacote');
    if (j
        case {
          'pacote': final String id,
          'rascunhos': final List<Object?> drafts,
          'textos': final List<Object?> texts,
          'planos': final List<Object?> plans,
        }
        when isDocId(id) &&
            drafts.length + texts.length + plans.length <= maxPacketItems) {
      return ChangePacket(
        id,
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
                paras: [
                  for (final p in paras)
                    switch (Para.fromJson(p)) {
                      final x when !x.locked => x,
                      _ => throw bad,
                    },
                ],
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
      );
    }
    throw bad;
  }
}

const maxTitle = 120;

/// O que não entrou, para o telefone mostrar.
typedef PacketAnswer = List<Conflict>;

Map<String, Object?> answerToJson(PacketAnswer a) => {
  'avisos': [for (final c in a) c.toJson()],
};

PacketAnswer? answerFromJson(Map<String, Object?> j) => switch (j['avisos']) {
  final List<Object?> l => [for (final c in l) ?Conflict.fromJson(c)],
  _ => null,
};
