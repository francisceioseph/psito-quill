// O que o telefone mudou entra no livro (D-132, D-133). Só o computador
// junta, e a regra é a do `merge.dart`; aqui fica o que toca no disco, no
// motor e nas abas.
//
// Unidade de Trabalho por capítulo, como no `BookReplacer`: o instantâneo
// "antes", as trocas feitas pelo motor num arquivo ao lado, a conferência
// dele, e só então a troca atômica. O que não couber vira um instantâneo com
// a versão do telefone: nenhum texto escrito some em silêncio.
//
// O livro pode estar fechado no Quill: aí as mudanças vão direto à pasta.
import 'dart:io';
import 'dart:isolate';

import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_sync/packet.dart';

import '../book/book.dart';
import '../book/book_io.dart';
import '../book/docx_import.dart' show KitConverter;
import '../book/goals.dart' show GoalLog;
import '../book/notes.dart' show notesDir;
import '../book/snapshots.dart';
import '../book/word_count.dart';
import '../diagnostics/diagnostic_log.dart';
import '../files/lo_lock.dart';
import '../kit/lok/quill_macros.dart';
import 'paragraph_ops.dart';
import 'workspace.dart';

/// Os textos que ficam no livro, na língua da pessoa.
typedef PhoneApplyNames = ({
  /// O instantâneo do que havia antes.
  String before,

  /// O instantâneo com a versão do telefone.
  String fromPhone,

  /// O instantâneo do que havia antes de voltar uma versão pelo telefone.
  String restored,

  /// O título do rascunho com o texto de um capítulo apagado aqui.
  String Function(String title) rescued,
});

/// Agora não dá: o telefone guarda o pacote e tenta de novo.
class _NotNow implements Exception {
  const _NotNow();
}

class PhoneApply {
  PhoneApply(this.workspace, this.names, {this.quiet = _quiet});
  final Workspace workspace;
  final PhoneApplyNames Function() names;

  /// A pausa da digitação que se espera antes de mexer.
  final Duration quiet;
  static const _quiet = Duration(seconds: 3);

  /// Como cada capítulo ficou depois da última troca, e quando a sessão de
  /// escrita dele começou.
  final _left = <String, ({int size, DateTime at, DateTime since})>{};
  static const _session = Duration(minutes: 30);

  /// O telefone manda a cada pausa (D-137). O instantâneo "antes" é do começo
  /// da sessão: sai outro se alguém mexeu no capítulo no meio, ou depois de
  /// meia hora.
  void _snapshotBefore(String dir, String id, String path) {
    final s = File(path).statSync(), left = _left[path];
    if (left != null &&
        left.size == s.size &&
        left.at == s.modified &&
        DateTime.now().difference(left.since) < _session) {
      return;
    }
    _left.remove(path);
    _snapshot(dir, id, path, names().before);
  }

  void _remember(String path) {
    final s = File(path).statSync();
    _left[path] = (
      size: s.size,
      at: s.modified,
      since: _left[path]?.since ?? DateTime.now(),
    );
  }

  KitConverter get _convert => KitConverter(workspace.doc.kit);

  /// Aplica [packet] ao livro da pasta [dir]. null: agora não dá. Repetir um
  /// pacote já aplicado não muda nada.
  Future<PacketAnswer?> apply(String dir, ChangePacket packet) async {
    try {
      final out = <Conflict>[];
      final texts =
          packet.texts.isNotEmpty ||
          packet.comments.isNotEmpty ||
          packet.chapters.isNotEmpty;
      // A base do dia é a de antes do que chega (D-141).
      if (texts) await day(dir);
      if (packet.drafts.isNotEmpty ||
          packet.notes.isNotEmpty ||
          packet.comments.isNotEmpty ||
          packet.chapters.isNotEmpty ||
          packet.texts.isNotEmpty) {
        await _pause();
      }
      // Antes dos textos: o resto de um dividido ainda está no capítulo dele.
      for (final c in packet.chapters) {
        await _chapter(dir, c);
      }
      for (final d in packet.drafts) {
        await _draft(dir, d);
      }
      for (final n in packet.notes) {
        await _note(dir, n);
      }
      for (final t in packet.texts) {
        await _text(
          dir,
          t,
          out,
          split: packet.chapters.any((c) => c.source == t.id),
        );
      }
      for (final id in {for (final c in packet.comments) c.doc}) {
        await _comments(dir, id, [
          for (final c in packet.comments)
            if (c.doc == id) c,
        ], out);
      }
      if (packet.titles.isNotEmpty) _titles(dir, packet.titles, out);
      if (packet.plans.isNotEmpty) _plans(dir, packet.plans, out);
      if (texts) await day(dir);
      return out;
    } on _NotNow {
      return null;
    } on FileSystemException catch (e, st) {
      diagnostics?.error(e, st);
      return null;
    } on FormatException catch (e, st) {
      // O livro.json não se lê.
      diagnostics?.error(e, st);
      return null;
    }
  }

  /// Reconta o livro da pasta [dir], aberto ou não, e diz de onde se contam as
  /// palavras de hoje; null se ainda não se sabe.
  Future<DayWords?> day(String dir) async {
    final books = workspace.book;
    GoalLog? log;
    if (!_isOpen(dir)) {
      log = await recountClosed(
        dir,
        books.clock(),
        closed: () => !_isOpen(dir),
      );
    }
    if (_isOpen(dir)) {
      await books.refreshWords();
      log = books.goalLog;
    }
    final at = log?.baseDay;
    return at == null ? null : (day: at, base: {...log!.base});
  }

  /// O texto não muda debaixo de quem escreve.
  Future<void> _pause() async {
    final doc = workspace.doc;
    for (var i = 0; doc.busy != null || doc.quietFor < quiet; i++) {
      if (i >= 300) throw const _NotNow();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  }

  // ------------------------------------------------------------ o livro --

  bool _isOpen(String dir) =>
      workspace.book.isOpen && workspace.book.dir == dir;

  /// O livro de agora: o aberto, ou o do disco.
  Book _book(String dir) => _isOpen(dir) ? workspace.book.book! : readBook(dir);

  /// Muda o `livro.json` sem esperar nada no meio: ninguém o abre, fecha ou
  /// grava entre ler e gravar. [change] diz se mudou.
  void _mutate(String dir, bool Function(Book book) change) {
    final book = _book(dir);
    if (!change(book)) return;
    if (_isOpen(dir)) {
      if (!workspace.book.commit()) throw const _NotNow();
    } else {
      writeBook(dir, book);
    }
  }

  void _plans(String dir, List<PlanChange> plans, List<Conflict> out) {
    final lost = <Conflict>[];
    _mutate(dir, (book) {
      var changed = false;
      for (final p in plans) {
        final node = book.findAny(p.id);
        if (node == null || node.isPart) {
          // Apagado aqui: o que era texto novo volta no aviso.
          final (:lost, plan: _) = mergePlan(
            p.base,
            p.now,
            const NodePlan(synopsis: '\u0000'),
          );
          out.addAll([
            for (final (_, text) in lost)
              Conflict(ConflictKind.deleted, '', text),
            for (final b in p.now.beats)
              if (!p.base.beats.any((x) => x.id == b.id))
                Conflict(ConflictKind.deleted, '', b.text),
          ]);
          continue;
        }
        final mine = NodePlan.of(node);
        final r = mergePlan(p.base, p.now, mine);
        lost.addAll([
          for (final (kind, text) in r.lost) Conflict(kind, node.title, text),
        ]);
        if (r.plan.sameAs(mine)) continue;
        r.plan.applyTo(node);
        changed = true;
      }
      return changed;
    });
    out.addAll(lost);
  }

  /// Os títulos (D-147). O arquivo do capítulo segue o dele quando o livro
  /// abre de novo (D-100): renomeá-lo agora fecharia a aba de quem escreve.
  void _titles(String dir, List<TitleChange> titles, List<Conflict> out) {
    final lost = <Conflict>[];
    _mutate(dir, (book) {
      var changed = false;
      for (final t in titles) {
        final node = book.findAny(t.id);
        if (node == null) {
          lost.add(Conflict(ConflictKind.deleted, '', t.now));
        } else if (node.title == t.now) {
          continue;
        } else if (node.title != t.base) {
          // Mudou nos dois: fica o daqui.
          lost.add(Conflict(ConflictKind.title, node.title, t.now));
        } else {
          node.title = t.now;
          changed = true;
        }
      }
      return changed;
    });
    out.addAll(lost);
  }

  // -------------------------------------------------- os capítulos (D-147) --

  /// Um capítulo nascido no telefone. O resto de um dividido parte do arquivo
  /// de onde ele saiu: o que não mudou fica com a formatação, as notas e as
  /// imagens.
  Future<void> _chapter(String dir, NewChapter c) async {
    final book = _book(dir);
    if (book.findAny(c.id) != null) return;
    Directory('$dir/$chaptersDir').createSync(recursive: true);
    final title = c.title.isEmpty ? names().fromPhone : c.title;
    final file = newChapterFile(dir, title), path = '$dir/$file';
    final from = c.source == null ? null : _docOf(book, c.source!);
    try {
      var done = false;
      if (from != null && File('$dir/${from.file}').existsSync()) {
        final source = '$dir/${from.file}';
        await _ready(source);
        final before = await _read(source);
        if (before == null) throw const _NotNow();
        done =
            !before.tracked &&
            await _rewrite(
              source,
              path,
              before,
              overwriteText(before.paras, c.paras),
              newDoc: true,
            );
      }
      if (!done) {
        if (!await workspace.book.convertNewIn(dir, book, path)) {
          throw const _NotNow();
        }
        final blank = await _read(path);
        if (blank == null) throw const _NotNow();
        final paras = [
          for (final p in c.paras)
            p.locked ? Para('Text body', [ParaRun(p.text)]) : p,
          if (c.paras.isEmpty) Para('Text body', const []),
        ];
        // Um estilo que os capítulos novos não têm: o texto entra sem ele.
        done =
            await _rewrite(
              path,
              path,
              blank,
              overwriteText(blank.paras, paras),
            ) ||
            await _rewrite(
              path,
              path,
              blank,
              overwriteText(blank.paras, [
                for (final p in paras) Para('Text body', p.runs),
              ]),
            );
        if (!done) throw const _NotNow();
      }
      _mutate(dir, (book) {
        if (book.findAny(c.id) != null) return false;
        final at = book.find(c.after) ?? book.find(c.source ?? '');
        final node = BookNode(
          id: c.id,
          kind: BookNodeKind.chapter,
          title: title,
          file: file,
        );
        if (at == null) {
          book.nodes.add(node);
        } else if (at.$1.isPart) {
          at.$1.children.insert(0, node);
        } else {
          at.$2.insert(at.$2.indexOf(at.$1) + 1, node);
        }
        return true;
      });
      // O que se escreveu num novo conta hoje; o resto de um dividido, não.
      if (c.source == null) _fromZero(dir, c.id);
    } on Object {
      if (_book(dir).findAny(c.id) == null) _delete(path);
      rethrow;
    }
  }

  void _fromZero(String dir, String id) {
    final log = _isOpen(dir) ? workspace.book.goalLog : GoalLog.read(dir);
    if (log == null || log.baseDay == null) return;
    log.base[id] = 0;
    log.write(dir);
  }

  // ----------------------------------------------- os rascunhos e as notas --

  Future<void> _draft(String dir, NewDraft d) => _loose(
    dir,
    draftsDir,
    d.title,
    d.paras,
    has: (book) => book.findAny(d.id) != null,
    add: (book, title, file) => book.drafts.add(
      BookNode(id: d.id, kind: BookNodeKind.chapter, title: title, file: file),
    ),
  );

  /// Uma nota nascida no telefone (D-140): o ODT em `notas/` e a ficha.
  Future<void> _note(String dir, NewNote n) => _loose(
    dir,
    notesDir,
    n.name,
    n.paras,
    has: (book) => book.notes.any((x) => x.id == n.id),
    add: (book, title, file) => book.notes.add(
      BookNote(id: n.id, name: title, kind: n.kind, file: file),
    ),
  );

  /// Um documento novo na pasta [folder] do livro, com o texto do telefone.
  Future<void> _loose(
    String dir,
    String folder,
    String name,
    List<Para> text, {
    required bool Function(Book) has,
    required void Function(Book, String title, String file) add,
  }) async {
    final book = _book(dir);
    // Já entrou: o pacote veio outra vez.
    if (has(book)) return;
    Directory('$dir/$folder').createSync(recursive: true);
    final title = name.isEmpty ? names().fromPhone : name;
    final file = newLooseFile(dir, folder, title);
    final path = '$dir/$file';
    if (!await workspace.book.convertNewIn(dir, book, path)) {
      throw const _NotNow();
    }
    try {
      final blank = await _read(path);
      if (blank == null) throw const _NotNow();
      final paras = text.isEmpty ? [Para('Text body', const [])] : text;
      final merge = overwriteText(blank.paras, paras);
      if (!await _rewrite(path, path, blank, merge)) throw const _NotNow();
      _mutate(dir, (book) {
        if (has(book)) return false;
        add(book, title, file);
        return true;
      });
    } on Object {
      _delete(path);
      rethrow;
    }
  }

  // ------------------------------------------------------------ o texto --

  /// O arquivo e o título do documento [id]; null se não está mais no livro.
  static ({String file, String title})? _docOf(Book book, String id) {
    final node = book.findAny(id);
    if (node != null) {
      final f = node.file;
      return f == null || node.isPart ? null : (file: f, title: node.title);
    }
    for (final n in book.notes) {
      if (n.id == id) return (file: n.file, title: n.name);
    }
    return null;
  }

  /// [split]: o fim dele virou outro capítulo neste pacote. Se o computador
  /// mudou o que devia sair, ele fica aqui também, e isso se diz.
  Future<void> _text(
    String dir,
    TextChange t,
    List<Conflict> out, {
    bool split = false,
  }) async {
    final at = _docOf(_book(dir), t.id);
    if (at == null || !File('$dir/${at.file}').existsSync()) {
      return _rescue(dir, t, out);
    }
    final path = '$dir/${at.file}';
    await _ready(path);
    final before = await _read(path);
    if (before == null) throw const _NotNow();
    final merge = mergeText(t.edit, before.paras);
    if (merge.ops.isEmpty && !merge.conflict) return;
    var lost = merge.conflict || before.tracked;
    if (split) {
      final gone =
          t.edit.base.length - t.edit.now.where((e) => e.origin != null).length;
      final did = merge.ops.where((o) => o.kind == ParaOpKind.delete).length;
      lost |= did < gone;
    }
    if (merge.ops.isNotEmpty && !before.tracked) {
      final tmp = _beside(path);
      try {
        if (await _rewrite(path, tmp, before, merge)) {
          await _swap(dir, t.id, path, tmp);
        } else {
          lost = true;
        }
      } finally {
        _delete(tmp);
      }
    }
    if (lost) {
      await _keepPhoneVersion(dir, t, path);
      out.add(Conflict(ConflictKind.text, at.title, _newTextOf(t.edit)));
    }
  }

  /// O arquivo em [path] está pronto para mudar: ninguém de fora o tem aberto,
  /// e o texto que só está na aba entra nele antes.
  Future<void> _ready(String path) async {
    final doc = workspace.doc, tab = workspace.tabOf(path);
    // Aberto em outro programa: não é nosso para mudar.
    if (tab == null && workspace.locks.inspect(path) is LockedBy) {
      throw const _NotNow();
    }
    if (tab == null || !doc.tabModified(tab)) return;
    final screen = doc.currentTab;
    if (tab != screen) doc.activateTab(tab);
    if (doc.readOnly) throw const _NotNow();
    // Outro programa mudou o arquivo (D-152): só a pessoa decide qual texto
    // fica, e o telefone tenta de novo depois.
    if (doc.changedOutside(doc.currentTab!)) {
      if (screen != null && doc.tabs.contains(screen)) doc.activateTab(screen);
      throw const _NotNow();
    }
    // Numa aba de fundo, o que se digita não espera: entraria nela, e não na
    // da tela (D-145).
    if (!await (tab == screen
        ? doc.quietly(workspace.save)
        : workspace.save())) {
      throw const _NotNow();
    }
    if (screen != null && doc.tabs.contains(screen)) doc.activateTab(screen);
    await _pause();
  }

  /// Troca o documento [id] em [path] pelo arquivo conferido [tmp], com a aba
  /// dele junto.
  Future<void> _swap(String dir, String id, String path, String tmp) {
    final doc = workspace.doc;
    // Ninguém pediu isto aqui: a tela não pisca (D-145).
    Future<void> work() => doc.whileWorking(() async {
      // O documento pode ter aberto enquanto o motor trabalhava.
      final tab = workspace.tabOf(path);
      if (tab != null && doc.tabModified(tab)) throw const _NotNow();
      Future<bool> swap() async {
        _snapshotBefore(dir, id, path);
        File(tmp).renameSync(path);
        _remember(path);
        return true;
      }

      final ok = tab == null
          ? await swap()
          : await doc.reloadTab(tab, path, between: swap, hold: true);
      if (!ok) throw const _NotNow();
    });
    return doc.quietly(work);
  }

  // ------------------------------------------------ os comentários (D-142) --

  /// Responde, resolve e reabre os comentários do documento [id]: o motor num
  /// arquivo ao lado, a conferência, e só então a troca. O que já está feito
  /// não se repete.
  Future<void> _comments(
    String dir,
    String id,
    List<CommentChange> changes,
    List<Conflict> out,
  ) async {
    final at = _docOf(_book(dir), id);
    void lose(CommentChange c) {
      // Resolver o que sumiu já está resolvido.
      if (c.action != CommentAction.reply) return;
      out.add(Conflict(ConflictKind.comment, at?.title ?? '', c.text));
    }

    if (at == null || !File('$dir/${at.file}').existsSync()) {
      return changes.forEach(lose);
    }
    final path = '$dir/${at.file}';
    await _ready(path);
    final before = await Isolate.run(() => readThreads(path));
    if (before == null) throw const _NotNow();
    final todo = <CommentChange>[];
    for (final c in changes) {
      final t = before.where((t) => t.root.key == c.at).firstOrNull;
      if (t == null) {
        lose(c);
      } else if (c.action != CommentAction.reply || !commentDone(t, c)) {
        todo.add(c);
      }
    }
    // Resolver o que já se resolveu lá: nada a fazer.
    final want = withChanges(before, todo, '');
    if (todo.every(
      (c) => before.any((t) => t.root.key == c.at && commentDone(t, c)),
    )) {
      return;
    }
    final tmp = _beside(path);
    try {
      final ran = await _convert.convertWith(
        path,
        tmp,
        'odt',
        command: quillMacro('Comentarios', [
          MacroText(workspace.doc.author),
          MacroOps(commentOps(todo)),
        ]),
        args: '',
      );
      if (!ran) throw const _NotNow();
      final got = await Isolate.run(() => readThreads(tmp));
      if (got == null ||
          !_sameThreads(want, got) ||
          !await _sameText(path, tmp)) {
        return todo.forEach(lose);
      }
      await _swap(dir, id, path, tmp);
    } finally {
      _delete(tmp);
    }
  }

  static bool _sameThreads(List<BookThread> want, List<BookThread> got) {
    if (want.length != got.length) return false;
    for (final (i, w) in want.indexed) {
      final g = got[i];
      if (w.root.key != g.root.key ||
          w.resolved != g.resolved ||
          w.replies.length != g.replies.length) {
        return false;
      }
      for (final r in w.replies) {
        if (!g.replies.any(
          (x) => x.key.date == r.key.date && x.key.text == r.key.text,
        )) {
          return false;
        }
      }
    }
    return true;
  }

  /// Fora os comentários, [after] é [before]. Um arquivo que não nasceu deste
  /// motor muda só de ser regravado: compara-se com ele regravado.
  Future<bool> _sameText(String before, String after) async {
    if (await Isolate.run(() => sameBesideComments(before, after))) return true;
    final plain = '$after.igual.odt';
    try {
      return await _convert.convert(before, plain, 'odt') &&
          await Isolate.run(() => sameBesideComments(plain, after));
    } finally {
      _delete(plain);
    }
  }

  // -------------------------------------------------- as versões (D-142) --

  /// Volta o documento [id] à versão [file], guardando a de agora antes.
  /// false: agora não dá, e nada mudou.
  Future<bool> restore(String dir, String id, String file) async {
    final at = _docOf(_book(dir), id);
    final source = '${snapshotDir(dir, id)}/$file';
    if (at == null || !File(source).existsSync()) return false;
    final path = '$dir/${at.file}', tmp = _beside(path);
    try {
      await _pause();
      await _ready(path);
      await day(dir);
      _snapshot(dir, id, path, names().restored);
      File(source).copySync(tmp);
      // O "antes" desta troca é o que acabou de se guardar.
      _left.remove(path);
      _remember(path);
      await _swap(dir, id, path, tmp);
      _left.remove(path);
      await day(dir);
      return true;
    } on _NotNow {
      return false;
    } finally {
      _delete(tmp);
    }
  }

  /// O capítulo sumiu daqui: o texto do telefone vira um rascunho.
  Future<void> _rescue(String dir, TextChange t, List<Conflict> out) async {
    if (t.edit.isEmpty) return;
    final id = 'r${t.id}';
    final title = names().rescued(
      t.edit.paras
          .map((p) => p.text.trim())
          .firstWhere((s) => s.isNotEmpty, orElse: () => ''),
    );
    await _draft(dir, (
      id: isDocId(id) ? id : 'r${t.id.hashCode}',
      title: title.length > maxTitle ? title.substring(0, maxTitle) : title,
      paras: [
        for (final p in t.edit.paras)
          p.locked ? Para('Text body', [ParaRun(p.text)]) : p,
      ],
    ));
    out.add(Conflict(ConflictKind.deleted, title, ''));
  }

  /// A versão inteira do telefone vira um instantâneo do capítulo.
  Future<void> _keepPhoneVersion(String dir, TextChange t, String path) async {
    final target = newSnapshotPath(dir, t.id, DateTime.now());
    final now = await _read(path);
    if (now == null) throw const _NotNow();
    var ok = false;
    if (!now.tracked) {
      ok = await _rewrite(
        path,
        target,
        now,
        overwriteText(now.paras, t.edit.paras),
      );
    }
    if (!ok) {
      // Um documento novo, com os estilos do livro.
      final paras = [
        for (final p in t.edit.paras)
          p.locked ? Para('Text body', [ParaRun(p.text)]) : p,
      ];
      if (!await workspace.book.convertNewIn(dir, _book(dir), target)) {
        throw const _NotNow();
      }
      final blank = await _read(target);
      if (blank == null ||
          !await _rewrite(
            target,
            target,
            blank,
            overwriteText(blank.paras, paras),
          )) {
        _delete(target);
        throw const _NotNow();
      }
    }
    _record(dir, t.id, target, names().fromPhone);
  }

  /// O que o telefone escreveu de novo, para o aviso.
  static String _newTextOf(TextEdit e) => [
    for (final x in e.now)
      if (x.origin == null || x.para != e.base[x.origin!]) x.para.text,
  ].join('\n');

  // -------------------------------------------------- o motor e o disco --

  static Future<ParaDoc?> _read(String path) =>
      Isolate.run(() => readParagraphs(path));

  static int _serial = 0;

  /// O motor aplica [merge] em [source] e grava em [target] (que pode ser o
  /// mesmo). false: o resultado não é o esperado, e nada foi gravado.
  Future<bool> _rewrite(
    String source,
    String target,
    ParaDoc before,
    TextMerge merge, {
    bool newDoc = false,
  }) async {
    final tmp = _beside(target);
    try {
      final ran = await _convert.convertWith(
        source,
        tmp,
        'odt',
        command: quillMacro('AplicarParagrafos', [
          MacroOps(paragraphOps(merge.ops, before.paras)),
        ]),
        args: '',
      );
      if (!ran) return false;
      final got = await _read(tmp);
      if (got == null) return false;
      if (!cameOut(merge, before, got, newDoc: newDoc)) {
        // Um arquivo que não nasceu deste motor muda só de ser regravado:
        // compara-se com ele regravado, sem troca nenhuma.
        final plain = '$tmp.igual.odt';
        try {
          if (!await _convert.convert(source, plain, 'odt')) return false;
          final same = await _read(plain);
          if (same == null || !cameOut(merge, same, got, newDoc: newDoc)) {
            return false;
          }
        } finally {
          _delete(plain);
        }
      }
      File(tmp).renameSync(target);
      return true;
    } finally {
      _delete(tmp);
    }
  }

  static String _beside(String path) {
    final slash = path.lastIndexOf('/');
    return '${path.substring(0, slash)}/'
        '.telefone-${_serial++}-${path.substring(slash + 1)}';
  }

  void _snapshot(String dir, String id, String path, String name) {
    final to = newSnapshotPath(dir, id, DateTime.now());
    File(path).copySync(to);
    _record(dir, id, to, name);
  }

  void _record(String dir, String id, String path, String name) {
    recordSnapshot(
      dir,
      id,
      path,
      at: DateTime.now(),
      name: name,
      words: _wordsOf(path),
    );
    if (_isOpen(dir)) workspace.snapshotsChanged();
  }

  static int _wordsOf(String path) {
    final d = readParagraphs(path);
    return d == null
        ? 0
        : d.paras.fold(
            0,
            (n, p) => n + RegExp(r'\S+').allMatches(p.text).length,
          );
  }

  static void _delete(String path) {
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } on FileSystemException {
      // Já foi.
    }
  }
}
