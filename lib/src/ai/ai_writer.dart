// A IA sugere, o Quill marca (D-157). Nada entra no texto: cada mudança é uma
// alteração da Revisão, assinada pela IA, que a pessoa aceita ou rejeita.
//
// Unidade de Trabalho, com a mesma troca do telefone (`ChapterSwap`): o motor
// marca num arquivo ao lado, e a conferência é o próprio motor. Aceitas todas,
// o texto tem de ser o pedido; rejeitadas todas, o de antes. Senão, o capítulo
// não troca.
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/odt_zip.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_book/review.dart' show changesOn;

import '../book/docx_import.dart' show KitConverter;
import '../document/chapter_swap.dart';
import '../document/engine_bench.dart';
import '../document/paragraph_ops.dart' show commentOps;
import '../document/review.dart' show isAiAuthor;
import '../document/suggestions.dart';
import '../document/workspace.dart';
import '../files/lo_lock.dart';
import '../kit/lok/quill_macros.dart';
import 'ai_pending.dart';
import 'ai_reading.dart';
import 'ai_replace.dart';

/// Os textos que ficam no livro, na língua da pessoa.
typedef AiNames = ({
  /// O instantâneo do que havia antes.
  String before,

  /// Quem assina as sugestões.
  String Function(String program) author,

  /// O que o cartão diz de uma mudança só de formatação.
  LookNames look,
});

enum AiWriteResult {
  done,

  /// Os pedidos não mudam nada.
  nothing,

  /// A conferência não passou, e o capítulo ficou como estava.
  notKept,
}

/// O que a conferência achou de errado.
enum Slip {
  /// O motor não rodou.
  engine,

  /// Aceita, não daria o texto pedido.
  accepted,

  /// Rejeitada, não devolveria o que estava lá.
  rejected,

  /// Um marcador ou um comentário se perderia.
  keepsakes,
}

/// O que houve. Se a conferência não passou, o [slip] diz o quê, e o [which], de
/// qual pedido foi (0: não é de um só).
typedef AiWritten = ({
  AiWriteResult result,
  int count,
  List<Asked> asked,
  Slip? slip,
  int which,

  /// As sugestões dela que saíram para estas entrarem (D-164).
  int replaced,
});

/// Um id que não é de nada que ela possa retirar.
class WithdrawRefused implements Exception {
  const WithdrawRefused(
    this.id, {
    this.answered = false,
    this.resolved = false,
    this.others = false,
  });
  final String id;

  /// O comentário já está resolvido, ou quem o abriu foi a pessoa.
  final bool resolved, others;

  /// O comentário já tem uma resposta da pessoa.
  final bool answered;
}

class AiWriter {
  AiWriter(this.workspace, this.names, {Duration quiet = ChapterSwap.pause})
    : _desk = ChapterSwap(
        workspace,
        () => names().before,
        mark: 'ia',
        quiet: quiet,
      );
  final Workspace workspace;
  final AiNames Function() names;
  final ChapterSwap _desk;

  KitConverter get _convert => KitConverter(workspace.doc.kit);

  /// Marca [wanted] no capítulo [id], em [path]. O [still] confere a licença
  /// depois de cada espera, e lança se ela acabou. Lança [NotNow] se agora não
  /// dá, e [SuggestionRefused] se um pedido não vale.
  ///
  /// [others] são os outros capítulos: um estilo que falta neste vem deles. Com
  /// [replace], as sugestões de IA em que os pedidos caem saem antes, na mesma
  /// operação.
  Future<AiWritten> suggest(
    String dir,
    String id,
    String path,
    List<Suggestion> wanted, {
    required List<String> others,
    required String program,
    required void Function() still,
    bool replace = false,
  }) async {
    await _open(path, still);
    if (replace) {
      final (:clashes, :no) = await _clashes(path, wanted);
      if (no != null) throw no;
      if (clashes!.count > 0) {
        return _replace(dir, id, path, wanted, clashes, others, program, still);
      }
    }
    final read = await _plan(path, wanted, others, names().look);
    if (read == null) throw const NotNow();
    if (read.no case final no?) throw no;
    final plan = read.plan!;
    AiWritten said(AiWriteResult r, {Slip? slip, int which = 0}) => (
      result: r,
      count: plan.count,
      asked: r == AiWriteResult.done ? plan.asked : const [],
      slip: slip,
      which: which,
      replaced: 0,
    );
    if (plan.count == 0) return said(AiWriteResult.nothing);
    return _work(dir, id, path, still, (bench) async {
      Future<Slip?> attempt(_Read read) async {
        final plan = read.plan!;
        await bench.run(
          quillMacro('Sugerir', [MacroOps(plan.ops)]),
          author: names().author(program),
        );
        final tmp = await bench.settle();
        return tmp == null
            ? Slip.engine
            : await _marked(bench, bench.copy, tmp, read.whole, plan);
      }

      final slip = await attempt(read);
      if (slip == null) return said(AiWriteResult.done);
      if (wanted.length == 1) {
        return said(AiWriteResult.notKept, slip: slip, which: 1);
      }
      // Qual delas: a metade que falha, até sobrar uma. O original não muda.
      var at = 0, left = wanted, why = slip;
      while (left.length > 1) {
        still();
        final half = left.length ~/ 2;
        final parts = [
          (at, left.sublist(0, half)),
          (at + half, left.sublist(half)),
        ];
        var found = false;
        for (final (from, part) in parts) {
          final read = await _plan(path, part, others, names().look);
          final no = read?.plan == null ? null : await attempt(read!);
          if (no == null) continue;
          (at, left, why, found) = (from, part, no, true);
          break;
        }
        // Cada metade passa sozinha: é a soma.
        if (!found) return said(AiWriteResult.notKept, slip: why);
      }
      return said(AiWriteResult.notKept, slip: why, which: at + 1);
    });
  }

  /// Retira as [clashes] e sugere [wanted] no que ficou: ou as duas coisas, ou
  /// nenhuma.
  Future<AiWritten> _replace(
    String dir,
    String id,
    String path,
    List<Suggestion> wanted,
    Clashes clashes,
    List<String> others,
    String program,
    void Function() still,
  ) => _work(dir, id, path, still, (bench) async {
    AiWritten said(Slip? slip, {SuggestionPlan? plan}) => (
      result: slip == null ? AiWriteResult.done : AiWriteResult.notKept,
      count: plan?.count ?? 0,
      asked: slip == null ? plan?.asked ?? const [] : const [],
      slip: slip,
      which: 0,
      replaced: clashes.count,
    );
    final base = await _takeOut(bench, clashes.gone, '', 0, program);
    if (base == null) return said(Slip.engine);
    still();
    final (:some, :from, :no) = await _rebased(path, base, wanted, clashes);
    if (no != null) throw no;
    // Voltou a ser o de antes: basta ter retirado.
    if (some!.isEmpty) return said(null);
    final read = await _plan(base, some, others, names().look);
    if (read == null) throw const NotNow();
    if (read.no case final no?) {
      // A IA conhece os pedidos dela, com os índices que leu.
      final which = no.which > 0 ? from[no.which - 1] : 0;
      throw SuggestionRefused(
        which > 0 ? wanted[which - 1].at : no.at,
        no.why,
        which: which,
        styles: no.styles,
      );
    }
    final plan = read.plan!;
    if (plan.count == 0) return said(null);
    await bench.run(
      quillMacro('Sugerir', [MacroOps(plan.ops)]),
      author: names().author(program),
      on: base,
    );
    final tmp = await bench.settle();
    if (tmp == null) return said(Slip.engine);
    return said(await _marked(bench, base, tmp, read.whole, plan), plan: plan);
  });

  /// A cópia sem as marcas [gone] e os comentários [ops]; null se o motor tirou
  /// mais, ou menos, do que isso.
  Future<String?> _takeOut(
    EngineBench bench,
    List<int> gone,
    String ops,
    int notes,
    String program,
  ) async {
    final tmp = await bench.run(
      quillMacro('Retirar', [MacroOps(gone.join(':')), MacroOps(ops)]),
      author: names().author(program),
    );
    final before = tmp == null ? null : await bench.saved();
    final a = before == null ? null : await bench.all(before, _reject);
    final b = a == null ? null : await bench.all(tmp!, _reject);
    final ok =
        b != null && await _onlyLess(before!, tmp!, a!, b, gone.toSet(), notes);
    return ok ? tmp : null;
  }

  /// Responde ao comentário [comment] com [reply], ou, sem ele, o resolve
  /// (D-164). Resolver é só para o que uma IA abriu.
  Future<AiWritten> answer(
    String dir,
    String id,
    String path,
    String comment, {
    String? reply,
    required String program,
    required void Function() still,
  }) async {
    await _open(path, still);
    final author = names().author(program);
    final when = commentDate(DateTime.now().toIso8601String());
    final (:change, :no) = await _toAnswer(path, comment, reply, when);
    if (no != null) throw no;
    if (change == null) throw const NotNow();
    return _work(dir, id, path, still, (bench) async {
      final tmp = await bench.run(
        quillMacro('Comentarios', [
          MacroText(author),
          MacroOps(commentOps([change])),
        ]),
        author: author,
      );
      final before = tmp == null ? null : await bench.saved();
      final ok =
          before != null && await _onlyAnswer(before, tmp!, change, author);
      return _said(ok, 1);
    });
  }

  /// Põe os comentários [wanted] no capítulo. O texto não muda: a conferência
  /// compara os dois sem eles.
  Future<AiWritten> comment(
    String dir,
    String id,
    String path,
    List<Remark> wanted, {
    required String program,
    required void Function() still,
  }) async {
    await _open(path, still);
    final (:ops, :no) = await _remarks(path, wanted);
    if (no != null) throw no;
    if (ops == null) throw const NotNow();
    return _work(dir, id, path, still, (bench) async {
      final tmp = await bench.run(
        quillMacro('Comentar', [
          MacroText(names().author(program)),
          MacroOps(ops),
        ]),
        author: names().author(program),
      );
      final before = tmp == null ? null : await bench.saved();
      final ok =
          before != null && await _onlyRemarks(before, tmp!, wanted.length);
      return _said(ok, wanted.length);
    });
  }

  /// Retira sugestões e comentários de IA que ainda esperam (D-159), pelos ids
  /// do `ai_pending`. Lança [WithdrawRefused] se um não é dela.
  Future<AiWritten> withdraw(
    String dir,
    String id,
    String path, {
    required List<String> suggestions,
    required List<String> comments,
    required String program,
    required void Function() still,
  }) async {
    await _open(path, still);
    final (:gone, :ops, :notes, :no) = await _toWithdraw(
      path,
      suggestions,
      comments,
    );
    if (no != null) throw no;
    return _work(dir, id, path, still, (bench) async {
      final done = await _takeOut(bench, gone, ops, notes, program);
      return _said(done != null, suggestions.length + comments.length);
    });
  }

  static AiWritten _said(bool ok, int count) => (
    result: ok ? AiWriteResult.done : AiWriteResult.notKept,
    count: count,
    asked: const [],
    slip: ok ? null : Slip.engine,
    which: 0,
    replaced: 0,
  );

  /// O capítulo está pronto para mudar.
  Future<void> _open(String path, void Function() still) async {
    await _desk.rest();
    still();
    final tab = workspace.tabOf(path);
    if (tab == null) {
      if (workspace.locks.inspect(path) is LockedBy) throw const NotNow();
    } else if (tab == workspace.doc.currentTab
        ? workspace.doc.readOnly
        : tab.readOnly) {
      throw const NotNow();
    }
    await _desk.ready(path);
    still();
  }

  /// O [run] trabalha numa cópia de [path] e deixa o resultado no `last` da
  /// bancada; se deu certo, ele toma o lugar do capítulo.
  Future<AiWritten> _work(
    String dir,
    String id,
    String path,
    void Function() still,
    Future<AiWritten> Function(EngineBench bench) run,
  ) async {
    final size = File(path).statSync();
    final bench = EngineBench(_desk.beside(path), _convert);
    try {
      File(path).copySync(bench.copy);
      final said = await run(bench);
      if (said.result != AiWriteResult.done) return said;
      still();
      // Alguém gravou o capítulo enquanto o motor trabalhava.
      final now = File(path).statSync();
      if (now.modified != size.modified || now.size != size.size) {
        throw const NotNow();
      }
      await _desk.swap(dir, id, path, bench.last!);
      return said;
    } finally {
      bench.files.forEach(ChapterSwap.delete);
    }
  }

  static const _accept = EngineBench.acceptAll, _reject = EngineBench.rejectAll;

  /// O [tmp] é o [base] com o [plan] marcado, e mais nada.
  Future<Slip?> _marked(
    EngineBench bench,
    String base,
    String tmp,
    _Whole whole,
    SuggestionPlan plan,
  ) async {
    Future<_Whole?> done(String of, String command) async {
      final to = await bench.all(of, command);
      return to == null ? null : _read(to);
    }

    final yes = await done(tmp, _accept);
    final no = await done(tmp, _reject);
    if (yes == null || no == null) return Slip.engine;
    Slip? slip(_Whole? accepted, _Whole? rejected) {
      if (accepted == null || rejected == null) return Slip.engine;
      if (accepted.doc.paras.length != whole.doc.paras.length ||
          !cameOut(plan.merge, accepted.doc, yes.doc)) {
        return Slip.accepted;
      }
      if (!rejectsTo(rejected.doc, no.doc)) return Slip.rejected;
      // O alvo do sumário volta com o rejeitar, e nenhum comentário some, a não
      // ser os resolvidos de um parágrafo apagado.
      return no.kept.marks.containsAll(rejected.kept.marks) &&
              no.kept.comments == rejected.kept.comments &&
              yes.kept.comments == accepted.kept.comments - plan.lost
          ? null
          : Slip.keepsakes;
    }

    // Com alterações de antes, ou num arquivo que não nasceu deste motor
    // (muda só de ser regravado), compara-se com o de antes regravado.
    if (!whole.doc.tracked && slip(whole, whole) == null) return null;
    return slip(await done(base, _accept), await done(base, _reject));
  }

  // Fora dos métodos: a função que vai ao isolate leva junto o que estiver em
  // volta dela, e o motor não vai.
  static Future<_Whole?> _read(String path) => Isolate.run(() {
    final xml = readOdtContent(path);
    return xml == null
        ? null
        : (doc: parseParagraphs(xml, marks: {}), kept: keepsakes(xml));
  });

  static Future<_Read?> _plan(
    String path,
    List<Suggestion> wanted,
    List<String> others,
    LookNames look,
  ) => Isolate.run(() {
    final xml = readOdtContent(path);
    if (xml == null) return null;
    final doc = PendingDoc.parse(xml);
    final whole = (doc: doc.doc, kept: keepsakes(xml));
    // O estilo de cada novo, e o pedido que o quer.
    final styles = <String, int>{};
    for (final (i, s) in wanted.indexed) {
      if (s case SuggestInsert(:final style?) || SuggestRestyle(:final style)) {
        styles.putIfAbsent(style, () => i);
      }
    }
    try {
      final from = styles.isEmpty
          ? null
          : stylesFor(path, styles.keys.toSet(), others);
      if (from?.unknown case final name?) {
        throw SuggestionRefused(
          wanted[styles[name]!].at,
          RefusedWhy.style,
          which: styles[name]! + 1,
          styles: writingStyles(from!.own),
        );
      }
      final plan = refusingAll(
        wanted,
        (some) => planSuggestions(
          doc,
          some,
          styles: styles.keys.toSet(),
          names: look,
          stylesFrom: [
            for (final s in from?.sources ?? const <String>{})
              Uri.file(s).toString(),
          ],
        ),
      );
      return (whole: whole, plan: plan, no: null);
    } on SuggestionRefused catch (e) {
      return (whole: whole, plan: null, no: e);
    }
  });

  static Future<({Clashes? clashes, SuggestionRefused? no})> _clashes(
    String path,
    List<Suggestion> wanted,
  ) => Isolate.run(() {
    final xml = readOdtContent(path) ?? '';
    try {
      return (
        clashes: refusingAll(
          wanted,
          (some) => clashesOf(xml, PendingDoc.parse(xml), some),
        ),
        no: null,
      );
    } on SuggestionRefused catch (e) {
      return (clashes: null, no: e);
    }
  });

  static Future<
    ({List<Suggestion>? some, List<int> from, SuggestionRefused? no})
  >
  _rebased(
    String path,
    String base,
    List<Suggestion> wanted,
    Clashes clashes,
  ) => Isolate.run(() {
    try {
      final r = rebase(
        PendingDoc.parse(readOdtContent(path) ?? ''),
        PendingDoc.parse(readOdtContent(base) ?? ''),
        clashes,
        wanted,
      );
      return (some: r.wanted, from: r.from, no: null);
    } on SuggestionRefused catch (e) {
      return (some: null, from: const <int>[], no: e);
    }
  });

  static Future<({CommentChange? change, WithdrawRefused? no})> _toAnswer(
    String path,
    String id,
    String? reply,
    String when,
  ) => Isolate.run(() {
    final xml = readOdtContent(path);
    if (xml == null) return (change: null, no: null);
    final t = talksOn(xml).where((t) => t.id == id).firstOrNull?.thread;
    WithdrawRefused? no;
    if (t == null) {
      no = WithdrawRefused(id);
    } else if (t.resolved) {
      no = WithdrawRefused(id, resolved: true);
    } else if (reply == null && !isAiAuthor(t.root.key.author)) {
      no = WithdrawRefused(id, others: true);
    }
    if (no != null) return (change: null, no: no);
    return (
      change: (
        id: id,
        doc: '',
        at: t!.root.key,
        action: reply == null ? CommentAction.resolve : CommentAction.reply,
        text: reply ?? '',
        when: when,
        anchor: null,
      ),
      no: null,
    );
  });

  /// [after] é [before] com a [change] na conversa dela, e mais nada.
  static Future<bool> _onlyAnswer(
    String before,
    String after,
    CommentChange change,
    String author,
  ) => Isolate.run(() {
    final a = readOdtContent(before), b = readOdtContent(after);
    if (a == null || b == null) return false;
    // Uma conversa por linha, com as respostas em ordem.
    List<String> talks(List<BookThread> list) => [
      for (final t in list)
        [
          t.root.key,
          t.resolved,
          t.para,
          ...[for (final r in t.replies) '${r.key}']..sort(),
        ].join('|'),
    ];
    final x = withoutRemarks(a), y = withoutRemarks(b);
    return listEquals(
          talks(withChanges(parseThreads(a), [change], author)),
          talks(parseThreads(b)),
        ) &&
        keepsakes(b).marks.containsAll(keepsakes(a).marks) &&
        listEquals(x.paras, y.paras) &&
        listEquals(x.signatures, y.signatures) &&
        listEquals(changesBeside(a), changesBeside(b));
  });

  static Future<({String? ops, SuggestionRefused? no})> _remarks(
    String path,
    List<Remark> wanted,
  ) => Isolate.run(() {
    final xml = readOdtContent(path);
    if (xml == null) return (ops: null, no: null);
    try {
      final doc = PendingDoc.parse(xml);
      return (
        ops: refusingAll(wanted, (some) => planRemarks(doc, some)),
        no: null,
      );
    } on SuggestionRefused catch (e) {
      return (ops: null, no: e);
    }
  });

  /// [after] é [before] com mais [count] comentários, e mais nada.
  static Future<bool> _onlyRemarks(String before, String after, int count) =>
      Isolate.run(() {
        final a = readOdtContent(before), b = readOdtContent(after);
        if (a == null || b == null) return false;
        final had = keepsakes(a), has = keepsakes(b);
        final x = withoutRemarks(a), y = withoutRemarks(b);
        return has.comments == had.comments + count &&
            has.marks.containsAll(had.marks) &&
            listEquals(x.paras, y.paras) &&
            listEquals(x.signatures, y.signatures) &&
            // As sugestões que esperavam continuam lá.
            listEquals(changesBeside(a), changesBeside(b));
      });

  static Future<_Withdraw> _toWithdraw(
    String path,
    List<String> suggestions,
    List<String> comments,
  ) => Isolate.run(() {
    final gone = <int>[], keys = <String>[];
    var notes = 0;
    _Withdraw out([WithdrawRefused? no]) => (
      // De trás para a frente: um não muda o número do outro.
      gone: gone..sort((a, b) => b - a),
      ops: keys.join('|'),
      notes: notes,
      no: no,
    );
    final xml = readOdtContent(path) ?? '';
    final waiting = suggestions.isEmpty
        ? const <String, Waiting>{}
        : {for (final w in waitingOn(xml)) w.id: w};
    for (final id in suggestions) {
      final w = waiting[id];
      if (w == null) return out(WithdrawRefused(id));
      gone.addAll([for (final c in w.item.changes) c.index]);
    }
    final talks = comments.isEmpty
        ? const <String, Talk>{}
        : {for (final t in talksOn(xml)) t.id: t};
    for (final id in comments) {
      final t = talks[id]?.thread;
      if (t == null || !isAiAuthor(t.root.key.author)) {
        return out(WithdrawRefused(id));
      }
      if (t.replies.isNotEmpty) return out(WithdrawRefused(id, answered: true));
      notes++;
      keys.add(
        '${basicHex(t.root.key.author)};'
        '${t.root.key.date.replaceAll(RegExp(r'\D'), '')};'
        '${basicHex(t.root.key.text)}',
      );
    }
    return out();
  });

  /// [after] é [before] sem as alterações [gone] e com [notes] comentários a
  /// menos. Rejeitar o que sobra dá o mesmo texto nos dois ([a] e [b]).
  static Future<bool> _onlyLess(
    String before,
    String after,
    String a,
    String b,
    Set<int> gone,
    int notes,
  ) => Isolate.run(() {
    final [x, y, base, left] = [
      for (final p in [before, after, a, b]) readOdtContent(p),
    ];
    if (x == null || y == null || base == null || left == null) return false;
    final had = keepsakes(x), has = keepsakes(y);
    // Os números são os do arquivo: se o motor conta outros, não são as mesmas.
    return changesOn(y).length == changesOn(x).length - gone.length &&
        has.comments == had.comments - notes &&
        has.marks.containsAll(had.marks) &&
        listEquals(changesBeside(x, gone), changesBeside(y)) &&
        rejectsTo(withoutRemarks(base), withoutRemarks(left));
  });
}

typedef _Withdraw = ({
  List<int> gone,
  String ops,
  int notes,
  WithdrawRefused? no,
});

typedef _Whole = ({ParaDoc doc, ({Set<String> marks, int comments}) kept});
typedef _Read = ({_Whole whole, SuggestionPlan? plan, SuggestionRefused? no});
