// O importador de projetos (Etapa 13, D-115): executa o plano que quem
// importa escolheu. É uma Unidade de Trabalho: guarda o `livro.json` de
// antes e cada arquivo que cria; se algo falha no meio, o livro volta ao de
// antes, e os arquivos novos vão para a `lixeira/` (nunca se apagam). Os
// originais só são lidos: o motor abre um DOCX ou um ODT de fora para
// converter (sem gravar nele), e o Markdown e o texto viram FODT pelo
// escritor (`fodt_writer.dart`), que o motor converte. O Dart nunca escreve
// ODT.
import 'dart:convert';
import 'dart:io';

import '../book/beats.dart';
import '../book/book.dart';
import '../book/book_controller.dart';
import '../book/book_io.dart';
import '../book/fodt_writer.dart';
import '../book/notes.dart';
import '../book/project_import.dart';
import '../book/snapshots.dart';
import 'workspace.dart';

class ProjectImporter {
  ProjectImporter(this.workspace);

  final Workspace workspace;
  BookController get _books => workspace.book;

  /// Os arquivos novos (relativos à pasta do livro) e os instantâneos novos.
  final _created = <String>[];
  final _snapshots = <(String id, Snapshot s)>[];
  final _newChapters = <String>[];

  Future<ProjectImportResult> run(List<ImportItem> items) async {
    final book = _books.book, dir = _books.dir;
    if (book == null || dir == null) {
      return (ok: false, newChapters: const <String>[]);
    }
    final before = jsonEncode(book.toJson());
    var ok = true;
    for (final item in items) {
      if (!await _one(book, dir, item)) {
        ok = false;
        break;
      }
    }
    if (ok && _books.commit()) {
      return (ok: true, newChapters: List.of(_newChapters));
    }
    _rollback(dir, before);
    return (ok: false, newChapters: const <String>[]);
  }

  void _rollback(String dir, String before) {
    _books.restore(before);
    for (final f in _created) {
      try {
        moveToTrash(dir, f);
      } on FileSystemException {
        // Fica onde está: fora do livro.json, não aparece.
      }
    }
    for (final (id, s) in _snapshots) {
      try {
        removeSnapshot(dir, id, s);
      } on FileSystemException {
        // O instantâneo "antes de importar" fica: não estraga nada.
      }
    }
  }

  String _read(ImportItem item) => File(item.path).readAsStringSync();

  /// O FODT de um arquivo de texto: o Markdown pelo escritor, o `.txt` como
  /// parágrafos. As ligações `[[Nome]]` acham as notas do livro.
  String _fodtOf(ImportItem item, Book book, {String? text}) {
    final t = text ?? _read(item);
    if (item.path.endsWith('.txt')) return plainTextToFodt(t);
    return markdownToFodt(t, link: (name) => _linkOf(book, name));
  }

  static String? _linkOf(Book book, String name) {
    final key = foldName(name);
    for (final n in book.notes) {
      if (n.names.any((x) => foldName(x) == key)) return quillNoteLink(n.id);
    }
    for (final c in book.chapters) {
      if (foldName(c.title) == key) return quillChapterLink(c.id);
    }
    return null;
  }

  /// Converte [item] em [file] (relativo): o de texto pelo FODT, o resto
  /// direto pelo motor. Anota o arquivo criado.
  Future<bool> _convert(
    ImportItem item,
    String dir,
    String file,
    Book book,
  ) async {
    final target = '$dir/$file';
    final ok = item.isText
        ? await _books.convertFodtTo(_fodtOf(item, book), target)
        : await _books.convertFileTo(item.path, target);
    if (File(target).existsSync()) _created.add(file);
    return ok;
  }

  String _titleOf(ImportItem item) {
    if (!item.path.endsWith('.md')) return item.stem;
    try {
      return firstHeading(_read(item)) ?? item.stem;
    } on FileSystemException {
      return item.stem;
    }
  }

  Set<String> get _taken => _created.toSet();

  Future<bool> _one(Book book, String dir, ImportItem item) async {
    try {
      switch (item.kind) {
        case ImportKind.skip:
          return true;
        case ImportKind.reference || ImportKind.draft:
          final reference = item.kind == ImportKind.reference;
          final title = _titleOf(item);
          final file = newLooseFile(
            dir,
            reference ? referencesDir : draftsDir,
            title,
            taken: _taken,
          );
          Directory('$dir/$file').parent.createSync(recursive: true);
          if (!await _convert(item, dir, file, book)) return false;
          (reference ? book.references : book.drafts).add(
            BookNode(
              id: newNodeId(book),
              kind: BookNodeKind.chapter,
              title: title,
              file: file,
            ),
          );
          return true;
        case ImportKind.chapters:
          final title = _titleOf(item);
          final file = newChapterFile(dir, title, taken: _taken);
          if (!await _convert(item, dir, file, book)) return false;
          book.nodes.add(
            BookNode(
              id: newNodeId(book),
              kind: BookNodeKind.chapter,
              title: title,
              file: file,
            ),
          );
          return true;
        case ImportKind.notes:
          return await _notes(book, dir, item);
        case ImportKind.beats:
          return await _beats(book, dir, item);
        case ImportKind.oldVersion:
          return await _oldVersion(book, dir, item);
      }
    } on FileSystemException {
      return false;
    }
  }

  /// Uma nota por título, do tipo escolhido no passo 2.
  Future<bool> _notes(Book book, String dir, ImportItem item) async {
    Directory('$dir/$notesDir').createSync(recursive: true);
    for (final n in splitNotes(_read(item))) {
      final file = newLooseFile(dir, notesDir, n.name, taken: _taken);
      final target = '$dir/$file';
      final ok = await _books.convertFodtTo(
        markdownToFodt(n.body, link: (name) => _linkOf(book, name)),
        target,
      );
      if (File(target).existsSync()) _created.add(file);
      if (!ok) return false;
      book.notes.add(
        BookNote(
          id: newNodeId(book),
          name: n.name,
          kind: item.titleKinds[n.name] ?? NoteKind.character,
          file: file,
        ),
      );
    }
    return true;
  }

  /// As batidas, ligadas aos capítulos pelo título (ou pelo número). Um
  /// capítulo que existe ganha antes um instantâneo "antes de importar";
  /// as batidas sem capítulo viram capítulos novos e vazios.
  Future<bool> _beats(Book book, String dir, ImportItem item) async {
    for (final g in parseBeats(_read(item))) {
      var chapter =
          matchChapter(book, title: g.title) ??
          matchChapter(book, number: g.number);
      if (chapter != null) {
        if (g.beats.isNotEmpty && !await _snapshotBefore(dir, chapter)) {
          return false;
        }
      } else {
        final file = newChapterFile(dir, g.title, taken: _taken);
        if (!await _books.convertFileTo('', '$dir/$file')) return false;
        _created.add(file);
        chapter = BookNode(
          id: newNodeId(book),
          kind: BookNodeKind.chapter,
          title: g.title,
          file: file,
        );
        book.nodes.add(chapter);
        _newChapters.add(g.title);
      }
      chapter.beats.addAll(g.beats);
    }
    return true;
  }

  Future<bool> _snapshotBefore(String dir, BookNode chapter) async {
    final s = await workspace.takeSnapshot(chapter, name: 'antes de importar');
    if (s == null) return false;
    _snapshots.add((chapter.id, s));
    return true;
  }

  /// A versão antiga vira um instantâneo do capítulo escolhido, com o nome
  /// do arquivo (D-081).
  Future<bool> _oldVersion(Book book, String dir, ImportItem item) async {
    final id = item.chapterId;
    if (id == null || book.findAny(id) == null) return false;
    final now = DateTime.now();
    final target = newSnapshotPath(dir, id, now);
    final ok = item.isText
        ? await _books.convertFodtTo(_fodtOf(item, book), target)
        : await _books.convertFileTo(item.path, target);
    if (!ok) {
      if (File(target).existsSync()) File(target).deleteSync();
      return false;
    }
    final words = (await countChapterWords([target]))[target]?.words ?? 0;
    _snapshots.add((
      id,
      recordSnapshot(dir, id, target, at: now, name: item.name, words: words),
    ));
    return true;
  }
}
