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
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/odt_zip.dart';
import 'package:psito_quill_book/paragraphs.dart';

import '../book/docx_import.dart' show KitConverter;
import '../document/chapter_swap.dart';
import '../document/suggestions.dart';
import '../document/workspace.dart';
import '../files/lo_lock.dart';
import '../kit/lok/quill_macros.dart';
import 'ai_reading.dart';

/// Os textos que ficam no livro, na língua da pessoa.
typedef AiNames = ({
  /// O instantâneo do que havia antes.
  String before,

  /// Quem assina as sugestões.
  String Function(String program) author,
});

enum AiWriteResult {
  done,

  /// Os pedidos não mudam nada.
  nothing,

  /// A conferência não passou, e o capítulo ficou como estava.
  notKept,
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
  /// [others] são os outros capítulos: um estilo que falta neste vem deles.
  Future<(AiWriteResult, int, List<Asked>)> suggest(
    String dir,
    String id,
    String path,
    List<Suggestion> wanted, {
    required List<String> others,
    required String program,
    required void Function() still,
  }) async {
    await _open(path, still);
    final read = await _plan(path, wanted, others);
    if (read == null) throw const NotNow();
    if (read.no case final no?) throw no;
    final plan = read.plan!;
    const no = <Asked>[];
    if (plan.count == 0) return (AiWriteResult.nothing, 0, no);
    final result = await _work(
      dir,
      id,
      path,
      still,
      quillMacro('Sugerir', [MacroOps(plan.ops)]),
      program,
      (tmp, all) => _marked(path, tmp, read, plan, all),
    );
    return result == AiWriteResult.done
        ? (result, plan.count, plan.asked)
        : (result, 0, no);
  }

  /// Põe os comentários [wanted] no capítulo. O texto não muda: a conferência
  /// compara os dois sem eles.
  Future<AiWriteResult> comment(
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
    return _work(
      dir,
      id,
      path,
      still,
      quillMacro('Comentar', [
        MacroText(names().author(program)),
        MacroOps(ops),
      ]),
      program,
      (tmp, all) async {
        if (await _onlyRemarks(path, tmp, wanted.length)) return true;
        // Um arquivo que não nasceu deste motor muda só de ser regravado.
        final again = await all(path, null);
        return again != null && await _onlyRemarks(again, tmp, wanted.length);
      },
    );
  }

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

  /// Roda a [macro] num arquivo ao lado de [path], confere com [good] e troca.
  /// O `all` dá uma cópia do arquivo com o comando pedido (null: só regravada).
  Future<AiWriteResult> _work(
    String dir,
    String id,
    String path,
    void Function() still,
    String macro,
    String program,
    Future<bool> Function(String tmp, _Copy all) good,
  ) async {
    final tmp = _desk.beside(path), work = <String>[tmp];
    Future<String?> all(String of, String? command) async {
      final to = '$tmp.${work.length}.odt';
      work.add(to);
      final ok = command == null
          ? await _convert.convert(of, to, 'odt')
          : await _convert.convertWith(
              of,
              to,
              'odt',
              command: command,
              args: '',
            );
      return ok ? to : null;
    }

    try {
      final size = File(path).statSync();
      final ran = await _convert.convertWith(
        path,
        tmp,
        'odt',
        command: macro,
        args: '',
        author: names().author(program),
      );
      if (!ran || !await good(tmp, all)) return AiWriteResult.notKept;
      still();
      // Alguém gravou o capítulo enquanto o motor trabalhava.
      final now = File(path).statSync();
      if (now.modified != size.modified || now.size != size.size) {
        throw const NotNow();
      }
      await _desk.swap(dir, id, path, tmp);
      return AiWriteResult.done;
    } finally {
      work.forEach(ChapterSwap.delete);
    }
  }

  Future<bool> _marked(
    String path,
    String tmp,
    _Read read,
    SuggestionPlan plan,
    _Copy all,
  ) async {
    Future<_Whole?> done(String of, {required bool accepted}) async {
      final to = await all(
        of,
        accepted
            ? '.uno:AcceptAllTrackedChanges'
            : '.uno:RejectAllTrackedChanges',
      );
      return to == null ? null : _read(to);
    }

    final yes = await done(tmp, accepted: true);
    final no = await done(tmp, accepted: false);
    if (yes == null || no == null) return false;
    bool kept(_Whole? accepted, _Whole? rejected) =>
        accepted != null &&
        rejected != null &&
        accepted.doc.paras.length == read.whole.doc.paras.length &&
        cameOut(plan.merge, accepted.doc, yes.doc) &&
        rejectsTo(rejected.doc, no.doc) &&
        // O alvo do sumário volta com o rejeitar, e nenhum comentário some.
        no.kept.marks.containsAll(rejected.kept.marks) &&
        no.kept.comments == rejected.kept.comments &&
        yes.kept.comments == accepted.kept.comments;
    // Com alterações de antes, ou num arquivo que não nasceu deste motor
    // (muda só de ser regravado), compara-se com o de antes regravado.
    if (!read.whole.doc.tracked && kept(read.whole, read.whole)) return true;
    return kept(
      await done(path, accepted: true),
      await done(path, accepted: false),
    );
  }

  // Fora dos métodos: a função que vai ao isolate leva junto o que estiver em
  // volta dela, e o motor não vai.
  static Future<_Whole?> _read(String path) => Isolate.run(() {
    final xml = readOdtContent(path);
    return xml == null
        ? null
        : (doc: parseParagraphs(xml, anchors: {}), kept: keepsakes(xml));
  });

  static Future<_Read?> _plan(
    String path,
    List<Suggestion> wanted,
    List<String> others,
  ) => Isolate.run(() {
    final xml = readOdtContent(path);
    if (xml == null) return null;
    final doc = PendingDoc.parse(xml);
    final whole = (doc: doc.doc, kept: keepsakes(xml));
    // O estilo de cada novo, e o pedido que o quer.
    final styles = <String, int>{
      for (final s in wanted)
        if (s case SuggestInsert(:final style?, :final at)) style: at,
    };
    try {
      final from = styles.isEmpty
          ? null
          : stylesFor(path, styles.keys.toSet(), others);
      if (from?.unknown case final name?) {
        throw SuggestionRefused(
          styles[name]!,
          RefusedWhy.style,
          writingStyles(from!.own),
        );
      }
      final plan = planSuggestions(
        doc,
        wanted,
        styles: styles.keys.toSet(),
        stylesFrom: [
          for (final s in from?.sources ?? const <String>{})
            Uri.file(s).toString(),
        ],
      );
      return (whole: whole, plan: plan, no: null);
    } on SuggestionRefused catch (e) {
      return (whole: whole, plan: null, no: e);
    }
  });

  static Future<({String? ops, SuggestionRefused? no})> _remarks(
    String path,
    List<Remark> wanted,
  ) => Isolate.run(() {
    final xml = readOdtContent(path);
    if (xml == null) return (ops: null, no: null);
    try {
      return (ops: planRemarks(PendingDoc.parse(xml), wanted), no: null);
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
            _changes.allMatches(a).length == _changes.allMatches(b).length;
      });
}

final _changes = RegExp(r'<text:changed-region\s');

typedef _Copy = Future<String?> Function(String of, String? command);
typedef _Whole = ({ParaDoc doc, ({Set<String> marks, int comments}) kept});
typedef _Read = ({_Whole whole, SuggestionPlan? plan, SuggestionRefused? no});
