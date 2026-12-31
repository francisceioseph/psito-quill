// O que a IA propõe para o livro (D-165): a forma de uma proposta e do arquivo
// onde elas esperam, pura. O telefone mostra as mesmas (D-166); quem as aplica é
// só o computador.
import 'dart:convert';
import 'dart:io';

import 'book.dart';
import 'structure_plan.dart';

const proposalsFileName = 'propostas.json';

/// As do livro da pasta [dir], na ordem em que chegaram. Lança
/// [FileSystemException] ou [FormatException].
List<Proposal> readProposals(String dir) {
  final f = File('$dir/$proposalsFileName');
  if (!f.existsSync()) return [];
  return switch (jsonDecode(f.readAsStringSync())) {
    {'propostas': final List<Object?> list} => [
      for (final j in list) ?Proposal.fromJson(j),
    ],
    _ => [],
  };
}

enum ProposalState {
  waiting('esperando'),
  accepted('aceita'),
  refused('recusada'),
  withdrawn('retirada'),

  /// Aceita, e depois desfeita.
  undone('desfeita');

  const ProposalState(this.key);
  final String key;
}

/// O que se propõe. A forma no arquivo é a mesma dos argumentos da ferramenta.
sealed class ProposalBody {
  const ProposalBody();
  String get kind;
  Map<String, Object?> toJson();

  /// null: não se entende.
  static ProposalBody? fromJson(Object? kind, Object? j) {
    if (j is! Map<String, Object?>) return null;
    try {
      return switch (kind) {
        StructureProposal.name => StructureProposal(j['passos']! as List),
        BeatsProposal.name => BeatsProposal(j['capitulo']! as String, [
          ...(j['batidas']! as List).cast<String>(),
        ], replaces: (j['no_lugar_de'] as List?)?.cast<String>().toList()),
        NoteProposal.name => NoteProposal(
          note: j['nota'] as String?,
          title: j['nome'] as String? ?? '',
          type: NoteKind.parse(j['tipo'] as String?),
          aliases: [...?(j['apelidos'] as List?)?.cast<String>()],
          text: j['texto'] as String? ?? '',
        ),
        _ => null,
      };
    } on TypeError {
      return null;
    } on PlanRefused {
      return null;
    }
  }
}

class StructureProposal extends ProposalBody {
  /// Lança [PlanRefused].
  StructureProposal(this.raw) : steps = PlanStep.parse(raw);
  static const name = 'estrutura';
  final List<Object?> raw;
  final List<PlanStep> steps;
  @override
  String get kind => name;
  @override
  Map<String, Object?> toJson() => {'passos': raw};
}

class BeatsProposal extends ProposalBody {
  const BeatsProposal(this.chapter, this.beats, {this.replaces});
  static const name = 'batidas';
  final String chapter;
  final List<String> beats;

  /// As que havia quando se propôs, se estas entram no lugar delas; null: entram
  /// no fim.
  final List<String>? replaces;
  @override
  String get kind => name;
  @override
  Map<String, Object?> toJson() => {
    'capitulo': chapter,
    'batidas': beats,
    'no_lugar_de': ?replaces,
  };

  /// Como a lista fica; null: a de lá mudou desde a proposta. Uma igual a uma
  /// de antes continua a mesma, com a marca de feita.
  List<Beat>? over(List<Beat> now) {
    final old = replaces;
    if (old == null) return [...now, for (final b in beats) Beat(b)];
    if (old.length != now.length ||
        [for (final (i, b) in now.indexed) b.text == old[i]].contains(false)) {
      return null;
    }
    final left = [...now];
    return [
      for (final b in beats)
        switch (left.indexWhere((o) => o.text == b)) {
          -1 => Beat(b),
          final i => left.removeAt(i),
        },
    ];
  }
}

class NoteProposal extends ProposalBody {
  const NoteProposal({
    this.note,
    this.title = '',
    this.type = NoteKind.character,
    this.aliases = const [],
    this.text = '',
  });
  static const name = 'nota';

  /// O id da ficha a completar; null: uma nova.
  final String? note;
  final String title, text;
  final NoteKind type;
  final List<String> aliases;
  @override
  String get kind => name;
  @override
  Map<String, Object?> toJson() => {
    'nota': ?note,
    'nome': title,
    'tipo': type.key,
    'apelidos': aliases,
    'texto': text,
  };
}

class Proposal {
  Proposal({
    required this.id,
    required this.kind,
    required this.program,
    required this.at,
    required this.why,
    required this.body,
    this.state = ProposalState.waiting,
  });
  final String id, kind, program, why;
  final DateTime at;
  ProposalState state;

  /// null: já teve resposta, e o Quill reabriu.
  final ProposalBody? body;

  Map<String, Object?> toJson() => {
    'id': id,
    'tipo': kind,
    'programa': program,
    'data': at.toIso8601String(),
    'motivo': why,
    'estado': state.key,
    if (state == ProposalState.waiting) 'proposta': body?.toJson(),
  };

  static Proposal? fromJson(Object? j) {
    if (j case {
      'id': final String id,
      'tipo': final String kind,
      'data': final String at,
      'estado': final String state,
    }) {
      final when = DateTime.tryParse(at);
      final is_ = ProposalState.values.where((s) => s.key == state).firstOrNull;
      final body = ProposalBody.fromJson(kind, j['proposta']);
      if (when == null ||
          is_ == null ||
          (is_ == ProposalState.waiting && body == null)) {
        return null;
      }
      return Proposal(
        id: id,
        kind: kind,
        program: j['programa'] is String ? j['programa']! as String : '',
        at: when,
        why: j['motivo'] is String ? j['motivo']! as String : '',
        body: body,
        state: is_,
      );
    }
    return null;
  }
}
