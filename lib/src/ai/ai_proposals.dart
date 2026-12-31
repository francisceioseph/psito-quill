// O que a IA propõe para o livro, e não para o texto de um capítulo (D-165): uma
// reorganização, as batidas de um capítulo, uma ficha. Nada muda até a pessoa
// aceitar, no Quill. A caixa fica no `propostas.json` do livro, para uma
// proposta não se perder ao fechar; das que já têm resposta, só o estado.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:psito_quill_book/proposals.dart';
import 'package:psito_quill_sync/packet.dart'
    show ProposalAnswer, ProposalOutcome;

import '../book/book_controller.dart' show BookController, BookException;
import '../book/fodt_writer.dart';
import '../book/snapshots.dart';
import '../diagnostics/diagnostic_log.dart';
import '../document/chapter_swap.dart';
import '../document/structure_apply.dart';
import '../document/workspace.dart';

export 'package:psito_quill_book/proposals.dart';

/// Por que uma proposta não entrou. O [title] é o capítulo de que se fala.
typedef ProposalFailure = ({ApplyProblem problem, String title});

typedef _Undo = ({bool Function() possible, Future<bool> Function() run});

class AiProposals extends ChangeNotifier {
  AiProposals(this.workspace, this.before)
    : _desk = ChapterSwap(workspace, before, mark: 'ia', quiet: Duration.zero),
      _calm = ChapterSwap(workspace, before, mark: 'ia') {
    _book = workspace.book..addListener(_onBook);
  }

  final Workspace workspace;

  /// O nome do instantâneo do que havia antes.
  final String Function() before;
  final ChapterSwap _desk;

  /// Quem espera a pausa da digitação: a pessoa aceitou pelo telefone (D-166).
  final ChapterSwap _calm;
  late final BookController _book;

  static const maxWaiting = 20, _maxSettled = 50;

  String? _dir;
  final _all = <Proposal>[];
  final _undo = <String, _Undo>{};
  bool _disposed = false;

  void _onBook() {
    if (_dir != workspace.book.dir) {
      _load();
      if (!_disposed) notifyListeners();
    }
  }

  /// As do livro aberto, a mais nova primeiro.
  List<Proposal> get all {
    if (_dir != workspace.book.dir) _load();
    return List.unmodifiable(_all.reversed);
  }

  int get waiting => all.where((p) => p.state == ProposalState.waiting).length;

  void _load() {
    _all.clear();
    _undo.clear();
    final dir = _dir = workspace.book.dir;
    if (dir == null) return;
    try {
      _all.addAll(readProposals(dir));
    } on Exception catch (e, st) {
      diagnostics?.error(e, st);
    }
  }

  /// Lança [FileSystemException].
  void _save() {
    final settled = [
      for (final p in _all)
        if (p.state != ProposalState.waiting) p,
    ];
    if (settled.length > _maxSettled) {
      settled.take(settled.length - _maxSettled).forEach(_all.remove);
    }
    File('$_dir/$proposalsFileName.novo')
      ..writeAsStringSync(
        jsonEncode({
          'versao': 1,
          'propostas': [for (final p in _all) p.toJson()],
        }),
        flush: true,
      )
      ..renameSync('$_dir/$proposalsFileName');
  }

  /// Lança [FileSystemException], e aí ela não entrou.
  Proposal add(String program, String why, ProposalBody body) {
    all; // a do livro de agora
    final now = DateTime.now();
    final p = Proposal(
      id: 'p${now.microsecondsSinceEpoch.toRadixString(36)}',
      kind: body.kind,
      program: program,
      at: now,
      why: why,
      body: body,
    );
    _all.add(p);
    try {
      _save();
    } on FileSystemException {
      _all.remove(p);
      rethrow;
    }
    notifyListeners();
    return p;
  }

  void _settle(Proposal p, ProposalState s) {
    p.state = s;
    try {
      if (_dir == workspace.book.dir && _all.contains(p)) _save();
    } on FileSystemException catch (e, st) {
      // O livro já mudou; a resposta fica na memória.
      diagnostics?.error(e, st);
    }
    if (!_disposed) notifyListeners();
  }

  void refuse(Proposal p) => _settle(p, ProposalState.refused);
  void withdraw(Proposal p) => _settle(p, ProposalState.withdrawn);

  /// null: entrou inteira. Senão, nada mudou.
  /// [away]: a pessoa está no telefone. Nada pergunta no computador, e quem
  /// escreve nele não é interrompido.
  Future<ProposalFailure?> accept(Proposal p, {bool away = false}) async {
    if (p.state != ProposalState.waiting || _dir != workspace.book.dir) {
      return (problem: ApplyProblem.stale, title: '');
    }
    try {
      if (away) {
        await _calm.rest();
        // Esperando, a pessoa pode ter decidido aqui ou trocado de livro.
        if (p.state != ProposalState.waiting || _dir != workspace.book.dir) {
          return (problem: ApplyProblem.stale, title: '');
        }
      }
      final undo = switch (p.body!) {
        final StructureProposal b => await _structure(b, away: away),
        final BeatsProposal b => _beats(b),
        final NoteProposal b => await _note(b),
      };
      // As que não dão mais para desfazer não ficam na memória.
      _undo
        ..removeWhere((_, u) => !u.possible())
        ..[p.id] = undo;
      _settle(p, ProposalState.accepted);
      return null;
    } on ApplyFailed catch (e) {
      return (problem: e.problem, title: e.title);
    } on NotNow {
      return (problem: ApplyProblem.busy, title: '');
    } on FileSystemException {
      return (problem: ApplyProblem.failed, title: '');
    } on BookException {
      return (problem: ApplyProblem.failed, title: '');
    }
  }

  /// A resposta que veio do telefone (D-166). Repetida, não muda nada; null:
  /// agora não dá.
  Future<ProposalAnswer?> answer(String dir, String id, bool yes) async {
    if (workspace.book.dir != dir) {
      return (outcome: ProposalOutcome.closed, title: '');
    }
    final p = all.where((p) => p.id == id).firstOrNull;
    const done = (outcome: ProposalOutcome.done, title: '');
    if (p == null || p.state != ProposalState.waiting) return done;
    if (!yes) {
      refuse(p);
      return done;
    }
    final no = await accept(p, away: true);
    if (no == null || p.state != ProposalState.waiting) return done;
    return switch (no.problem) {
      ApplyProblem.busy || ApplyProblem.cancelled => null,
      ApplyProblem.stale => (outcome: ProposalOutcome.stale, title: no.title),
      ApplyProblem.tracked => (
        outcome: ProposalOutcome.tracked,
        title: no.title,
      ),
      ApplyProblem.failed => (outcome: ProposalOutcome.failed, title: no.title),
    };
  }

  /// Dá para voltar atrás: nada do que ela mudou foi mexido depois.
  bool canUndo(Proposal p) =>
      p.state == ProposalState.accepted && (_undo[p.id]?.possible() ?? false);

  Future<bool> undo(Proposal p) async {
    if (!canUndo(p) || !await _undo[p.id]!.run()) return false;
    _undo.remove(p.id);
    _settle(p, ProposalState.undone);
    return true;
  }

  Future<_Undo> _structure(StructureProposal b, {required bool away}) async {
    final undo = await StructureApply(workspace)
        .run(b.steps, before: before(), calm: away ? _calm : null);
    return (possible: () => undo.possible, run: undo.run);
  }

  _Undo _beats(BeatsProposal b) {
    final node = workspace.book.book?.find(b.chapter)?.$1;
    final next = node == null || node.isPart ? null : b.over(node.beats);
    if (next == null) throw const ApplyFailed(ApplyProblem.stale);
    // As mesmas, com a marca de antes: o "feita" é da pessoa.
    final old = [...node!.beats];
    if (!workspace.book.setBeats(b.chapter, next)) {
      throw const ApplyFailed(ApplyProblem.failed);
    }
    final ids = [for (final n in next) '${n.id} ${n.text}'];
    bool same() {
      final now = workspace.book.book?.find(b.chapter)?.$1.beats;
      return now != null &&
          now.length == ids.length &&
          [for (final (i, n) in now.indexed) '${n.id} ${n.text}' == ids[i]]
              .every((s) => s);
    }

    return (
      possible: same,
      run: () async => workspace.book.setBeats(b.chapter, old),
    );
  }

  Future<_Undo> _note(NoteProposal b) async {
    final books = workspace.book, dir = books.dir!;
    if (workspace.doc.busy != null) throw const NotNow();
    if (b.note == null) {
      final note = await books.createNote(
        b.title,
        b.type,
        aliases: b.aliases,
        text: b.text,
      );
      final path = '$dir/${note.file}';
      final was = File(path).statSync();
      return (
        possible: () =>
            books.noteById(note.id) != null && _untouched(path, was),
        run: () => workspace.removeNote(note.id),
      );
    }
    final note = books.noteById(b.note!);
    if (note == null) throw const ApplyFailed(ApplyProblem.stale);
    final path = '$dir/${note.file}', aliases = [...note.aliases];
    final more = [
      ...aliases,
      for (final a in b.aliases)
        if (!aliases.contains(a)) a,
    ];
    if (b.text.trim().isEmpty) {
      books.setNoteAliases(note.id, more);
      return (
        possible: () => '${books.noteById(note.id)?.aliases}' == '$more',
        run: () async {
          books.setNoteAliases(note.id, aliases);
          return true;
        },
      );
    }
    await _desk.ready(path);
    final add = _desk.beside(path), whole = _desk.beside(path);
    final was = File(path).statSync();
    try {
      if (!await books.convertFodtTo(
        markdownToFodt(b.text, link: books.linkOf),
        add,
      )) {
        throw const ApplyFailed(ApplyProblem.failed);
      }
      await StructureApply(workspace).join(path, add, whole, note.name);
      final now = File(path).statSync();
      if (now.size != was.size || now.modified != was.modified) {
        throw const NotNow();
      }
      _desk.forget(path);
      await _desk.swap(dir, note.id, path, whole);
    } finally {
      ChapterSwap.delete(add);
      ChapterSwap.delete(whole);
    }
    books.setNoteAliases(note.id, more);
    final copy = listSnapshots(dir, note.id).firstOrNull;
    final left = File(path).statSync();
    return (
      possible: () => copy != null && _untouched(path, left),
      run: () async {
        final back = _desk.beside(path);
        try {
          File(snapshotPath(dir, note.id, copy!)).copySync(back);
          await _desk.swap(dir, note.id, path, back);
          books.setNoteAliases(note.id, aliases);
          return true;
        } on NotNow {
          return false;
        } on FileSystemException {
          return false;
        } finally {
          ChapterSwap.delete(back);
        }
      },
    );
  }

  bool _untouched(String path, FileStat was) {
    final tab = workspace.tabOf(path);
    if (tab != null && workspace.doc.tabModified(tab)) return false;
    final now = File(path).statSync();
    return now.type != FileSystemEntityType.notFound &&
        now.size == was.size &&
        now.modified == was.modified;
  }

  @override
  void dispose() {
    _disposed = true;
    _book.removeListener(_onBook);
    super.dispose();
  }
}
