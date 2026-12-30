// A IA sugere, o Quill marca (D-157). Nada entra no texto: cada mudança é uma
// alteração da Revisão, assinada pela IA, que a pessoa aceita ou rejeita.
//
// Unidade de Trabalho, com a mesma troca do telefone (`ChapterSwap`): o motor
// marca num arquivo ao lado, e a conferência é o próprio motor. Aceitas todas,
// o texto tem de ser o pedido; rejeitadas todas, o de antes. Senão, o capítulo
// não troca.
import 'dart:io';
import 'dart:isolate';

import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/odt_zip.dart';
import 'package:psito_quill_book/paragraphs.dart';

import '../book/docx_import.dart' show KitConverter;
import '../document/chapter_swap.dart';
import '../document/suggestions.dart';
import '../document/workspace.dart';
import '../files/lo_lock.dart';
import '../kit/lok/quill_macros.dart';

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
  Future<(AiWriteResult, int)> suggest(
    String dir,
    String id,
    String path,
    List<Suggestion> wanted, {
    required String program,
    required void Function() still,
  }) async {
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
    final read = await _plan(path, wanted);
    if (read == null) throw const NotNow();
    if (read.no case final no?) throw no;
    final plan = read.plan!;
    if (plan.count == 0) return (AiWriteResult.nothing, 0);

    final tmp = _desk.beside(path), work = <String>[tmp];
    // Uma cópia com todas as alterações aceitas ou rejeitadas, lida.
    Future<ParaDoc?> all(String of, {required bool accepted}) async {
      final to = '$tmp.${work.length}.odt';
      work.add(to);
      final ok = await _convert.convertWith(
        of,
        to,
        'odt',
        command: accepted
            ? '.uno:AcceptAllTrackedChanges'
            : '.uno:RejectAllTrackedChanges',
        args: '',
      );
      return ok ? _read(to) : null;
    }

    try {
      final size = File(path).statSync();
      final ran = await _convert.convertWith(
        path,
        tmp,
        'odt',
        command: quillMacro('Sugerir', [MacroOps(plan.ops)]),
        args: '',
        author: names().author(program),
      );
      if (!ran) return (AiWriteResult.notKept, 0);
      final yes = await all(tmp, accepted: true);
      final no = await all(tmp, accepted: false);
      if (yes == null || no == null) return (AiWriteResult.notKept, 0);
      bool kept(ParaDoc? accepted, ParaDoc? rejected) =>
          accepted != null &&
          rejected != null &&
          accepted.paras.length == read.doc.paras.length &&
          cameOut(plan.merge, accepted, yes) &&
          rejectsTo(rejected, no);
      // Com alterações de antes, ou num arquivo que não nasceu deste motor
      // (muda só de ser regravado), compara-se com o de antes regravado.
      if (read.doc.tracked || !kept(read.doc, read.doc)) {
        if (!kept(
          await all(path, accepted: true),
          await all(path, accepted: false),
        )) {
          return (AiWriteResult.notKept, 0);
        }
      }
      still();
      // Alguém gravou o capítulo enquanto o motor trabalhava.
      final now = File(path).statSync();
      if (now.modified != size.modified || now.size != size.size) {
        throw const NotNow();
      }
      await _desk.swap(dir, id, path, tmp);
      return (AiWriteResult.done, plan.count);
    } finally {
      work.forEach(ChapterSwap.delete);
    }
  }

  // Fora do `suggest`: a função que vai ao isolate leva junto o que estiver
  // em volta dela, e o motor não vai.
  static Future<ParaDoc?> _read(String path) =>
      Isolate.run(() => readParagraphs(path));

  static Future<({ParaDoc doc, SuggestionPlan? plan, SuggestionRefused? no})?>
  _plan(String path, List<Suggestion> wanted) => Isolate.run(() {
    final xml = readOdtContent(path);
    if (xml == null) return null;
    final doc = PendingDoc.parse(xml);
    try {
      return (doc: doc.doc, plan: planSuggestions(doc, wanted), no: null);
    } on SuggestionRefused catch (e) {
      return (doc: doc.doc, plan: null, no: e);
    }
  });
}
