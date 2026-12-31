// O livro aberto (D-071). Facade, como o Workspace: o fichário e os comandos
// chamam estes métodos, e cada mudança grava o `livro.json` na hora (de
// forma atômica; ele é pequeno).
//
// Só um livro por vez. Os capítulos abrem como abas (D-054) pelo Workspace;
// o livro não guarda o texto de nenhum deles.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../document/document_controller.dart';
import '../document/style_patch.dart' show stylesOnly;
import '../document/templates.dart';
import '../files/lo_lock.dart';
import '../kit/quill_kit.dart';
import 'beats.dart' as beats;
import 'book.dart';
import 'book_io.dart';
import 'chapter_files.dart';
import 'docx_import.dart';
import 'fodt_writer.dart';
import 'goals.dart';
import 'notes.dart';
import 'word_count.dart';

/// Por que o livro não abriu.
enum BookError { missing, invalid, newerFormat, exists, writeFailed }

class BookException implements Exception {
  const BookException(this.error);
  final BookError error;
  @override
  String toString() => 'BookException($error)';
}

class BookController extends ChangeNotifier {
  BookController(this.kit, {this.locks}) : _convert = KitConverter(kit);

  final QuillKit kit;

  /// As travas do LibreOffice: um arquivo com a de outro perfil não é
  /// renomeado (alguém está com ele). null: sem olhar (os testes antigos).
  final LockInspector? locks;

  /// Um arquivo de capítulo mudou de nome (caminhos absolutos): quem guarda
  /// o caminho acompanha (a cópia de recuperação, D-073).
  void Function(String from, String to)? onFileRenamed;
  final KitConverter _convert;
  StreamSubscription<KitEvent>? _sub;

  Book? _book;
  String? _dir;

  /// O histórico das metas (D-083), lido ao abrir o livro. Null até a
  /// primeira contagem das palavras: antes dela, a base do dia sairia velha.
  GoalLog? _log;
  GoalLog? _pendingLog;

  /// A meta da sessão (só na memória) e as palavras de hoje quando ela foi
  /// posta.
  int? _sessionGoal;
  int _sessionStart = 0;

  /// O relógio (os testes trocam).
  DateTime Function() clock = DateTime.now;

  Book? get book => _book;

  /// A pasta do livro aberto.
  String? get dir => _dir;
  bool get isOpen => _book != null;

  /// Sobe a cada mudança do livro: a chave de memoização do fichário (D-037).
  int revision = 0;

  /// O caminho absoluto do capítulo [node].
  String? pathOf(BookNode node) =>
      node.file == null || _dir == null ? null : '$_dir/${node.file}';

  /// O capítulo cujo arquivo é [path]; null fora do livro.
  BookNode? chapterAt(String? path) {
    if (path == null || _book == null) return null;
    for (final c in _book!.chapters) {
      if (pathOf(c) == path) return c;
    }
    return null;
  }

  /// O documento do livro cujo arquivo é [path]: um capítulo, um rascunho,
  /// uma referência ou uma nota (D-113, D-114); null fora do livro. É o
  /// título da aba, a janela e a barra de estado (a classe 1: o livro é mais
  /// que a árvore).
  BookDoc? docAt(String? path) {
    final book = _book;
    if (path == null || book == null) return null;
    for (final c in book.chapters) {
      if (pathOf(c) == path) {
        return (kind: BookDocKind.chapter, id: c.id, title: c.title);
      }
    }
    for (final d in book.drafts) {
      if (pathOf(d) == path) {
        return (kind: BookDocKind.draft, id: d.id, title: d.title);
      }
    }
    for (final r in book.references) {
      if (pathOf(r) == path) {
        return (kind: BookDocKind.reference, id: r.id, title: r.title);
      }
    }
    for (final n in book.notes) {
      if ('$_dir/${n.file}' == path) {
        return (kind: BookDocKind.note, id: n.id, title: n.name);
      }
    }
    return null;
  }

  /// O capítulo, rascunho ou referência cujo arquivo é [path]: o que pode
  /// ter um instantâneo e batidas (a classe 1 dos instantâneos, D-081).
  BookNode? snapshotNodeAt(String? path) {
    final d = docAt(path);
    if (d == null) return null;
    if (d.kind != BookDocKind.note) return _book!.findAny(d.id);
    // A nota (D-114): os instantâneos só precisam do id, do título e do
    // arquivo, que a ficha tem.
    final n = _book!.notes.firstWhere((n) => n.id == d.id);
    return BookNode(
      id: n.id,
      kind: BookNodeKind.chapter,
      title: n.name,
      file: n.file,
    );
  }

  /// A referência fixa (D-113) cujo arquivo é [path]: o limite de abas não
  /// a descarrega.
  bool isPinned(String path) =>
      _book?.references.any((r) => r.pinned && pathOf(r) == path) ?? false;

  /// Abre o livro em [path] (a pasta ou o `livro.json`). Lança [BookException].
  /// Os arquivos se acertam com os títulos (D-100): primeiro os que sumiram
  /// voltam pelo número, depois os fechados que não batem são renomeados.
  /// [isBusy] diz os ocupados (uma aba aberta, uma cópia de recuperação),
  /// que ficam como estão.
  Future<Book> open(String path, {bool Function(String path)? isBusy}) async {
    final dir = bookDirOf(path);
    final Book book;
    try {
      final raw = File('$dir/$bookFileName');
      if (!raw.existsSync()) throw const BookException(BookError.missing);
      book = readBook(dir);
    } on FileSystemException {
      throw const BookException(BookError.missing);
    } on FormatException {
      throw const BookException(BookError.invalid);
    } on TypeError {
      throw const BookException(BookError.invalid);
    }
    _repairMissing(dir, book);
    _attach(dir, book);
    syncFileNames(isBusy: isBusy ?? (_) => false);
    unawaited(refreshWords());
    return book;
  }

  /// Os capítulos cujo arquivo sumiu apontam para o que tem o mesmo número
  /// (uma queda entre renomear o arquivo e gravar o `livro.json`).
  static void _repairMissing(String dir, Book book) {
    var repaired = false;
    for (final c in book.chapters) {
      final file = c.file;
      if (file == null || File('$dir/$file').existsSync()) continue;
      final found = findByNumber(dir, file);
      if (found == null) continue;
      c.file = found;
      repaired = true;
    }
    if (!repaired) return;
    try {
      writeBook(dir, book);
    } on FileSystemException {
      // O livro na memória já aponta certo; a próxima mudança grava.
    }
  }

  // ------------------------------- o arquivo segue o título (D-100) --

  /// Renomeia o arquivo do capítulo [node] para [to] (relativo à pasta do
  /// livro), junto com o `livro.json`. false: nada mudou (o destino existe,
  /// outro perfil está com o arquivo, ou o disco recusou).
  bool renameFile(BookNode node, String to) {
    final from = node.file;
    if (from == null) return false;
    if (from == to) return true;
    return _renameFiles([(node: node, from: from, to: to)]).isNotEmpty;
  }

  /// Renomeia os arquivos dos capítulos fechados que não batem com o título.
  /// [isBusy] recebe o caminho absoluto. Devolve os renomeados.
  List<FileRename> syncFileNames({required bool Function(String path) isBusy}) {
    final book = _book, dir = _dir;
    if (book == null || dir == null) return const [];
    return _renameFiles(pendingFileRenames(book, dir: dir, isBusy: isBusy));
  }

  /// A unidade de trabalho do arquivo: renomeia cada um (pulando o que não
  /// dá), troca o `node.file` e grava o `livro.json` uma vez. Se ele não
  /// gravar, tudo volta ao nome velho: o livro nunca aponta para um arquivo
  /// que não existe. Devolve os renomeados.
  List<FileRename> _renameFiles(List<FileRename> renames) {
    final book = _book, dir = _dir;
    if (book == null || dir == null || renames.isEmpty) return const [];
    final done = <FileRename>[];
    for (final r in renames) {
      final from = '$dir/${r.from}', to = '$dir/${r.to}';
      if (File(to).existsSync()) continue;
      // Uma trava nossa é velha e sai; a de outro perfil segura o arquivo.
      if (locks?.inspect(from) is LockedBy) continue;
      try {
        File(from).renameSync(to);
      } on FileSystemException {
        continue;
      }
      r.node.file = r.to;
      done.add(r);
    }
    if (done.isEmpty) return const [];
    try {
      writeBook(dir, book);
    } on FileSystemException {
      for (final r in done.reversed) {
        try {
          File('$dir/${r.to}').renameSync('$dir/${r.from}');
        } on FileSystemException {
          // Ficou com o nome novo: o reparo pelo número o acha ao abrir.
        }
        r.node.file = r.from;
      }
      return const [];
    }
    for (final r in done) {
      onFileRenamed?.call('$dir/${r.from}', '$dir/${r.to}');
    }
    _changed(save: false);
    return done;
  }

  /// Usa [book], já gravado em [dir] (o importador).
  void adopt(String dir, Book book) {
    _attach(dir, book);
    unawaited(refreshWords());
  }

  void _attach(String dir, Book book) {
    _book = book;
    _dir = dir;
    _log = null;
    _pendingLog = GoalLog.read(dir);
    _sessionGoal = null;
    _sub ??= kit.events.listen(_onKit);
    _changed(save: false);
  }

  void close() {
    _book = null;
    _dir = null;
    _log = _pendingLog = null;
    _sessionGoal = null;
    _changed(save: false);
  }

  /// Um livro novo, [title], na pasta [dir], com um capítulo vazio
  /// [firstChapter]. Lança [BookException].
  Future<Book> create(
    String dir,
    String title, {
    required String firstChapter,
  }) async {
    try {
      createBookDir(dir);
    } on FileSystemException {
      throw const BookException(BookError.exists);
    }
    final book = Book(title: title);
    final file = newChapterFile(dir, firstChapter);
    if (!await _convert.convert('', '$dir/$file', 'odt')) {
      throw const BookException(BookError.writeFailed);
    }
    book.nodes.add(
      BookNode(
        id: newNodeId(book),
        kind: BookNodeKind.chapter,
        title: firstChapter,
        file: file,
      ),
    );
    writeBook(dir, book);
    _attach(dir, book);
    _recordGoals();
    return book;
  }

  void _onKit(KitEvent e) {
    // Salvar um capítulo do livro reconta as palavras dele.
    if (e is DocumentSaved && chapterAt(e.path) != null) {
      unawaited(refreshWords());
    }
  }

  /// Reconta as palavras dos capítulos cujo arquivo mudou desde a última
  /// contagem (num isolate), e grava o livro se algo mudou.
  Future<void> refreshWords() async {
    final book = _book;
    if (book == null) return;
    final stale = staleChapters(book, _dir!);
    if (stale.isEmpty) {
      if (_recordGoals()) _changed(save: false);
      return;
    }
    final counts = await countChapterWords(stale.keys.toList());
    if (_disposed || _book != book) return;
    final log = _log ?? _pendingLog;
    final rebased = applyCounts(stale, counts, log);
    if (rebased && log != null && _dir != null) {
      try {
        log.write(_dir!);
      } on FileSystemException {
        // Fica na memória; a próxima contagem tenta de novo.
      }
    }
    _recordGoals();
    _changed();
  }

  // ------------------------------------------------------------ as metas --

  /// Põe as palavras de hoje (pelo `livro.json`) no histórico e grava o
  /// `metas.json` se algo mudou. Devolve se o histórico mudou.
  bool _recordGoals() {
    final book = _book, dir = _dir;
    final log = _log ?? _pendingLog;
    if (book == null || dir == null || log == null) return false;
    final first = _log == null;
    _log = log;
    final changed = recordDay(book, log, clock());
    if (changed) {
      try {
        log.write(dir);
      } on FileSystemException {
        // Fica na memória; a próxima contagem tenta de novo.
      }
    }
    return changed || first;
  }

  /// O histórico; null antes da primeira contagem do livro aberto.
  GoalLog? get goalLog => _log;

  /// As palavras escritas hoje, com o capítulo [liveId] pelas [liveWords]
  /// (o que o motor conta agora). Null antes da primeira contagem.
  int? writtenToday({String? liveId, int? liveWords}) {
    final book = _book, log = _log;
    if (book == null || log == null) return null;
    // Passou da meia-noite com o livro aberto: um dia novo.
    if (log.baseDay != dayKey(clock())) _recordGoals();
    return log.written(book, liveId: liveId, liveWords: liveWords);
  }

  /// A meta da sessão (só na memória, D-083).
  int? get sessionGoal => _sessionGoal;

  /// As palavras desta sessão: as de hoje menos as de quando a meta foi posta.
  int? sessionWritten(int? today) => today == null || _sessionGoal == null
      ? null
      : (today - _sessionStart < 0 ? 0 : today - _sessionStart);

  /// Troca as metas do livro e a da sessão. [today] são as palavras de hoje
  /// agora: a sessão começa nelas quando a meta dela muda.
  void setGoals(BookGoals goals, {int? session, int today = 0}) {
    final book = _book;
    if (book == null) return;
    if (session != _sessionGoal) {
      _sessionGoal = session;
      _sessionStart = today;
    }
    book.goals = goals;
    _changed();
  }

  /// Um capítulo novo e vazio [title], depois de [afterId] (na mesma parte),
  /// ou no fim de [partId], ou no fim do livro. Devolve o capítulo.
  Future<BookNode> addChapter(
    String title, {
    String? afterId,
    String? partId,
  }) => addChapterFrom('', title, afterId: afterId, partId: partId);

  /// Um capítulo novo [title] com o texto de [source] (um arquivo que o
  /// motor abre, como o resto de um capítulo dividido; vazio: um documento
  /// novo), no lugar de [addChapter].
  Future<BookNode> addChapterFrom(
    String source,
    String title, {
    String? afterId,
    String? partId,
  }) async {
    final book = _book!, dir = _dir!;
    final file = newChapterFile(dir, title);
    // Vazio, nasce dos estilos do livro (D-093, D-117).
    final ok = source.isEmpty
        ? await _convertNew('$dir/$file')
        : await _convert.convert(source, '$dir/$file', 'odt');
    if (!ok) throw const BookException(BookError.writeFailed);
    final node = BookNode(
      id: newNodeId(book),
      kind: BookNodeKind.chapter,
      title: title,
      file: file,
    );
    // Vazio, entra na base das metas com zero; com texto (dividido), com o
    // que tiver na primeira contagem.
    if (source.isEmpty && _log != null) {
      _log!.base[node.id] = 0;
      try {
        _log!.write(dir);
      } on FileSystemException {
        // A base fica na memória.
      }
    }
    _insert(node, afterId: afterId, partId: partId);
    return node;
  }

  /// Uma parte nova [title], depois de [afterId] no primeiro nível.
  BookNode addPart(String title, {String? afterId}) {
    final node = BookNode(
      id: newNodeId(_book!),
      kind: BookNodeKind.part,
      title: title,
    );
    final top = afterId == null ? null : _topLevelOf(afterId);
    _insert(node, afterId: top);
    return node;
  }

  String? _topLevelOf(String id) => _book!.parentOf(id)?.id ?? id;

  void _insert(BookNode node, {String? afterId, String? partId}) {
    final book = _book!;
    if (afterId != null) {
      final found = book.find(afterId);
      if (found != null && !(node.isPart && !identical(found.$2, book.nodes))) {
        final (after, list) = found;
        list.insert(list.indexOf(after) + 1, node);
        _changed();
        return;
      }
    }
    final part = partId == null ? null : book.find(partId)?.$1;
    (part != null && part.isPart && !node.isPart ? part.children : book.nodes)
        .add(node);
    _changed();
  }

  void rename(String id, String title) {
    final n = _book?.findAny(id);
    if (n == null || title.trim().isEmpty || n.title == title.trim()) return;
    n.title = title.trim();
    _changed();
  }

  void setStatus(String id, ChapterStatus status) {
    final n = _book?.find(id)?.$1;
    if (n == null || n.status == status) return;
    n.status = status;
    _changed();
  }

  void setLabel(String id, int? label) {
    final n = _book?.find(id)?.$1;
    if (n == null || n.label == label) return;
    n.label = label;
    _changed();
  }

  void setSynopsis(String id, String synopsis) {
    final n = _book?.findAny(id);
    if (n == null || n.synopsis == synopsis) return;
    n.synopsis = synopsis;
    _changed();
  }

  /// Move [id] para a posição [index] de [partId] (null: o primeiro nível).
  /// Uma parte só vai para o primeiro nível.
  void move(String id, {String? partId, required int index}) {
    final book = _book;
    final found = book?.find(id);
    if (book == null || found == null) return;
    final (node, from) = found;
    final target = partId == null ? book.nodes : book.find(partId)?.$1.children;
    if (target == null ||
        (node.isPart && partId != null) ||
        node.id == partId) {
      return;
    }
    final old = from.indexOf(node);
    from.removeAt(old);
    var i = index;
    if (identical(from, target) && old < i) i--;
    target.insert(i.clamp(0, target.length), node);
    _changed();
  }

  /// Um passo para cima ou para baixo (Alt+setas, D-071). Na ponta de uma
  /// parte, o capítulo sai dela; ao passar por uma parte, entra nela.
  void nudge(String id, {required bool up}) {
    final book = _book;
    final found = book?.find(id);
    if (book == null || found == null) return;
    final (node, list) = found;
    final i = list.indexOf(node);
    final parent = book.parentOf(id);
    if (up) {
      if (i > 0) {
        final prev = list[i - 1];
        if (!node.isPart && prev.isPart) {
          move(id, partId: prev.id, index: prev.children.length);
        } else {
          move(id, partId: parent?.id, index: i - 1);
        }
      } else if (parent != null) {
        move(id, index: book.nodes.indexOf(parent));
      }
    } else {
      if (i < list.length - 1) {
        final next = list[i + 1];
        if (!node.isPart && next.isPart) {
          move(id, partId: next.id, index: 0);
        } else {
          move(id, partId: parent?.id, index: i + 2);
        }
      } else if (parent != null) {
        move(id, index: book.nodes.indexOf(parent) + 1);
      }
    }
  }

  /// Tira [id] do livro: o arquivo do capítulo vai para a `lixeira/`. Uma
  /// parte sai sozinha, e os capítulos dela ficam no lugar dela. Vale
  /// também para um rascunho e uma referência (D-113).
  void remove(String id) {
    final book = _book, dir = _dir;
    if (book == null || dir == null) return;
    for (final list in [book.drafts, book.references]) {
      final i = list.indexWhere((n) => n.id == id);
      if (i < 0) continue;
      final node = list.removeAt(i);
      if (node.file != null) {
        try {
          moveToTrash(dir, node.file!);
        } on FileSystemException {
          // Sai do livro mesmo assim; o arquivo fica onde estava.
        }
      }
      _changed();
      return;
    }
    final found = book.find(id);
    if (found == null) return;
    final (node, list) = found;
    final i = list.indexOf(node);
    list.removeAt(i);
    if (node.isPart) {
      list.insertAll(i, node.children);
    } else if (node.file != null) {
      try {
        moveToTrash(dir, node.file!);
      } on FileSystemException {
        // O arquivo some do livro mesmo assim; ele fica onde estava.
      }
    }
    _changed();
  }

  // ------------------------------- os rascunhos e a referência (D-113) --

  /// Um rascunho novo e vazio [title], em `rascunhos/` (do modelo de
  /// estilos do livro, se ele tem, D-093). Lança [BookException].
  Future<BookNode> addDraft(String title) =>
      _addLoose(draftsDir, title, _book!.drafts);

  /// Uma referência nova e vazia [title], em `referencia/`.
  Future<BookNode> addReference(String title) =>
      _addLoose(referencesDir, title, _book!.references);

  Future<BookNode> _addLoose(
    String folder,
    String title,
    List<BookNode> list,
  ) async {
    final book = _book!, dir = _dir!;
    Directory('$dir/$folder').createSync(recursive: true);
    final file = newLooseFile(dir, folder, title);
    if (!await _convertNew('$dir/$file')) {
      throw const BookException(BookError.writeFailed);
    }
    final node = BookNode(
      id: newNodeId(book),
      kind: BookNodeKind.chapter,
      title: title.trim(),
      file: file,
    );
    list.add(node);
    _changed();
    return node;
  }

  /// Marca ou desmarca a referência [id] como fixa (abre com o livro).
  void setPinned(String id, bool pinned) {
    final r = _book?.references.where((r) => r.id == id).firstOrNull;
    if (r == null || r.pinned == pinned) return;
    r.pinned = pinned;
    _changed();
  }

  /// Os arquivos de [promote] (relativos): de onde, para onde. Não mexe em
  /// nada; o Workspace os usa para fechar e reabrir as abas.
  ({String draftTo, String? chapterTo})? promotePlan(
    String draftId, {
    String? replaceId,
  }) {
    final book = _book, dir = _dir;
    final draft = book?.drafts.where((d) => d.id == draftId).firstOrNull;
    if (book == null || dir == null || draft?.file == null) return null;
    if (replaceId == null) {
      return (draftTo: newChapterFile(dir, draft!.title), chapterTo: null);
    }
    final chapter = book.find(replaceId)?.$1;
    final file = chapter?.file;
    if (chapter == null || chapter.isPart || file == null) return null;
    final number = numberedFile.firstMatch(file.split('/').last)?[1];
    return (
      draftTo: number == null
          ? newChapterFile(dir, draft!.title)
          : chapterFileName(number, draft!.title),
      chapterTo: newLooseFile(dir, draftsDir, chapter.title),
    );
  }

  /// Promove o rascunho [draftId] a capítulo (D-113, a Unidade de
  /// Trabalho): o arquivo vai para `capitulos/NNN-slug.odt`, o nó entra na
  /// árvore depois de [afterId] (ou no fim de [partId], ou do livro) com as
  /// batidas, e o `livro.json` grava uma vez. Com [replaceId], é a troca: o
  /// capítulo vira rascunho e o rascunho toma o lugar (e o número) dele. Se
  /// o `livro.json` não grava, os arquivos e as listas voltam, e devolve
  /// false. O capítulo novo entra na base das metas com o que já tem (D-083):
  /// a meta de hoje não pula.
  bool promoteDraft(
    String draftId, {
    String? afterId,
    String? partId,
    String? replaceId,
  }) {
    final book = _book, dir = _dir;
    final plan = promotePlan(draftId, replaceId: replaceId);
    if (book == null || dir == null || plan == null) return false;
    final draft = book.drafts.firstWhere((d) => d.id == draftId);
    final draftFrom = draft.file!;
    final draftIndex = book.drafts.indexOf(draft);
    final replaced = replaceId == null ? null : book.find(replaceId);
    final chapterFrom = replaced?.$1.file;
    final moves = <(String, String)>[];
    bool move(String from, String to) {
      if (File('$dir/$to').existsSync()) return false;
      try {
        Directory('$dir/$to').parent.createSync(recursive: true);
        File('$dir/$from').renameSync('$dir/$to');
      } on FileSystemException {
        return false;
      }
      moves.add((from, to));
      return true;
    }

    void undoMoves() {
      for (final (from, to) in moves.reversed) {
        try {
          File('$dir/$to').renameSync('$dir/$from');
        } on FileSystemException {
          // Fica no nome novo; o livro.json velho aponta para o velho.
        }
      }
    }

    // O capítulo sai primeiro (a troca), para o rascunho poder entrar.
    if (replaced != null &&
        (chapterFrom == null || !move(chapterFrom, plan.chapterTo!))) {
      undoMoves();
      return false;
    }
    if (!move(draftFrom, plan.draftTo)) {
      undoMoves();
      return false;
    }
    // As listas.
    book.drafts.removeAt(draftIndex);
    draft.file = plan.draftTo;
    int? replacedAt;
    if (replaced != null) {
      final (chapter, list) = replaced;
      replacedAt = list.indexOf(chapter);
      list[replacedAt] = draft;
      chapter.file = plan.chapterTo;
      book.drafts.insert(draftIndex, chapter);
    } else {
      _place(book, draft, afterId: afterId, partId: partId);
    }
    try {
      writeBook(dir, book);
    } on FileSystemException {
      // Desfaz as listas e os arquivos: o livro fica como antes.
      if (replaced != null) {
        final (chapter, list) = replaced;
        book.drafts.remove(chapter);
        chapter.file = chapterFrom;
        list[replacedAt!] = chapter;
      } else {
        book.find(draft.id)?.$2.remove(draft);
      }
      draft.file = draftFrom;
      book.drafts.insert(draftIndex, draft);
      undoMoves();
      return false;
    }
    for (final (from, to) in moves) {
      onFileRenamed?.call('$dir/$from', '$dir/$to');
    }
    _recordGoals();
    _changed(save: false);
    return true;
  }

  /// "Mover para rascunhos" (D-113): o capítulo [id] sai da árvore (e do
  /// compilar, da busca e das metas) e vai para `rascunhos/`, sem número. A
  /// mesma Unidade de Trabalho do [promoteDraft].
  bool demoteChapter(String id) {
    final book = _book, dir = _dir;
    final found = book?.find(id);
    if (book == null || dir == null || found == null) return false;
    final (chapter, list) = found;
    final from = chapter.file;
    if (chapter.isPart || from == null) return false;
    final to = demotePlan(id)!;
    try {
      Directory('$dir/$draftsDir').createSync(recursive: true);
      File('$dir/$from').renameSync('$dir/$to');
    } on FileSystemException {
      return false;
    }
    final at = list.indexOf(chapter);
    list.removeAt(at);
    chapter.file = to;
    book.drafts.add(chapter);
    try {
      writeBook(dir, book);
    } on FileSystemException {
      book.drafts.remove(chapter);
      chapter.file = from;
      list.insert(at, chapter);
      try {
        File('$dir/$to').renameSync('$dir/$from');
      } on FileSystemException {
        // Fica em rascunhos/; o reparo pelo número não o acha.
      }
      return false;
    }
    onFileRenamed?.call('$dir/$from', '$dir/$to');
    _changed(save: false);
    return true;
  }

  /// O arquivo do capítulo [id] em `rascunhos/`, se ele for rebaixado.
  String? demotePlan(String id) {
    final chapter = _book?.find(id)?.$1;
    if (chapter == null || _dir == null) return null;
    return newLooseFile(_dir!, draftsDir, chapter.title);
  }

  /// Põe [node] na árvore depois de [afterId] (na lista dele), ou no fim de
  /// [partId], ou no fim do livro. Não grava.
  static void _place(
    Book book,
    BookNode node, {
    String? afterId,
    String? partId,
  }) {
    if (afterId != null) {
      final found = book.find(afterId);
      if (found != null) {
        final (after, list) = found;
        if (after.isPart) {
          book.nodes.insert(book.nodes.indexOf(after) + 1, node);
        } else {
          list.insert(list.indexOf(after) + 1, node);
        }
        return;
      }
    }
    final part = partId == null ? null : book.find(partId)?.$1;
    (part != null && part.isPart ? part.children : book.nodes).add(node);
  }

  // --------------------------------- as notas como documentos (D-114) --

  /// A ficha [id].
  BookNote? noteById(String id) =>
      _book?.notes.where((n) => n.id == id).firstOrNull;

  /// Uma nota nova [name], do tipo [kind]: o corpo é um ODT em `notas/`
  /// (o motor converte um FODT só com o título), e a ficha vai para o
  /// `livro.json`. Lança [BookException].
  Future<BookNote> createNote(
    String name,
    NoteKind kind, {
    List<String> aliases = const [],
    String text = '',
  }) async {
    final book = _book!, dir = _dir!;
    Directory('$dir/$notesDir').createSync(recursive: true);
    final file = newLooseFile(dir, notesDir, name);
    final fodt = text.trim().isEmpty
        ? titledFodt(name.trim())
        : markdownToFodt('# ${name.trim()}\n\n$text', link: linkOf);
    if (!await _convertFodt(fodt, '$dir/$file')) {
      throw const BookException(BookError.writeFailed);
    }
    final note = BookNote(
      id: newNodeId(book),
      name: name.trim(),
      kind: kind,
      aliases: aliases,
      file: file,
    );
    book.notes.add(note);
    _changed();
    return note;
  }

  /// O link `quill:` de um `[[Nome]]` deste livro; null: não é de ninguém.
  String? linkOf(String name) => switch (_book) {
    final book? => _linkTo(book, book.notes, name),
    _ => null,
  };

  static String? _linkTo(Book book, List<BookNote> notes, String name) {
    final key = foldName(name);
    for (final n in notes) {
      if (n.names.any((x) => foldName(x) == key)) return quillNoteLink(n.id);
    }
    for (final c in book.chapters) {
      if (foldName(c.title) == key) return quillChapterLink(c.id);
    }
    return null;
  }

  /// O motor converte o [fodt] em [target] (o importador de projetos,
  /// D-115). true: o arquivo existe.
  Future<bool> convertFodtTo(String fodt, String target) =>
      _convertFodt(fodt, target);

  /// O motor converte o arquivo [source] (um DOCX, um ODT; só lido) em
  /// [target], em ODT. [source] vazio: um documento novo (do modelo de
  /// estilos do livro, se ele tem).
  Future<bool> convertFileTo(String source, String target) async {
    Directory(target).parent.createSync(recursive: true);
    return await (source.isEmpty
            ? _convertNew(target)
            : _convert.convert(source, target, 'odt')) &&
        File(target).existsSync();
  }

  /// Um documento novo e vazio em [target], com os estilos do livro (D-117):
  /// o `estilos.ott`, se ele tem; senão, os estilos do primeiro capítulo (o
  /// motor o converte em FODT, sem abrir a aba, e o Dart tira o texto,
  /// `stylesOnly`). Sem nenhum dos dois, um documento em branco.
  Future<bool> _convertNew(String target) => convertNewIn(_dir, _book, target);

  /// O mesmo, para o livro [book] da pasta [dir], aberto ou não (um rascunho
  /// que veio do telefone, D-132).
  Future<bool> convertNewIn(String? dir, Book? book, String target) async {
    if (dir == null) return _convert.convert('', target, 'odt');
    final template = bookTemplatePath(dir);
    if (File(template).existsSync()) {
      return _convert.convert(template, target, 'odt');
    }
    final base = [
      for (final c in book?.chapters ?? const <BookNode>[])
        if (File('$dir/${c.file}').existsSync()) '$dir/${c.file}',
    ].firstOrNull;
    if (base == null) return _convert.convert('', target, 'odt');
    final tmp =
        '${DocumentController.copyDir}/${DocumentController.copyPrefixOfThisProcess}estilos-${_styleCopies++}';
    final full = File('$tmp.fodt'), styles = File('$tmp-estilos.fodt');
    try {
      Directory(DocumentController.copyDir).createSync(recursive: true);
      if (await _convert.convert(base, full.path, 'fodt')) {
        styles.writeAsStringSync(stylesOnly(full.readAsStringSync()));
        if (await _convert.convert(styles.path, target, 'odt')) return true;
      }
    } on FileSystemException {
      // Cai no documento em branco.
    } on FormatException {
      // O motor não deu um texto: o mesmo.
    } finally {
      for (final f in [full, styles]) {
        try {
          if (f.existsSync()) f.deleteSync();
        } on FileSystemException {
          // A limpeza do próximo início leva.
        }
      }
    }
    return _convert.convert('', target, 'odt');
  }

  int _styleCopies = 0;

  /// Grava o `livro.json` agora (o fim de uma Unidade de Trabalho que mexeu
  /// nas listas direto). false: o disco recusou.
  bool commit() {
    final book = _book, dir = _dir;
    if (book == null || dir == null) return false;
    try {
      writeBook(dir, book);
    } on FileSystemException {
      return false;
    }
    _recordGoals();
    _changed(save: false);
    return true;
  }

  /// O livro passa a ser o [next], com a [base] das metas de hoje (D-165): o fim
  /// de um plano de reorganização. false: o disco recusou, e fica o de antes.
  bool replaceTree(Book next, {Map<String, int>? base}) {
    final dir = _dir, old = _book;
    if (dir == null || old == null) return false;
    try {
      writeBook(dir, next);
    } on FileSystemException {
      return false;
    }
    _book = next;
    if (_log case final log? when base != null) {
      log.base
        ..clear()
        ..addAll(base);
      try {
        log.write(dir);
      } on FileSystemException {
        // Fica na memória; a próxima contagem tenta de novo.
      }
    }
    _changed(save: false);
    return true;
  }

  /// As batidas do capítulo ou rascunho [id] passam a ser [next].
  bool setBeats(String id, List<Beat> next) {
    final n = _beatsOf(id);
    if (n == null) return false;
    n.beats
      ..clear()
      ..addAll(next);
    _changed();
    return true;
  }

  /// Volta o livro ao [json] de antes (o desfazer de uma Unidade de
  /// Trabalho que falhou): a memória e o arquivo.
  void restore(String json) {
    final dir = _dir;
    if (dir == null) return;
    final book = Book.fromJson(jsonDecode(json) as Map<String, Object?>);
    _book = book;
    try {
      writeBook(dir, book);
    } on FileSystemException {
      // O arquivo não mudou se não gravou: ele já era o de antes.
    }
    _changed(save: false);
  }

  /// O motor converte o [fodt] (gravado ao lado das cópias, e apagado
  /// depois) em [target]. O Dart nunca escreve ODT.
  Future<bool> _convertFodt(String fodt, String target) async {
    final tmp = File(
      '${DocumentController.copyDir}/'
      '${DocumentController.copyPrefixOfThisProcess}nota-${_fodtSerial++}.fodt',
    );
    try {
      tmp.writeAsStringSync(fodt, flush: true);
      return await _convert.convert(tmp.path, target, 'odt') &&
          File(target).existsSync();
    } on FileSystemException {
      return false;
    } finally {
      try {
        if (tmp.existsSync()) tmp.deleteSync();
      } on FileSystemException {
        // Sobra uma cópia na pasta das cópias; a limpeza dela a leva.
      }
    }
  }

  static int _fodtSerial = 0;

  /// O nome da nota [id] muda; o arquivo não (D-082).
  void renameNote(String id, String name) {
    final n = noteById(id);
    if (n == null || name.trim().isEmpty || n.name == name.trim()) return;
    n.name = name.trim();
    _changed();
  }

  void setNoteKind(String id, NoteKind kind) {
    final n = noteById(id);
    if (n == null || n.kind == kind) return;
    n.kind = kind;
    _changed();
  }

  void setNoteAliases(String id, List<String> aliases) {
    final n = noteById(id);
    final clean = [
      for (final a in aliases)
        if (a.trim().isNotEmpty) a.trim(),
    ];
    if (n == null || listEquals(n.aliases, clean)) return;
    n.aliases = clean;
    _changed();
  }

  /// Tira a ficha [id] do livro e manda o ODT para a `lixeira/`. Quem chama
  /// é o Workspace, que fecha a aba antes.
  void removeNote(String id) {
    final book = _book, dir = _dir;
    final n = noteById(id);
    if (book == null || dir == null || n == null) return;
    book.notes.remove(n);
    try {
      moveToTrash(dir, n.file);
    } on FileSystemException {
      // Sai do livro mesmo assim.
    }
    _changed();
  }

  /// A migração das notas em Markdown (D-114, a Unidade de Trabalho): cada
  /// `notas/*.md` vira um ODT (o FODT do escritor, convertido pelo motor,
  /// com os `[[Nome]]` como links `quill:`), a ficha vai para o
  /// `livro.json`, e o `.md` vai para a `lixeira/` (nunca se apaga). Uma
  /// nota que não converte fica em `.md`. Se o `livro.json` não grava,
  /// nenhum `.md` sai, e os ODT novos vão para a lixeira. Devolve os nomes
  /// das que ficaram em `.md`.
  Future<List<String>> migrateNotes() async {
    final book = _book, dir = _dir;
    if (book == null || dir == null) return const [];
    final folder = Directory('$dir/$notesDir');
    if (!folder.existsSync()) return const [];
    final mds = [
      for (final f in folder.listSync().whereType<File>())
        if (f.path.endsWith('.md') && !f.uri.pathSegments.last.startsWith('.'))
          f,
    ]..sort((a, b) => a.path.compareTo(b.path));
    if (mds.isEmpty) return const [];
    // Primeiro os ids e os arquivos de todas: as ligações precisam deles.
    final planned = <({String md, String text, BookNote note})>[];
    final ids = <String>{}, files = <String>{};
    final failed = <String>[];
    for (final f in mds) {
      final name = f.uri.pathSegments.last;
      final Note md;
      try {
        md = parseNote(name, f.readAsStringSync());
      } on Object {
        failed.add(name);
        continue;
      }
      var id = newNodeId(book);
      while (!ids.add(id)) {
        id = newNodeId(book);
      }
      final file = newLooseFile(dir, notesDir, md.name, taken: files);
      files.add(file);
      planned.add((
        md: name,
        text: md.body,
        note: BookNote(
          id: id,
          name: md.name,
          kind: md.kind,
          aliases: md.aliases,
          file: file,
        ),
      ));
    }
    final everyNote = [...book.notes, for (final p in planned) p.note];
    String? link(String name) => _linkTo(book, everyNote, name);

    final done = <({String md, String text, BookNote note})>[];
    for (final p in planned) {
      if (await _convertFodt(
        markdownToFodt(p.text, link: link),
        '$dir/${p.note.file}',
      )) {
        done.add(p);
      } else {
        failed.add(p.note.name);
      }
    }
    if (_disposed || _book != book || done.isEmpty) return failed;
    book.notes.addAll([for (final d in done) d.note]);
    try {
      writeBook(dir, book);
    } on FileSystemException {
      for (final d in done) {
        book.notes.remove(d.note);
        try {
          moveToTrash(dir, d.note.file);
        } on FileSystemException {
          // Fica em notas/; a próxima migração não o pisa (o nome tem -2).
        }
      }
      return [...failed, for (final d in done) d.note.name];
    }
    for (final d in done) {
      try {
        moveToTrash(dir, '$notesDir/${d.md}');
      } on FileSystemException {
        // O .md fica; abrir de novo o migraria de novo: o nome do ODT ganha
        // -2, e a ficha repetida aparece na lista.
      }
    }
    _changed(save: false);
    return failed;
  }

  // ------------------------------------------- as batidas (D-112) --
  //
  // As regras são as do `beats.dart` (puras); aqui cada mudança grava o
  // `livro.json` uma vez e sobe a `revision` (o fichário, o cartão, o
  // painel e a barra leem a contagem pela chave do memo, D-037). O campo
  // "Nova batida" não passa por aqui a cada tecla: só no Enter.

  /// O capítulo (ou rascunho) [id], se pode ter batidas.
  BookNode? _beatsOf(String id) {
    final n = _book?.findAny(id);
    return n == null || n.isPart ? null : n;
  }

  bool addBeat(String id, String text) {
    final n = _beatsOf(id);
    if (n == null || !beats.addBeat(n, text)) return false;
    _changed();
    return true;
  }

  void toggleBeat(String id, int i) {
    final n = _beatsOf(id);
    if (n != null && beats.toggleBeat(n, i)) _changed();
  }

  void editBeat(String id, int i, String text) {
    final n = _beatsOf(id);
    if (n != null && beats.editBeat(n, i, text)) _changed();
  }

  /// Tira a batida [i] e devolve o "Desfazer" (que a põe de volta no mesmo
  /// lugar); null se nada saiu. O Ctrl+Z é do motor, então o desfazer da
  /// batida é o botão da barra de aviso.
  VoidCallback? removeBeat(String id, int i) {
    final n = _beatsOf(id);
    final removed = n == null ? null : beats.removeBeat(n, i);
    if (removed == null) return null;
    _changed();
    return () {
      final back = _beatsOf(id);
      if (back == null) return;
      beats.insertBeat(back, i, removed);
      _changed();
    };
  }

  /// Alt+↑/↓: devolve a posição nova.
  int nudgeBeat(String id, int i, {required bool up}) {
    final n = _beatsOf(id);
    if (n == null) return i;
    final to = beats.nudgeBeat(n, i, up: up);
    if (to != i) _changed();
    return to;
  }

  /// O Roteiro: a batida [from] de [fromId] para a posição [to] de [toId].
  bool moveBeat(String fromId, int from, String toId, int to) {
    final book = _book;
    if (book == null ||
        !beats.moveBeat(book, fromId: fromId, from: from, toId: toId, to: to)) {
      return false;
    }
    _changed();
    return true;
  }

  void _changed({bool save = true}) {
    revision++;
    if (save && _book != null && _dir != null) {
      try {
        writeBook(_dir!, _book!);
      } on FileSystemException {
        // Sem gravar, o livro continua na memória; a próxima mudança tenta de novo.
      }
    }
    notifyListeners();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }
}
