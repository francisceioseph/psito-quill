// Aplica um plano de reorganização que a pessoa aceitou (D-165). Unidade de
// Trabalho: os textos novos saem do motor em arquivos ao lado, cada um
// conferido; só então as abas fecham, os arquivos trocam e o `livro.json` grava,
// de uma vez. Se algo falha, o livro fica como estava. Nada se apaga: o que muda
// de texto ganha um instantâneo, e o que sai do livro vai para a lixeira.
import 'dart:io';
import 'dart:isolate';

import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/paragraphs.dart';

import '../book/book.dart';
import '../book/book_io.dart';
import '../book/docx_import.dart' show KitConverter;
import '../book/structure_plan.dart';
import '../diagnostics/diagnostic_log.dart';
import '../files/lo_lock.dart';
import '../kit/lok/quill_macros.dart';
import 'chapter_swap.dart' show ChapterSwap;
import 'paragraph_ops.dart';
import 'workspace.dart';

enum ApplyProblem {
  /// O Quill está ocupado, ou o arquivo está aberto em outro programa.
  busy,

  /// A pessoa cancelou ao salvar uma aba.
  cancelled,

  /// O livro mudou, e um passo não vale mais.
  stale,

  /// Há alterações por aceitar num capítulo que se parte ou se junta.
  tracked,

  /// O motor não devolveu o texto inteiro, ou o disco recusou.
  failed,
}

class ApplyFailed implements Exception {
  const ApplyFailed(this.problem, {this.title = '', this.step = 0});
  final ApplyProblem problem;

  /// O capítulo de que se fala.
  final String title;
  final int step;
}

typedef _Stat = ({int size, DateTime at});

_Stat _statOf(String path) {
  final s = File(path).statSync();
  return (size: s.size, at: s.modified);
}

/// Volta atrás enquanto ninguém mexeu na árvore nem nos textos trocados.
class StructureUndo {
  StructureUndo._(this._workspace, this._dir, this._was);
  final Workspace _workspace;
  final String _dir;

  /// O livro de antes.
  final Book _was;
  late final List<TreeLine> _left;
  late final Set<String> _drafts;

  /// (o capítulo, a cópia de antes), (de onde, para onde) e os criados. Os
  /// arquivos se acham pelo id: eles seguem o título.
  final _changed = <(String, String)>[];
  final _moved = <(String, String)>[];
  final _created = <String>[];
  final _touched = <String>{};
  final _stats = <String, _Stat>{};
  Map<String, int>? _base;

  String _pathOf(String id) =>
      _workspace.book.pathOf(_workspace.book.book!.findAny(id)!)!;

  bool get possible {
    final book = _workspace.book.book;
    if (book == null || _workspace.book.dir != _dir) return false;
    final now = treeLines(book);
    if (now.length != _left.length) return false;
    for (final (i, l) in now.indexed) {
      if (l != _left[i]) return false;
    }
    if (book.drafts.length != _drafts.length ||
        !book.drafts.every((d) => _drafts.contains(d.id))) {
      return false;
    }
    try {
      for (final MapEntry(key: id, value: s) in _stats.entries) {
        final path = _pathOf(id);
        final tab = _workspace.tabOf(path);
        if (!File(path).existsSync() ||
            _statOf(path) != s ||
            (tab != null && _workspace.doc.tabModified(tab))) {
          return false;
        }
      }
    } on FileSystemException {
      return false;
    }
    return true;
  }

  /// false: não deu, e nada mudou.
  Future<bool> run() async {
    final w = _workspace;
    // Logo depois de aceitar, o capítulo da tela ainda está reabrindo.
    for (var i = 0; w.doc.busy != null && i < 50; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    if (w.doc.busy != null || !possible) return false;
    return w.doc.whileWorking(() async {
      final created = _created.map(_pathOf).toList();
      final changed = [for (final (id, copy) in _changed) (_pathOf(id), copy)];
      for (final path in created) {
        final tab = w.tabOf(path);
        if (tab != null) await w.doc.closeTab(tab);
      }
      final moves = [
        for (final (path, _) in changed) (from: path, to: path),
        for (final (from, to) in _moved)
          if (to.startsWith('$_dir/$draftsDir/')) (from: to, to: from),
      ];
      final ok = await w.reloadAll(moves, () async {
        final files = _Files();
        try {
          for (final (path, copy) in changed) {
            files.replace(path, copy, keep: true);
          }
          for (final (from, to) in _moved) {
            files.move(to, from);
          }
          for (final path in created) {
            files.trash(_dir, path);
          }
          if (!w.book.replaceTree(_back(w.book.book!), base: _base)) {
            files.undo();
            return false;
          }
          files.done();
          return true;
        } on FileSystemException {
          files.undo();
          return false;
        }
      });
      if (ok) await w.structureChanged();
      return ok;
    });
  }

  /// A árvore de antes, com o que se fez nos capítulos desde então (as batidas
  /// marcadas, o status): só o que o plano mexeu volta inteiro.
  Book _back(Book now) {
    BookNode back(BookNode old) {
      final here = now.findAny(old.id);
      return _copy(
        here == null || _touched.contains(old.id) ? old : here,
        [for (final c in old.children) back(c)],
        title: old.title,
        file: here == null || _isMoved(old) ? old.file : here.file,
      );
    }

    return Book(
      title: now.title,
      author: now.author,
      goals: now.goals,
      nodes: [for (final n in _was.nodes) back(n)],
      drafts: [for (final n in _was.drafts) back(n)],
      references: now.references,
      notes: now.notes,
    );
  }

  bool _isMoved(BookNode n) => _moved.any((m) => m.$1 == '$_dir/${n.file}');

  static BookNode _copy(
    BookNode n,
    List<BookNode> children, {
    required String title,
    required String? file,
  }) => BookNode(
    id: n.id,
    kind: n.kind,
    title: title,
    file: file,
    status: n.status,
    label: n.label,
    synopsis: n.synopsis,
    words: n.words,
    wordsStamp: n.wordsStamp,
    scenes: n.scenes,
    comments: n.comments,
    pinned: n.pinned,
    beats: n.beats,
    children: children,
  );
}

/// Mexe em arquivos sabendo voltar.
class _Files {
  final _undo = <void Function()>[];
  final _spare = <String>[];

  void move(String from, String to) {
    if (File(to).existsSync()) throw const FileSystemException('já existe');
    Directory(File(to).parent.path).createSync(recursive: true);
    File(from).renameSync(to);
    _undo.add(() => File(to).renameSync(from));
  }

  /// [by] toma o lugar de [path]. Com [keep], [by] fica onde está.
  void replace(String path, String by, {bool keep = false}) {
    final slash = path.lastIndexOf('/') + 1;
    final spare = '${path.substring(0, slash)}.antes-${path.substring(slash)}';
    File(path).copySync(spare);
    _spare.add(spare);
    _undo.add(() => File(spare).renameSync(path));
    if (keep) {
      final tmp = '$path.volta';
      File(by).copySync(tmp);
      File(tmp).renameSync(path);
    } else {
      File(by).renameSync(path);
    }
  }

  String trash(String dir, String path) {
    final to = '$dir/${moveToTrash(dir, path.substring(dir.length + 1))!}';
    _undo.add(() => File(to).renameSync(path));
    return to;
  }

  void undo() {
    for (final u in _undo.reversed) {
      try {
        u();
      } on FileSystemException catch (e, st) {
        diagnostics?.error(e, st);
      }
    }
    done();
  }

  void done() => _spare.forEach(ChapterSwap.delete);
}

class StructureApply {
  StructureApply(this.workspace);
  final Workspace workspace;

  KitConverter get _convert => KitConverter(workspace.doc.kit);

  /// Faz o que [steps] pedem. O [before] é o nome do instantâneo de cada
  /// capítulo cujo texto muda. Lança [ApplyFailed], e aí nada mudou. Com
  /// [calm], ninguém pediu isto aqui: as abas se salvam sem perguntar, a tela
  /// não pisca, e pode vir um [NotNow].
  Future<StructureUndo> run(
    List<PlanStep> steps, {
    required String before,
    ChapterSwap? calm,
  }) async {
    final books = workspace.book, dir = books.dir, now = books.book;
    if (now == null || dir == null || workspace.doc.busy != null) {
      throw const ApplyFailed(ApplyProblem.busy);
    }
    final ids = <String>[];
    final Planned plan;
    try {
      plan = planBook(
        now,
        steps,
        newId: (b) {
          var id = newNodeId(b);
          while (ids.contains(id)) {
            id = newNodeId(b);
          }
          ids.add(id);
          return id;
        },
      );
    } on PlanRefused catch (e) {
      throw ApplyFailed(ApplyProblem.stale, step: e.step);
    }
    final undo = StructureUndo._(workspace, dir, cloneBook(now));
    // Os capítulos de antes cujo texto, ou cujo lugar, este plano muda.
    final rewritten = <BookNode>{}, gone = <BookNode>{}, demoted = <BookNode>{};
    // Um capítulo que nasce neste mesmo plano não está no livro de antes.
    List<BookNode> old(String id) => [if (now.find(id) case (final n, _)) n];
    for (final w in plan.work) {
      switch (w) {
        case CreateWork():
          break;
        case SplitWork(:final id):
          rewritten.addAll(old(id));
        case MergeWork(:final id, gone: final out):
          rewritten.addAll(old(id));
          gone.addAll(old(out));
        case DraftWork(:final id):
          demoted.addAll(old(id));
      }
    }
    rewritten.removeAll(gone);
    final touched = {...rewritten, ...gone, ...demoted};
    for (final n in touched) {
      final path = books.pathOf(n);
      if (path == null ||
          !File(path).existsSync() ||
          (workspace.tabOf(path) == null &&
              workspace.locks.inspect(path) is LockedBy)) {
        throw ApplyFailed(ApplyProblem.busy, title: n.title);
      }
    }
    final paths = {for (final n in touched) n.id: books.pathOf(n)!};
    if (calm != null) {
      for (final path in paths.values) {
        await calm.ready(path);
      }
    } else if (!await workspace.settleTabs(paths.values.toList())) {
      throw const ApplyFailed(ApplyProblem.cancelled);
    }
    Future<StructureUndo> work() => workspace.doc.whileWorking(() async {
      final temps = <String>[];
      final text = <String, String>{};
      final stats = {for (final p in paths.values) p: _statOf(p)};
      var serial = 0;
      String temp() {
        final t = '$dir/$chaptersDir/.plano-${serial++}.odt';
        temps.add(t);
        return t;
      }

      String of(String id) => text[id] ?? paths[id]!;
      String name(String id) =>
          now.findAny(id)?.title ?? plan.book.findAny(id)?.title ?? '';
      try {
        for (final w in plan.work) {
          switch (w) {
            case CreateWork(:final id):
              final to = temp();
              if (!await books.convertNewIn(dir, now, to)) {
                throw ApplyFailed(ApplyProblem.failed, title: name(id));
              }
              text[id] = to;
            case SplitWork(:final id, :final fresh, :final step):
              final head = temp(), rest = temp();
              await _split(of(id), head, rest, step, name(id));
              text[id] = head;
              text[fresh] = rest;
            case MergeWork(:final id, gone: final out):
              final to = temp();
              await join(of(id), of(out), to, name(id));
              text[id] = to;
              text.remove(out);
            case DraftWork():
              break;
          }
        }
        // O texto de antes fica nas versões de cada um.
        for (final n in {...rewritten, ...gone}) {
          final s = await workspace.takeSnapshot(
            n,
            name: before,
            fromFile: true,
          );
          if (s == null) {
            throw ApplyFailed(ApplyProblem.failed, title: n.title);
          }
          if (rewritten.contains(n)) {
            undo._changed.add((n.id, workspace.snapshotFile(n, s)!));
          }
        }
        for (final n in gone) {
          final tab = workspace.tabOf(paths[n.id]!);
          if (tab != null) await workspace.doc.closeTab(tab);
        }
        final drafts = <String, String>{};
        for (final n in demoted) {
          drafts[n.id] = newLooseFile(
            dir,
            draftsDir,
            n.title,
            taken: drafts.values.toSet(),
          );
        }
        final ok = await workspace.reloadAll(
          [
            for (final n in rewritten) (from: paths[n.id]!, to: paths[n.id]!),
            for (final n in demoted)
              (from: paths[n.id]!, to: '$dir/${drafts[n.id]}'),
          ],
          () async =>
              _commit(steps, ids, dir, text, paths, stats, drafts, undo),
          hold: calm != null,
        );
        if (!ok) throw const ApplyFailed(ApplyProblem.failed);
        undo._touched.addAll([for (final n in touched) n.id]);
        await workspace.structureChanged();
        final book = books.book!;
        undo
          .._left = treeLines(book)
          .._drafts = {for (final d in book.drafts) d.id};
        for (final id in [
          for (final (id, _) in undo._changed) id,
          ...undo._created,
        ]) {
          undo._stats[id] = _statOf(undo._pathOf(id));
        }
        return undo;
      } on FileSystemException {
        throw const ApplyFailed(ApplyProblem.failed);
      } finally {
        temps.forEach(ChapterSwap.delete);
      }
    });
    return calm == null ? work() : workspace.doc.quietly(work);
  }

  /// Tudo de uma vez, sem esperar nada no meio.
  bool _commit(
    List<PlanStep> steps,
    List<String> ids,
    String dir,
    Map<String, String> text,
    Map<String, String> paths,
    Map<String, _Stat> stats,
    Map<String, String> drafts,
    StructureUndo undo,
  ) {
    final books = workspace.book;
    final files = _Files();
    try {
      // Alguém gravou um deles, ou mexeu no livro, enquanto o motor trabalhava.
      if (books.dir != dir ||
          stats.entries.any((e) => _statOf(e.key) != e.value)) {
        return false;
      }
      var i = 0;
      final now = books.book!;
      final planned = planBook(now, steps, newId: (_) => ids[i++]);
      final book = planned.book;
      final base = {...?books.goalLog?.base};
      undo._base = books.goalLog == null ? null : {...base};
      for (final w in planned.work) {
        switch (w) {
          case CreateWork(:final id):
            base[id] = 0;
          case MergeWork(:final id, :final gone):
            // As palavras que entram não foram escritas hoje.
            final a = base[id], b = base[gone];
            if (a != null) {
              base[id] = a + (b ?? now.find(gone)?.$1.words ?? 0);
            }
          case SplitWork() || DraftWork():
            break;
        }
      }
      for (final MapEntry(key: id, value: tmp) in text.entries) {
        final node = book.findAny(id)!;
        if (paths[id] case final path?) {
          files.replace(path, tmp);
        } else {
          final file = newChapterFile(dir, node.title);
          files.move(tmp, '$dir/$file');
          node.file = file;
          undo._created.add(id);
        }
        node.wordsStamp = 0;
      }
      for (final MapEntry(key: id, value: file) in drafts.entries) {
        files.move(paths[id]!, '$dir/$file');
        undo._moved.add((paths[id]!, '$dir/$file'));
        book.findAny(id)!.file = file;
      }
      for (final MapEntry(key: id, value: path) in paths.entries) {
        if (book.findAny(id) == null) {
          undo._moved.add((path, files.trash(dir, path)));
        }
      }
      if (!books.replaceTree(book, base: books.goalLog == null ? null : base)) {
        files.undo();
        return false;
      }
      files.done();
      return true;
    } on PlanRefused {
      files.undo();
      return false;
    } on FileSystemException {
      files.undo();
      return false;
    }
  }

  // -------------------------------------------------- os textos, no motor --

  static Future<_Text?> _read(String path) => Isolate.run(() {
    final read = readApart(path);
    return read == null
        ? null
        : (
            doc: read.text,
            talks: [
              for (final t in read.threads)
                '${t.root.key} ${t.root.quote} ${t.resolved} '
                    '${[for (final r in t.replies) r.key]}',
            ],
          );
  });

  /// O motor aplica a [macro] em [from]; [ok] confere o que saiu contra o
  /// [before]. Um arquivo que não nasceu deste motor muda só de ser regravado:
  /// aí se compara com ele regravado.
  Future<_Text> _run(
    String from,
    String to,
    String macro,
    _Text before,
    String title,
    bool Function(_Text before, _Text got) ok,
  ) async {
    Never failed() => throw ApplyFailed(ApplyProblem.failed, title: title);
    if (!await _convert.convertWith(
      from,
      to,
      'odt',
      command: macro,
      args: '',
    )) {
      failed();
    }
    final got = await _read(to);
    if (got == null) failed();
    if (ok(before, got)) return got;
    final plain = '$to.igual.odt';
    try {
      if (!await _convert.convert(from, plain, 'odt')) failed();
      final same = await _read(plain);
      if (same == null || !ok(same, got)) failed();
    } finally {
      ChapterSwap.delete(plain);
    }
    return got;
  }

  Future<_Text> _whole(String path, String title) async {
    final t = await _read(path);
    if (t == null) throw ApplyFailed(ApplyProblem.failed, title: title);
    if (t.doc.tracked) throw ApplyFailed(ApplyProblem.tracked, title: title);
    return t;
  }

  Future<void> _split(
    String from,
    String head,
    String rest,
    PlanStep step,
    String title,
  ) async {
    final before = await _whole(from, title);
    final paras = before.doc.paras, at = step.paragraph - 1;
    if (!opensWith(paras, step)) {
      throw ApplyFailed(ApplyProblem.stale, title: title);
    }
    Future<_Text> cut(String to, int a, int b, {required bool fresh}) {
      final merge = TextMerge([
        for (var i = a; i < b; i++)
          (kind: ParaOpKind.delete, at: i, para: null),
      ], conflict: false);
      return _run(
        from,
        to,
        quillMacro('AplicarParagrafos', [
          MacroOps(paragraphOps(merge.ops, paras)),
        ]),
        before,
        title,
        (was, got) => cameOut(merge, was.doc, got.doc, newDoc: fresh),
      );
    }

    final a = await cut(head, at, paras.length, fresh: false);
    final b = await cut(rest, 0, at, fresh: true);
    // Um comentário que atravessa o corte se perderia.
    if (!sameList([...a.talks, ...b.talks], before.talks)) {
      throw ApplyFailed(ApplyProblem.failed, title: title);
    }
  }

  /// O parágrafo do corte está lá, com texto dos dois lados.
  static bool opensWith(List<Para> paras, PlanStep step) {
    final at = step.paragraph - 1;
    if (at < 1 || at >= paras.length) return false;
    final opening = planLine(step.opening.replaceAll('*', ''));
    return planLine(paras[at].text.replaceAll('*', '')).startsWith(opening) &&
        paras.take(at).any((p) => p.text.trim().isNotEmpty);
  }

  /// O texto de [next] no fim do de [into], em [to]. Lança [ApplyFailed].
  Future<void> join(String into, String next, String to, String title) async {
    final a = await _whole(into, title), b = await _whole(next, title);
    try {
      return await _join(into, next, to, title, a, b);
    } on ApplyFailed {
      // O que entra também pode mudar só de ser regravado.
      final plain = '$to.igual-b.odt';
      try {
        if (!await _convert.convert(next, plain, 'odt')) rethrow;
        await _join(into, next, to, title, a, await _whole(plain, title));
      } finally {
        ChapterSwap.delete(plain);
      }
    }
  }

  Future<void> _join(
    String into,
    String next,
    String to,
    String title,
    _Text a,
    _Text b,
  ) async {
    bool ends(_Text was, _Text got) =>
        sameList(
          _noBreakAt(was.doc.paras.length, got.doc.signatures),
          _noBreakAt(was.doc.paras.length, [
            ...was.doc.signatures,
            ...b.doc.signatures,
          ]),
        ) &&
        sameList(got.doc.paras, [...was.doc.paras, ...b.doc.paras]) &&
        sameList(got.talks, [...was.talks, ...b.talks]);

    // O começo e o fim do que entra se estragam: vai entre vazios, que saem.
    final longer = '$to.vazios.odt';
    try {
      if (!await _convert.convertWith(
        next,
        longer,
        'odt',
        command: quillMacro('PorVazios'),
        args: '',
      )) {
        throw ApplyFailed(ApplyProblem.failed, title: title);
      }
      await _run(
        into,
        to,
        quillMacro('JuntarArquivo', [MacroText(Uri.file(longer).toString())]),
        a,
        title,
        ends,
      );
    } finally {
      ChapterSwap.delete(longer);
    }
  }
}

/// As assinaturas, sem a quebra de página do parágrafo [at]: o começo do segundo
/// capítulo fica no meio do primeiro, e não abre mais uma página.
List<String> _noBreakAt(int at, List<String> signatures) => [
  for (final (i, s) in signatures.indexed)
    i != at
        ? s
        : s
              .replaceAll(RegExp(r'fo:break-before=\w+(, )?'), '')
              .replaceAll(', ]', ']')
              .replaceAll('style:paragraph-properties[]', ''),
];

/// O texto sem os comentários, e o que cada conversa diz.
typedef _Text = ({ParaDoc doc, List<String> talks});
