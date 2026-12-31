// As propostas da IA para o livro, no telefone (D-166): as que o computador
// trouxe, e o que a pessoa respondeu e ele ainda não aplicou.
//
//   <pasta particular>/propostas/<livro>.json
//
// Ficam fora do pacote do que se escreveu (`pending.dart`): uma resposta pode
// esperar o livro abrir no computador, e o texto não espera por ela.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:psito_quill_book/proposals.dart';
import 'package:psito_quill_sync/packet.dart';

class _BookProposals {
  List<Proposal> list = const [];

  /// Pelo id: aceita ou recusada, à espera de ir.
  final answers = <String, bool>{};

  /// O que o computador disse da última resposta que não entrou.
  final said = <String, ProposalAnswer>{};

  bool get isEmpty => list.isEmpty && answers.isEmpty;
}

class Proposals extends ChangeNotifier {
  Proposals(String root) : _dir = '$root/propostas';
  final String _dir;
  final _books = <String, _BookProposals>{};

  /// A pessoa respondeu: a resposta pode ir.
  VoidCallback? onAnswered;

  _BookProposals _of(String folder) => _books[folder] ??= _read(folder);

  /// Da mais nova à mais velha.
  List<Proposal> of(String folder) => _of(folder).list;
  bool? answerOf(String folder, String id) => _of(folder).answers[id];
  ProposalAnswer? saidOf(String folder, String id) => _of(folder).said[id];
  Map<String, bool> answersOf(String folder) => {..._of(folder).answers};
  bool hasAnswers(String folder) => _of(folder).answers.isNotEmpty;

  /// Aceita ou recusa; null: ainda não sei. Só vale até o computador responder.
  void answer(String folder, String id, bool? yes) {
    final b = _of(folder);
    if (!b.list.any((p) => p.id == id)) return;
    b.said.remove(id);
    yes == null ? b.answers.remove(id) : b.answers[id] = yes;
    _save(folder);
    notifyListeners();
    if (yes != null) onAnswered?.call();
  }

  /// O que o computador fez da resposta [yes]. Se a pessoa mudou de ideia
  /// enquanto ela ia, a proposta que ainda espera fica com a de agora.
  void settle(String folder, String id, bool yes, ProposalAnswer a) {
    final b = _of(folder);
    switch (a.outcome) {
      case ProposalOutcome.done:
        b
          ..list = [
            for (final p in b.list)
              if (p.id != id) p,
          ]
          ..answers.remove(id)
          ..said.remove(id);
      case ProposalOutcome.closed:
        if (b.answers.containsKey(id)) b.said[id] = a;
      case _:
        if (b.answers[id] == yes) b.answers.remove(id);
        b.said[id] = a;
    }
    _save(folder);
    notifyListeners();
  }

  /// As que o computador tem agora.
  void keep(String folder, List<Proposal> list) {
    final b = _of(folder);
    String mark(List<Proposal> l) =>
        jsonEncode([for (final p in l) p.toJson()]);
    if (mark(b.list) == mark(list)) return;
    final ids = {for (final p in list) p.id};
    b
      ..list = list
      ..answers.removeWhere((id, _) => !ids.contains(id))
      ..said.removeWhere((id, _) => !ids.contains(id));
    _save(folder);
    notifyListeners();
  }

  /// A pessoa tirou o livro do telefone.
  void drop(String folder) {
    _books[folder] = _BookProposals();
    _save(folder);
    _books.remove(folder);
  }

  File _file(String folder) => File('$_dir/$folder.json');

  void _save(String folder) {
    final b = _of(folder), file = _file(folder);
    try {
      if (b.isEmpty) {
        if (file.existsSync()) file.deleteSync();
        return;
      }
      file.parent.createSync(recursive: true);
      File('$_dir/.$folder.tmp')
        ..writeAsStringSync(
          jsonEncode({
            'versao': 1,
            'propostas': [for (final p in b.list) p.toJson()],
            'respostas': b.answers,
            'avisos': {
              for (final MapEntry(key: id, value: a) in b.said.entries)
                id: [a.outcome.key, a.title],
            },
          }),
          flush: true,
        )
        ..renameSync(file.path);
    } on FileSystemException {
      // Fica na memória; o computador ainda tem a proposta.
    }
  }

  _BookProposals _read(String folder) {
    final b = _BookProposals(), file = _file(folder);
    try {
      if (!file.existsSync()) return b;
      if (jsonDecode(file.readAsStringSync()) case {
        'propostas': final List<Object?> list,
        'respostas': final Map<String, Object?> answers,
        'avisos': final Map<String, Object?> said,
      }) {
        b.list = [
          for (final j in list)
            if (Proposal.fromJson(j) case final p? when p.body != null) p,
        ];
        for (final MapEntry(key: id, value: yes) in answers.entries) {
          if (yes is bool) b.answers[id] = yes;
        }
        for (final MapEntry(key: id, value: a) in said.entries) {
          if (a case [final String key, final String title]) {
            for (final o in ProposalOutcome.values) {
              if (o.key == key) b.said[id] = (outcome: o, title: title);
            }
          }
        }
      }
    } on FileSystemException {
      return b;
    } on FormatException {
      return b;
    }
    return b;
  }
}
