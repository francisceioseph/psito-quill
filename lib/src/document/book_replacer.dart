// Substituir no livro inteiro (Etapa 14, D-120): o nome de um personagem em
// todos os capítulos, de uma vez.
//
// Unidade de Trabalho por capítulo: o instantâneo "antes", a troca feita pelo
// motor num arquivo ao lado (`convertWith`, sem abrir aba), a conferência
// dele, e só então a troca atômica do arquivo. O que falhar em qualquer passo
// fica como estava e volta na lista dos que não mudaram.
import 'dart:io';

import '../book/book.dart';
import '../book/book_search.dart';
import '../book/docx_import.dart' show KitConverter;
import '../diagnostics/diagnostic_log.dart';
import '../files/lo_lock.dart';
import 'fodt.dart' show searchPattern;
import 'search.dart';
import 'workspace.dart';

/// O que mudou: quantas ocorrências, em quantos capítulos, e os títulos dos
/// que ficaram como estavam.
typedef BookReplaceResult = ({int count, int chapters, List<String> failed});

class BookReplacer {
  BookReplacer(this.workspace);
  final Workspace workspace;

  /// Troca [q] por [replacement] no manuscrito (e, com [includeExtras], nos
  /// rascunhos e na referência). null: não começou (ocupado, a busca falhou,
  /// ou um capítulo aberto não salvou).
  Future<BookReplaceResult?> run(
    SearchQuery q,
    String replacement, {
    required String snapshotName,
    bool includeExtras = false,
  }) async {
    final doc = workspace.doc, book = workspace.book;
    if (!book.isOpen || doc.busy != null || q.text.trim().length < 2) {
      return null;
    }
    final found = await workspace.searchBook(q, includeExtras: includeExtras);
    if (found.failed || found.badPattern) return null;
    final targets = [
      for (final c in found.chapters)
        if (book.book?.findAny(c.id) case final node?)
          if (book.pathOf(node) case final path?)
            (node: node, path: path, before: c.total),
    ];
    // O texto que só está na aba entra no arquivo antes.
    final screen = doc.currentTab;
    for (final t in targets) {
      final tab = workspace.tabOf(t.path);
      if (tab == null || !doc.tabModified(tab)) continue;
      if (tab != doc.currentTab) doc.activateTab(tab);
      if (doc.readOnly || !await workspace.save()) return null;
    }
    if (screen != null && doc.tabs.contains(screen)) doc.activateTab(screen);

    return doc.whileWorking(() async {
      var count = 0, chapters = 0;
      final failed = <String>[];
      for (final t in targets) {
        final changed = await _one(
          t.node,
          t.path,
          t.before,
          q,
          replacement,
          snapshotName: snapshotName,
        );
        if (changed == 0) {
          failed.add(t.node.title);
        } else {
          count += changed;
          chapters++;
        }
      }
      await book.refreshWords();
      return (count: count, chapters: chapters, failed: failed);
    });
  }

  /// Quantas ocorrências mudaram no capítulo; 0: ele ficou como estava.
  Future<int> _one(
    BookNode node,
    String path,
    int before,
    SearchQuery q,
    String replacement, {
    required String snapshotName,
  }) async {
    final doc = workspace.doc;
    final tab = workspace.tabOf(path);
    // Aberto em outro programa: não é nosso para mudar.
    if (tab == null && workspace.locks.inspect(path) is LockedBy) return 0;
    if (await workspace.takeSnapshot(node, name: snapshotName) == null) {
      return 0;
    }
    var changed = 0;
    Future<bool> replace() async {
      final slash = path.lastIndexOf('/');
      final tmp =
          '${path.substring(0, slash)}/.troca-${path.substring(slash + 1)}';
      try {
        final ok = await KitConverter(doc.kit).convertWith(
          path,
          tmp,
          'odt',
          command: '.uno:ExecuteSearch',
          args: searchArgs(
            q,
            SearchCommand.replaceAll,
            replacement: replacement,
          ),
        );
        if (!ok) return false;
        final left = await _countIn(tmp, node.id, q);
        // null: o arquivo novo não se lê, e o velho fica.
        if (left == null) return false;
        // O texto novo pode conter o procurado ("Ana" por "Ana Ruiz"): aí o
        // que sobra não diz nada, e todas contam.
        final contains = searchPattern(q)?.hasMatch(replacement) ?? false;
        final n = contains || q.regex ? before : before - left;
        if (n <= 0) return false;
        File(tmp).renameSync(path);
        changed = n;
        return true;
      } on FileSystemException catch (e, stack) {
        diagnostics?.error(e, stack);
        return false;
      } finally {
        final f = File(tmp);
        if (f.existsSync()) f.deleteSync();
      }
    }

    if (tab == null) {
      await replace();
    } else {
      await doc.reloadTab(tab, path, between: replace);
    }
    return changed;
  }

  /// Quantas [q] há no ODT [path]; null se ele não se lê.
  Future<int?> _countIn(String path, String id, SearchQuery q) async {
    final r = await searchChapters(
      [(id: id, path: path, flat: false)],
      q,
      titles: const {},
      perChapter: 0,
    );
    return r.unread > 0 || r.badPattern ? null : r.total;
  }
}
