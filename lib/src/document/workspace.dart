// Os fluxos de arquivo: novo, abrir, salvar, salvar como, recentes e sair.
//
// Facade: junta o DocumentController (o motor), a trava do LibreOffice, os
// recentes e as janelas de arquivo. A UI só chama estes métodos; os comandos
// do CommandRegistry também.
import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';

import '../book/book.dart';
import '../book/book_controller.dart';
import '../book/book_io.dart';
import '../book/book_places.dart';
import '../book/notes.dart';
import '../book/project_import.dart';
import '../book/book_search.dart';
import '../book/chapter_cut.dart';
import '../book/chapter_files.dart';
import '../book/compile.dart';
import '../book/docx_import.dart' show KitConverter;
import '../book/snapshots.dart';
import '../diagnostics/diagnostic_log.dart';
import '../files/file_dialogs.dart';
import '../files/lo_lock.dart';
import '../files/open_folder.dart';
import '../files/recent_files.dart';
import '../files/save_target.dart';
import '../sync/phone_service.dart';
import '../kit/quill_kit.dart';
import '../ai/ai_service.dart';
import '../plugins/plugin_manager.dart';
import 'document_controller.dart';
import 'fodt.dart' show TextHit;
import 'outside_change.dart';
import 'search.dart';
import 'style_patch.dart' show stylesOnly;
import 'templates.dart';
import 'project_importer.dart';
import 'recovery.dart';

/// Por que dividir ou juntar capítulos não deu (D-079).
enum ChapterEditError {
  notInBook,
  nothingToSplit,
  noNext,
  nextModified,
  failed,
}

/// A resposta a "salvar as alterações?".
enum UnsavedChoice { save, discard, cancel }

/// A resposta a "salvar e renomear o arquivo?" (C5, D-100): salvar agora, ou
/// deixar o arquivo com o nome velho até a aba fechar.
enum RenameUnsavedChoice { save, later }

/// A resposta ao aviso de formato (C2): manter o formato do arquivo, salvar
/// uma cópia em ODT, ou não salvar.
enum ForeignFormatChoice { keep, useOdt, cancel }

/// Os textos das janelas de arquivo (vêm da l10n de quem chama).
class FileDialogLabels {
  const FileDialogLabels({
    required this.documents,
    required this.untitled,
    required this.formats,
    this.save = const SaveDialogText(
      title: 'Salvar como',
      accept: 'Salvar',
      cancel: 'Cancelar',
    ),
  });
  final String documents, untitled;
  final Map<DocFormat, String> formats;

  /// O título e os botões da janela de salvar do plugin (D-096).
  final SaveDialogText save;
}

class Workspace extends ChangeNotifier {
  Workspace({
    required this.doc,
    required this.recents,
    required this.dialogs,
    required this.locks,
  }) : book = BookController(doc.kit, locks: locks) {
    doc.addListener(_onDoc);
    // A cópia de recuperação acompanha o arquivo que mudou de nome (D-100).
    book.onFileRenamed = (from, to) => doc.recovery?.retarget(from, to);
    // A limpeza de uma vez dos capítulos que entraram antes da A3.
    recents.normalize(recentEntryFor);
    // A cópia de recuperação de um capítulo guarda "Livro — Capítulo".
    doc.recoveryTitle = (path) {
      final c = book.docAt(path);
      return c == null ? null : '${book.book!.title} — ${c.title}';
    };
    // A referência fixa não descarrega (D-113).
    doc.keepLoaded = book.isPinned;
  }

  // ------------------------------------------- a recuperação (D-073) --

  /// As cópias de uma sessão que caiu, para a tela inicial oferecer.
  List<RecoveryEntry> recoverable = const [];

  /// Lê as cópias que sobraram (ao abrir o Quill).
  void loadRecoverable() {
    recoverable = doc.recovery?.pending() ?? const [];
    notifyListeners();
  }

  /// Abre a cópia [e] como um documento novo (sem arquivo, modificado). Ela
  /// fica no disco até a aba ser salva ou fechada.
  void recover(RecoveryEntry e) {
    recoverable = [
      for (final r in recoverable)
        if (r != e) r,
    ];
    notifyListeners();
    // Uma trava velha ao lado da cópia (a sessão caiu com ela aberta).
    final verdict = locks.inspect(e.copy);
    doc.open(
      e.copy,
      recovered: e,
      lockOwner: verdict is LockedBy ? verdict.lock.owner : null,
    );
  }

  /// Apaga a cópia [e] de vez (a tela inicial pergunta antes).
  void discardRecovery(RecoveryEntry e) {
    doc.recovery?.delete(e.id);
    recoverable = [
      for (final r in recoverable)
        if (r != e) r,
    ];
    notifyListeners();
  }

  /// O livro aberto (Fase 3, D-071). Os capítulos abrem como abas.
  final BookController book;

  /// Os plugins instalados (D-122); null nas medições e em quase todo teste.
  PluginManager? plugins;

  /// A integração com IA (D-155); null nas medições e em quase todo teste.
  AiService? ai;

  /// O acerto com o telefone (D-129); null nas medições e nos testes.
  PhoneService? phone;

  final DocumentController doc;
  final RecentFiles recents;
  final FileDialogs dialogs;
  final LockInspector locks;

  /// A UI pergunta "salvar as alterações?". Sem ninguém para perguntar, não
  /// descarta nada: cancela.
  Future<UnsavedChoice> Function()? onUnsaved;

  /// A UI pergunta "salvar e renomear o arquivo?" ao renomear o capítulo
  /// [title], aberto e modificado (D-100). Sem ninguém para perguntar, deixa
  /// para depois: o título muda, e nada se perde.
  Future<RenameUnsavedChoice> Function(String title)? onRenameUnsaved;

  /// A UI avisa que salvar em [path] perde o que só o ODT guarda (C2). Sem
  /// ninguém para perguntar, salva no formato do nome: não perde trabalho.
  Future<ForeignFormatChoice> Function(String path)? onForeignFormat;

  /// Os arquivos que a pessoa mandou manter no formato deles, nesta sessão:
  /// o aviso vem uma vez por arquivo. Nada vai para o disco.
  final Set<String> _foreignFormatOk = {};

  /// Os textos das janelas (a UI põe aqui ao montar).
  FileDialogLabels labels = const FileDialogLabels(
    documents: 'Documentos',
    untitled: 'Sem título',
    formats: {},
  );

  /// Os caminhos pedidos ao motor, que entram nos recentes quando a aba
  /// deles abrir. Uma lista, e não um só: o motor responde depois, e um
  /// segundo "abrir" sem esperar não pode apagar o primeiro.
  final _pendingRecents = <String>[];
  String? _reopenAfterSave;

  /// O único jeito de pôr um arquivo nos recentes: de dentro de um livro,
  /// entra o livro (A3).
  void _addRecent(String path) => recents.add(recentEntryFor(path));

  /// O que outro programa mudou nos arquivos das abas (D-152).
  late final outside = OutsideChanges(this);
  DocTab? _seenTab;

  void _onDoc() {
    if (doc.currentTab != _seenTab &&
        doc.docStatus == DocStatus.open &&
        doc.busy == null) {
      _seenTab = doc.currentTab;
      // Só lê de novo: a pergunta fica para o salvar e para a volta do foco.
      unawaited(outside.check(mayAsk: false));
    }
    if (_pendingRecents.isEmpty) return;
    for (final path in [..._pendingRecents]) {
      final tab = doc.tabs.where((t) => doc.tabPath(t) == path).firstOrNull;
      // Sem a aba: o abrir falhou (o controlador a tira).
      final status = tab == null
          ? DocStatus.failed
          : tab == doc.currentTab
          ? doc.docStatus
          : tab.status;
      if (status == DocStatus.opening) continue;
      _pendingRecents.remove(path);
      if (status == DocStatus.open) {
        _addRecent(path);
      } else if (!File(path).existsSync()) {
        recents.remove(path);
      }
    }
  }

  /// Um documento novo, vazio, numa aba nova (D-054).
  Future<void> newDocument() async => doc.open('');

  // ----------------------------------------------------- os modelos (D-093) --

  static int _templateCopies = 0;
  String _templateCopy() =>
      '${DocumentController.copyDir}/${DocumentController.copyPrefixOfThisProcess}modelo-${_templateCopies++}';

  /// O do livro aberto primeiro, depois os da pasta de modelos.
  List<TemplateEntry> templates() => listTemplates(bookDir: book.dir);

  /// Um documento novo a partir de [template], numa aba nova, sem arquivo. O
  /// motor converte o modelo numa cópia: aberto direto, o `.ott` seria
  /// editado no lugar, com a trava ao lado dele (a sonda).
  Future<bool> newFromTemplate(String template) async {
    final copy = '${_templateCopy()}.odt';
    if (!await KitConverter(doc.kit).convert(template, copy, 'odt')) {
      return false;
    }
    doc.open(copy, asNew: true);
    return true;
  }

  /// Os estilos do documento da tela (sem o texto) viram o modelo [target].
  Future<bool> saveStylesAsTemplate(String target) async {
    if (!doc.isOpen) return false;
    final base = _templateCopy();
    final full = File('$base.fodt'), styles = File('$base-estilos.fodt');
    try {
      if (!await doc.exportTo(full.path, 'fodt')) return false;
      styles.writeAsStringSync(stylesOnly(full.readAsStringSync()));
      File(target).parent.createSync(recursive: true);
      return await KitConverter(doc.kit).convert(styles.path, target, 'ott');
    } on FileSystemException {
      return false;
    } finally {
      for (final f in [full, styles]) {
        try {
          if (f.existsSync()) f.deleteSync();
        } on FileSystemException {
          // A limpeza do próximo início leva.
        }
      }
    }
  }

  /// O `estilos.ott` do livro: os estilos do capítulo da tela. Os capítulos
  /// novos nascem dele.
  Future<bool> saveBookTemplate() async {
    final dir = book.dir;
    if (dir == null) return false;
    return saveStylesAsTemplate(bookTemplatePath(dir));
  }

  Future<void> openWithDialog() async {
    final path = await dialogs.pickOpen(label: labels.documents);
    if (path != null) _open(path);
  }

  /// Abre [path] (dos recentes, da linha de comando) numa aba nova. Um livro
  /// abre no fichário.
  Future<void> openPath(String path) async {
    if (isBookPath(path)) {
      await openBook(path);
    } else {
      _open(path);
    }
  }

  /// Abre o livro em [path]: fecha o que estava aberto (perguntando pelas
  /// abas dele), e abre o primeiro capítulo se nenhum documento está aberto.
  /// Devolve o erro, ou null.
  Future<BookError?> openBook(String path) async {
    final dir = bookDirOf(path);
    if (book.dir == dir) return null;
    if (book.isOpen && !await closeBook()) return null;
    try {
      await book.open(dir, isBusy: _chapterBusy());
    } on BookException catch (e) {
      if (e.error == BookError.missing) recents.remove(path);
      return e.error;
    }
    recents.add(dir);
    // A fixa abre antes, e o capítulo por último: a aba que abre ganha a
    // tela, e a da tela deve ser o capítulo.
    final hadDoc = doc.isOpen;
    _openPinned();
    if (!hadDoc) _openLastPlace();
    // As notas em Markdown viram documentos (D-114), uma vez.
    final failed = await book.migrateNotes();
    if (failed.isNotEmpty) onNotesMigrated?.call(failed);
    return null;
  }

  /// As notas que ficaram em `.md` na migração (D-114): o aviso diz quais.
  void Function(List<String> names)? onNotesMigrated;

  /// As referências fixas abrem com o livro (D-113), numa aba de fundo: o
  /// capítulo abre depois delas e fica na tela.
  void _openPinned() {
    final b = book.book;
    if (b == null) return;
    for (final r in b.references.where((r) => r.pinned)) {
      final path = book.pathOf(r);
      if (path != null && File(path).existsSync() && tabOf(path) == null) {
        _open(path);
      }
    }
  }

  /// O livro recém-criado ou importado: entra nos recentes e abre o primeiro
  /// capítulo.
  void adoptBook(String dir, Book created) {
    book.adopt(dir, created);
    recents.add(dir);
    _openFirstChapter();
  }

  /// Onde a pessoa parou em cada livro (D-119); null: não guarda.
  BookPlaces? places;

  /// O livro reabre no capítulo (ou no rascunho) em que a pessoa parou, com
  /// o cursor no ponto; sem lugar guardado, no primeiro capítulo.
  void _openLastPlace() {
    final place = places?.of(book.dir!);
    final node = place == null ? null : book.book?.findAny(place.id);
    final path = node == null || node.isPart ? null : book.pathOf(node);
    if (path == null || !File(path).existsSync()) {
      _openFirstChapter(force: true);
      return;
    }
    _open(path, at: place!.at);
  }

  /// Guarda o lugar: o capítulo ou o rascunho da tela; com outra coisa nela
  /// (a Bíblia, uma nota), o que esteve na tela por último.
  void _rememberPlace() {
    final dir = book.dir, b = book.book, places = this.places;
    if (places == null || dir == null || b == null) return;
    final byPath = {
      for (final n in [...b.chapters, ...b.drafts]) ?book.pathOf(n): n.id,
    };
    final tabs = [
      for (final t in doc.tabs)
        if (byPath.containsKey(doc.tabPath(t))) t,
    ]..sort((a, b) => b.lastUsed.compareTo(a.lastUsed));
    final tab = tabs.contains(doc.currentTab)
        ? doc.currentTab
        : tabs.firstOrNull;
    if (tab == null) return;
    final cursor = tab == doc.currentTab ? doc.cursor : tab.cursor;
    places.put(dir, (
      id: byPath[doc.tabPath(tab)]!,
      at: cursor == Rect.zero ? null : cursor.center,
    ));
  }

  void _openFirstChapter({bool force = false}) {
    if (doc.isOpen && !force) return;
    final first = book.book?.chapters.firstOrNull;
    if (first != null) openChapter(first);
  }

  // ------------------------- o arquivo do capítulo segue o título (D-100) --

  /// A aba com o arquivo [path], se há uma.
  DocTab? tabOf(String path) =>
      doc.tabs.where((t) => doc.tabPath(t) == path).firstOrNull;

  /// Quais arquivos não podem mudar de nome agora: os de uma aba, e os de
  /// uma cópia de recuperação de uma queda (recuperar e salvar criaria um
  /// arquivo fora do livro). As cópias são lidas uma vez por acerto, não uma
  /// vez por capítulo.
  bool Function(String path) _chapterBusy() {
    final crashed = {
      for (final e in doc.recovery?.pending() ?? const <RecoveryEntry>[])
        e.original,
    };
    return (path) => tabOf(path) != null || crashed.contains(path);
  }

  /// Os capítulos fechados cujo arquivo ficou com o nome velho (o "agora
  /// não", ou uma aba que estava aberta) acertam agora. O arquivo diferente
  /// do título é a própria marca: nada fica guardado no `livro.json`.
  void _syncChapterFiles() {
    if (book.isOpen) book.syncFileNames(isBusy: _chapterBusy());
  }

  /// Renomeia o capítulo [id] para [title], e o arquivo segue o título, com
  /// o mesmo número. O fichário chama este, nunca o `book.rename` direto: o
  /// capítulo pode estar aberto numa aba.
  /// - fechado: o arquivo muda na hora;
  /// - aberto e sem alterações: a aba fecha no motor, o arquivo muda e ela
  ///   reabre no lugar, com a rolagem e o cursor;
  /// - aberto e modificado: pergunta ([onRenameUnsaved]). Salvar faz o de
  ///   cima; "agora não" deixa o arquivo para quando a aba fechar.
  Future<void> renameChapter(String id, String title) async {
    book.rename(id, title);
    // Um rascunho e uma referência não têm número: o arquivo fica (D-113).
    final node = book.book?.find(id)?.$1, dir = book.dir;
    final file = node?.file;
    if (node == null || file == null || dir == null || doc.busy != null) {
      return;
    }
    final to = chapterFileFor(file, node.title, dir: dir);
    if (to == file) return;
    final tab = tabOf('$dir/$file');
    if (tab == null) {
      book.renameFile(node, to);
      return;
    }
    if (doc.tabModified(tab)) {
      final ask = onRenameUnsaved;
      final choice = ask == null
          ? RenameUnsavedChoice.later
          : await ask(node.title);
      if (choice == RenameUnsavedChoice.later) return;
      // Salvar é sempre o da tela.
      doc.activateTab(tab);
      if (!await save()) return;
    }
    await doc.reloadTab(
      tab,
      '$dir/$to',
      between: () async => book.renameFile(node, to),
    );
  }

  /// Tira o capítulo (ou a parte) [id] do livro. O fichário chama este,
  /// nunca o `book.remove` direto: a aba do capítulo fecha antes, perguntando
  /// se há alterações, para o arquivo não ir para a lixeira com o LibreOffice
  /// ainda nele (salvar a aba criaria um órfão em `capitulos/`). false: a
  /// pessoa cancelou, e nada saiu.
  Future<bool> removeChapter(String id) async {
    // Também um rascunho ou uma referência (a classe 1, D-113).
    final node = book.book?.findAny(id);
    if (node == null) return true;
    final path = book.pathOf(node);
    final tab = path == null ? null : tabOf(path);
    if (tab != null && !await closeTab(tab)) return false;
    book.remove(id);
    return true;
  }

  /// Abre o capítulo [node] do livro numa aba (ou só lhe dá a tela). Com
  /// [scene], leva o cursor a essa cena (D-079), agora ou quando a cópia do
  /// capítulo chegar.
  void openChapter(BookNode node, {int? scene}) {
    final path = book.pathOf(node);
    if (path == null) return;
    if (scene != null) doc.goToSceneWhenOpen(path, scene);
    _open(path);
    // Já aberto: a cópia da aba já está aqui.
    if (scene != null && doc.isOpen && doc.path == path) doc.takePendingScene();
  }

  /// Abre um documento do livro (um capítulo, um rascunho ou uma
  /// referência) numa aba, ou só lhe dá a tela.
  void openBookDoc(BookNode node) {
    final path = book.pathOf(node);
    if (path != null) _open(path);
  }

  /// Um rascunho novo [title] (D-113), do modelo de estilos do livro, aberto
  /// numa aba. null: o motor não gravou.
  Future<BookNode?> newDraft(String title) => _newLoose(book.addDraft, title);

  /// Uma referência nova [title] (D-113), aberta numa aba.
  Future<BookNode?> newReference(String title) =>
      _newLoose(book.addReference, title);

  Future<BookNode?> _newLoose(
    Future<BookNode> Function(String) add,
    String title,
  ) async {
    if (!book.isOpen || title.trim().isEmpty) return null;
    try {
      final node = await add(title);
      openBookDoc(node);
      return node;
    } on BookException {
      return null;
    }
  }

  /// Promove o rascunho [draftId] a capítulo (D-113). Facade, como o
  /// [renameChapter]: as abas do rascunho (e do capítulo trocado, com
  /// [replaceId]) fecham no motor, os arquivos mudam numa Unidade de
  /// Trabalho do livro, e as abas reabrem no lugar. Com alterações,
  /// pergunta ([onUnsaved]): salvar salva antes; cancelar cancela. false:
  /// nada mudou.
  Future<bool> promoteDraft(
    String draftId, {
    String? afterId,
    String? partId,
    String? replaceId,
  }) async {
    final dir = book.dir;
    final plan = book.promotePlan(draftId, replaceId: replaceId);
    if (dir == null || plan == null || doc.busy != null) return false;
    final draft = book.book!.findAny(draftId)!;
    final chapter = replaceId == null ? null : book.book!.find(replaceId)?.$1;
    final moves = [
      (from: book.pathOf(draft)!, to: '$dir/${plan.draftTo}'),
      if (chapter != null)
        (from: book.pathOf(chapter)!, to: '$dir/${plan.chapterTo}'),
    ];
    if (!await settleTabs([for (final m in moves) m.from])) return false;
    Future<bool> apply() async => book.promoteDraft(
      draftId,
      afterId: afterId,
      partId: partId,
      replaceId: replaceId,
    );
    return reloadAll(moves, apply);
  }

  /// "Mover para rascunhos" (D-113): o capítulo [id] sai da árvore. As
  /// mesmas abas e a mesma pergunta do [promoteDraft].
  Future<bool> demoteChapter(String id) async {
    final dir = book.dir, node = book.book?.find(id)?.$1;
    final to = book.demotePlan(id);
    final from = node == null ? null : book.pathOf(node);
    if (dir == null || to == null || from == null || doc.busy != null) {
      return false;
    }
    if (!await settleTabs([from])) return false;
    return reloadAll([
      (from: from, to: '$dir/$to'),
    ], () async => book.demoteChapter(id));
  }

  /// As abas de [paths] com alterações perguntam: salvar, descartar (a aba
  /// reabre do arquivo) ou cancelar. false: cancelou ou não salvou.
  Future<bool> settleTabs(List<String> paths) async {
    for (final p in paths) {
      final tab = tabOf(p);
      if (tab == null || !doc.tabModified(tab)) continue;
      doc.activateTab(tab);
      final ask = onUnsaved;
      final choice = ask == null ? UnsavedChoice.save : await ask();
      if (choice == UnsavedChoice.cancel) return false;
      if (choice == UnsavedChoice.save && !await save()) return false;
    }
    return true;
  }

  /// Fecha no motor as abas dos [moves] (uma dentro da outra), roda o
  /// [apply] com os arquivos soltos e as reabre no caminho novo. Se o
  /// [apply] falha, todas ficam no caminho velho. O [hold] é o do
  /// [DocumentController.reloadTab].
  Future<bool> reloadAll(
    List<({String from, String to})> moves,
    Future<bool> Function() apply, {
    bool hold = false,
  }) {
    Future<bool> step(int i) {
      if (i == moves.length) return apply();
      final tab = tabOf(moves[i].from);
      if (tab == null) return step(i + 1);
      return doc.reloadTab(
        tab,
        moves[i].to,
        between: () => step(i + 1),
        hold: hold,
      );
    }

    return step(0);
  }

  /// A árvore ou os textos do livro mudaram de uma vez (D-165): os arquivos
  /// seguem os títulos, e as palavras se contam de novo.
  Future<void> structureChanged() async {
    _syncChapterFiles();
    await book.refreshWords();
    snapshotsChanged();
  }

  /// Uma nota nova [name] (D-114), aberta numa aba. null: o motor não
  /// gravou.
  Future<BookNote?> newNote(String name, NoteKind kind) async {
    if (!book.isOpen || name.trim().isEmpty) return null;
    try {
      final note = await book.createNote(name, kind);
      openNote(note);
      return note;
    } on BookException {
      return null;
    }
  }

  /// Manda a nota [id] para a lixeira (D-114): a aba fecha antes,
  /// perguntando se há alterações. false: a pessoa cancelou.
  Future<bool> removeNote(String id) async {
    final note = book.noteById(id), dir = book.dir;
    if (note == null || dir == null) return true;
    final tab = tabOf('$dir/${note.file}');
    if (tab != null && !await closeTab(tab)) return false;
    book.removeNote(id);
    return true;
  }

  /// Uma ligação `quill:` (D-114, o caminho (a) da sonda e13-link): abre a
  /// nota ou o capítulo numa aba, sem perguntar. false: o link não é do
  /// Quill, ou o que ele aponta não existe mais (nada abre).
  bool openQuillLink(String url) {
    final link = parseQuillLink(url), b = book.book;
    if (link == null || b == null) return false;
    if (link.kind == 'nota') {
      final note = book.noteById(link.id);
      if (note == null) return false;
      openNote(note);
      return true;
    }
    final node = b.findAny(link.id);
    if (node == null || node.isPart) return false;
    openBookDoc(node);
    return true;
  }

  /// De onde ler um documento do livro agora: o da tela pela cópia da
  /// busca (com o que não foi salvo), uma aba de fundo modificada pela
  /// cópia de recuperação, o resto pelo arquivo.
  Future<DocSource> _sourceOf(String path) async {
    if (doc.isOpen && doc.path == path) {
      final copy = await doc.searchCopy();
      if (copy != null) return (path: copy, flat: true);
    }
    return (path: doc.backgroundCopyOf(path) ?? path, flat: false);
  }

  /// "Aparece em" (D-114): os capítulos que citam a nota [id] pelo nome ou
  /// por um apelido, num isolate, pedido quando a ficha abre.
  Future<List<BookNode>> appearancesOf(String id) async {
    final b = book.book, note = book.noteById(id);
    if (b == null || note == null) return const [];
    final sources = <String, DocSource>{
      for (final c in b.chapters)
        if (book.pathOf(c) case final p?) c.id: await _sourceOf(p),
    };
    final ids = await noteAppearances(note, sources);
    return [
      for (final c in b.chapters)
        if (ids.contains(c.id)) c,
    ];
  }

  /// "Citada por" (D-114): os ids das notas e das referências que ligam à
  /// nota [id] por um link `quill:`, num isolate.
  Future<List<String>> citationsOf(String id) async {
    final b = book.book, dir = book.dir;
    if (b == null || dir == null) return const [];
    final sources = <String, DocSource>{
      for (final n in b.notes)
        if (n.id != id) n.id: await _sourceOf('$dir/${n.file}'),
      for (final r in b.references)
        if (book.pathOf(r) case final p?) r.id: await _sourceOf(p),
    };
    return noteCitations(id, sources);
  }

  /// A busca nas notas (D-114): pelo nome, pelos apelidos e pelo texto do
  /// ODT, num isolate. Quem pede usa o `NoteSearchRunner` (a última
  /// pergunta vale).
  Future<List<String>> searchNotes(String query) async {
    final b = book.book, dir = book.dir;
    if (b == null || dir == null) return const [];
    return searchNotesIn(query, List.of(b.notes), dir);
  }

  /// Importa um projeto de fora (D-115): o plano [items], que quem importa
  /// escolheu. Uma Unidade de Trabalho (o `ProjectImporter`): se falha no
  /// meio, o livro fica como antes.
  Future<ProjectImportResult> importProject(List<ImportItem> items) async {
    final r = await ProjectImporter(this).run(items);
    if (r.ok) unawaited(book.refreshWords());
    return r;
  }

  /// Abre a nota [note] do livro numa aba (D-114): o corpo é um ODT em
  /// `notas/`, aberto como um capítulo.
  void openNote(BookNote note) {
    final dir = book.dir;
    if (dir == null) return;
    _open('$dir/${note.file}');
  }

  // -------------------------------------- a busca no livro (Etapa 6) --

  /// Acha [q] em todos os capítulos do livro (D-080). O capítulo da tela vale
  /// o do motor (a cópia do Localizar); uma aba de fundo com
  /// alterações, a última cópia de recuperação dela; os outros, o arquivo.
  /// Com [skipCurrent] (a busca única, que já mostra o da tela), o capítulo
  /// da tela fica de fora.
  Future<BookSearchResult> searchBook(
    SearchQuery q, {
    bool skipCurrent = false,
    bool includeExtras = false,
  }) async {
    final b = book.book;
    if (b == null || q.text.trim().length < 2) return BookSearchResult.empty;
    final sources = <ChapterSource>[];
    final titles = <String, String>{};
    // Só o manuscrito; "Também rascunhos e referência" (D-113) os soma.
    for (final node in [
      ...b.chapters,
      if (includeExtras) ...[...b.drafts, ...b.references],
    ]) {
      final path = book.pathOf(node);
      if (path == null) continue;
      titles[node.id] = node.title;
      // A busca única já mostra o capítulo da tela (o searchText): uma
      // segunda cópia do motor seria desperdício (A4).
      if (skipCurrent && doc.isOpen && doc.path == path) continue;
      sources.add(await _readableSource(node.id, path));
    }
    return searchChapters(sources, q, titles: titles);
  }

  /// De onde ler um capítulo do manuscrito, com o que ainda não foi salvo;
  /// null se ele não está no livro.
  Future<ChapterSource?> chapterSource(String id) async {
    final node = book.book?.chapters.where((c) => c.id == id).firstOrNull;
    final path = node == null ? null : book.pathOf(node);
    return path == null ? null : _readableSource(id, path);
  }

  /// O mesmo, para um documento do livro fora do manuscrito (uma nota, um
  /// rascunho), pelo caminho dele dentro da pasta.
  Future<ChapterSource?> looseSource(String id, String file) async {
    final path = '${book.dir}/$file';
    return book.dir == null || !File(path).existsSync()
        ? null
        : _readableSource(id, path);
  }

  Future<ChapterSource> _readableSource(String id, String path) async {
    // O da tela vai sempre pela cópia: o "modificado" do motor chega depois.
    if (doc.isOpen && doc.path == path) {
      final copy = await doc.searchCopy(fresh: true);
      if (copy != null) return (id: id, path: copy, flat: true);
    }
    return (id: id, path: doc.backgroundCopyOf(path) ?? path, flat: false);
  }

  // ------------------------------------------ o compilar (Fase 4) --

  /// Compila o livro em [target] (D-086), pelo [job] (que a janela pode
  /// cancelar). Cada capítulo sai como na busca no livro: o da tela pela
  /// cópia do Localizar, uma aba de fundo com alterações pela cópia de
  /// recuperação, os outros pelo arquivo.
  Future<CompileResult> compileBook(
    CompileJob job,
    CompileSettings s,
    String target, {
    CompileProgress? onProgress,
  }) async {
    final b = book.book;
    if (b == null) return const CompileResult(CompileOutcome.noChapters);
    return job.run(
      b,
      s,
      target,
      onProgress: onProgress,
      sourceOf: (node) async {
        final path = book.pathOf(node);
        if (path == null) return null;
        if (doc.isOpen && doc.path == path) {
          final copy = await doc.searchCopy(fresh: true);
          if (copy != null) return (path: copy, flat: true);
        }
        return (path: doc.backgroundCopyOf(path) ?? path, flat: false);
      },
    );
  }

  /// Abre o capítulo [id] (ou lhe dá a tela) e seleciona a ocorrência [hit].
  void openBookHit(String id, TextHit hit) {
    final node = book.book?.find(id)?.$1;
    final path = node == null ? null : book.pathOf(node);
    if (node == null || path == null) return;
    if (doc.isOpen && doc.path == path) {
      doc.goToHit(hit);
      return;
    }
    doc.goToHitWhenOpen(path, hit);
    _open(path);
    if (doc.isOpen && doc.path == path) doc.takePendingScene();
  }

  // ------------------------------------- os instantâneos (Etapa 7) --

  /// Um instantâneo automático por dia de cada capítulo, antes do primeiro
  /// salvamento do dia (D-081): guarda como o capítulo estava de manhã. A
  /// preferência põe aqui.
  bool autoSnapshots = true;

  /// Os automáticos já feitos nesta sessão ("id@dia"): dois salvamentos
  /// seguidos não fazem dois, enquanto o primeiro ainda conta as palavras.
  final _autoDone = <String>{};

  /// Sobe a cada instantâneo novo, restaurado ou apagado.
  int snapshotRevision = 0;

  /// Um instantâneo entrou por fora do [takeSnapshot] (o telefone, D-133).
  void snapshotsChanged() {
    snapshotRevision++;
    notifyListeners();
  }

  /// Os instantâneos do capítulo [node], do mais novo ao mais velho.
  List<Snapshot> snapshotsOf(BookNode node) {
    final dir = book.dir;
    return dir == null ? const [] : listSnapshots(dir, node.id);
  }

  /// O arquivo do instantâneo [s] do capítulo [node].
  String? snapshotFile(BookNode node, Snapshot s) {
    final dir = book.dir;
    return dir == null ? null : snapshotPath(dir, node.id, s);
  }

  /// Guarda um instantâneo do capítulo [node]: o da tela, pelo motor (com o
  /// que ainda não foi salvo); uma aba de fundo, pela cópia de recuperação;
  /// um fechado, o arquivo. O automático é sempre o arquivo, copiado antes
  /// de qualquer espera (quem chama salva logo depois). [fromFile]: o que
  /// está no arquivo, mesmo com o capítulo na tela. null: não gravou.
  Future<Snapshot?> takeSnapshot(
    BookNode node, {
    String name = '',
    bool auto = false,
    bool fromFile = false,
  }) async {
    final dir = book.dir, path = book.pathOf(node);
    fromFile = fromFile || auto;
    if (dir == null || path == null) return null;
    final now = DateTime.now();
    final String target;
    try {
      target = newSnapshotPath(dir, node.id, now);
    } on FileSystemException {
      return null;
    }
    var ok = false;
    if (!fromFile && doc.isOpen && doc.path == path) {
      ok = await doc.exportTo(target, 'odt');
      deleteLockOf(target);
    } else {
      try {
        File(fromFile ? path : doc.backgroundCopyOf(path) ?? path)
            .copySync(target);
        ok = true;
      } on FileSystemException {
        ok = false;
      }
    }
    if (!ok || !File(target).existsSync()) {
      _deleteQuietly(target);
      return null;
    }
    final words = (await countChapterWords([target]))[target]?.words ?? 0;
    try {
      final s = recordSnapshot(
        dir,
        node.id,
        target,
        at: now,
        name: name,
        auto: auto,
        words: words,
      );
      snapshotRevision++;
      notifyListeners();
      return s;
    } on FileSystemException {
      _deleteQuietly(target);
      return null;
    }
  }

  static void _deleteQuietly(String path) {
    try {
      if (File(path).existsSync()) File(path).deleteSync();
    } on FileSystemException {
      // Já foi.
    }
  }

  /// A trava que o motor pode deixar ao lado da cópia.
  static void deleteLockOf(String path) {
    final slash = path.lastIndexOf('/');
    _deleteQuietly(
      '${path.substring(0, slash)}/.~lock.${path.substring(slash + 1)}#',
    );
  }

  /// O automático do dia, antes de salvar o capítulo em [path].
  void _autoSnapshotBeforeSave(String path) {
    final node = book.chapterAt(path), dir = book.dir;
    if (!autoSnapshots ||
        node == null ||
        dir == null ||
        !File(path).existsSync()) {
      return;
    }
    final now = DateTime.now();
    final key = '${node.id}@${now.year}-${now.month}-${now.day}';
    if (_autoDone.contains(key)) return;
    _autoDone.add(key);
    if (hasAutoSnapshotOn(dir, node.id, now)) return;
    // A cópia do arquivo sai antes da primeira espera, então antes do salvar.
    unawaited(takeSnapshot(node, auto: true));
  }

  /// Volta o capítulo [node] ao instantâneo [s]. Antes, o texto atual (com o
  /// que não foi salvo) vira o instantâneo [beforeName]; a aba do capítulo
  /// fecha sem perguntar e abre de novo com o texto restaurado. false: nada
  /// mudou.
  Future<bool> restoreSnapshot(
    BookNode node,
    Snapshot s, {
    required String beforeName,
  }) async {
    final dir = book.dir, path = book.pathOf(node);
    if (dir == null || path == null || doc.busy != null) return false;
    final source = snapshotPath(dir, node.id, s);
    if (!File(source).existsSync()) return false;
    if (await takeSnapshot(node, name: beforeName) == null) return false;
    Future<bool> copyBack() async {
      final tmp = '$path.restaurando';
      try {
        File(source).copySync(tmp);
        File(tmp).renameSync(path);
        return true;
      } on FileSystemException {
        _deleteQuietly(tmp);
        return false;
      }
    }

    // Aberto: a aba reabre no lugar dela, com a rolagem (D-100), e na tela
    // (quem restaura quer ver). O "antes" já guardou o que não foi salvo.
    final tab = tabOf(path);
    final ok = tab == null
        ? await copyBack()
        : await doc.reloadTab(tab, path, between: copyBack);
    if (tab != null && doc.tabs.contains(tab)) doc.activateTab(tab);
    if (ok) unawaited(book.refreshWords());
    snapshotRevision++;
    notifyListeners();
    return ok;
  }

  /// Apaga o instantâneo [s] do capítulo [node] (vai para a lixeira do livro).
  void deleteSnapshot(BookNode node, Snapshot s) {
    final dir = book.dir;
    if (dir == null) return;
    try {
      removeSnapshot(dir, node.id, s);
    } on FileSystemException {
      return;
    }
    snapshotRevision++;
    notifyListeners();
  }

  /// Abre o instantâneo [s] do capítulo [node] numa aba ao lado, só para
  /// ler, com o nome [label] (D-081): comparar é olhar as duas abas. O
  /// `.uno:CompareDocuments` da 24.2 abre o "Gerenciar alterações", e fechar
  /// o documento depois disso derruba o motor. false: o arquivo sumiu.
  bool viewSnapshot(BookNode node, Snapshot s, {required String label}) {
    final dir = book.dir;
    if (dir == null) return false;
    final source = snapshotPath(dir, node.id, s);
    if (!File(source).existsSync()) return false;
    for (final t in doc.tabs) {
      if (doc.tabPath(t) == source) {
        doc.activateTab(t);
        return true;
      }
    }
    doc.open(source, viewing: label);
    return true;
  }

  // ---------------------------------- dividir e juntar capítulos (D-079) --

  /// Divide o capítulo da tela no cursor: o resto vira um capítulo novo logo
  /// depois dele, com o título que abre o resto (ou [fallbackTitle]), e o
  /// capítulo da tela fica até o cursor e é salvo. Devolve o capítulo novo,
  /// ou o erro.
  Future<({ChapterEditError? error, BookNode? created})> splitChapterHere({
    required String fallbackTitle,
  }) async {
    final current = book.chapterAt(doc.path);
    if (current == null || !doc.canEdit || doc.busy != null) {
      return (error: ChapterEditError.notInBook, created: null);
    }
    return doc.whileWorking(() async {
      final mark = 'psito-quill-corte-${DateTime.now().microsecondsSinceEpoch}';
      final copy = doc.tempCopy('dividir', 'fodt');
      final rest = doc.tempCopy('dividir-resto', 'fodt');
      try {
        if (!await doc.markAndCopy(mark, copy)) {
          return (error: ChapterEditError.failed, created: null);
        }
        final cut = await _cutInIsolate(copy, rest, mark);
        if (cut == null || cut.empty) {
          doc.removeBookmark(mark);
          return (error: ChapterEditError.nothingToSplit, created: null);
        }
        final BookNode created;
        try {
          created = await book.addChapterFrom(
            rest,
            cut.title ?? fallbackTitle,
            afterId: current.id,
          );
        } on BookException {
          doc.removeBookmark(mark);
          return (error: ChapterEditError.failed, created: null);
        }
        doc.deleteToEnd(mark, joinEmpty: cut.joinEmpty);
        if (!await save()) {
          return (error: ChapterEditError.failed, created: created);
        }
        return (error: null, created: created);
      } on Object catch (e, stack) {
        diagnostics?.error(e, stack);
        doc.removeBookmark(mark);
        return (error: ChapterEditError.failed, created: null);
      } finally {
        SceneOps.deleteTempCopy(copy);
        SceneOps.deleteTempCopy(rest);
      }
    });
  }

  /// Corta a cópia [copy] no marcador [mark] e grava o resto em [rest], num
  /// isolate. Fora de um método do Workspace: o fecho só leva os três
  /// caminhos (um fecho dentro do método levaria o Workspace junto, e ele
  /// não passa para outro isolate).
  static Future<({bool joinEmpty, bool empty, String? title})?> _cutInIsolate(
    String copy,
    String rest,
    String mark,
  ) => Isolate.run(() {
    final c = cutAtBookmark(File(copy).readAsStringSync(), mark);
    if (c == null) return null;
    File(rest).writeAsStringSync(c.xml);
    // Só o pouco que o resto precisa volta do isolate (o texto não).
    return (
      joinEmpty: c.atParagraphStart && c.previousIsText,
      empty: c.wordsBefore == 0 || c.wordsAfter == 0,
      title: c.title,
    );
  });

  /// O capítulo depois do da tela, na ordem do livro; null no último.
  BookNode? get nextChapter => _chapterBeside(1);

  /// O capítulo antes do da tela; null no primeiro.
  BookNode? get previousChapter => _chapterBeside(-1);

  BookNode? _chapterBeside(int step) {
    final current = book.chapterAt(doc.path);
    if (current == null) return null;
    final chapters = book.book!.chapters.toList();
    final i = chapters.indexOf(current);
    return i < 0 || i + step < 0 ? null : chapters.elementAtOrNull(i + step);
  }

  /// Junta o próximo capítulo ao fim do da tela: o motor insere o arquivo
  /// dele, o da tela é salvo, e o próximo vai para a lixeira do livro. Um
  /// próximo aberto numa aba fecha antes; com alterações, não junta.
  Future<ChapterEditError?> joinWithNext() async {
    final current = book.chapterAt(doc.path);
    if (current == null || !doc.canEdit || doc.busy != null) {
      return ChapterEditError.notInBook;
    }
    final next = nextChapter;
    final nextPath = next == null ? null : book.pathOf(next);
    if (next == null || nextPath == null) return ChapterEditError.noNext;
    for (final t in [...doc.tabs]) {
      if (doc.tabPath(t) != nextPath) continue;
      if (doc.tabModified(t)) return ChapterEditError.nextModified;
      await doc.closeTab(t);
    }
    if (!File(nextPath).existsSync()) return ChapterEditError.failed;
    return doc.whileWorking(() async {
      doc.appendDocument(nextPath);
      if (!await save()) return ChapterEditError.failed;
      book.remove(next.id);
      return null;
    });
  }

  /// Fecha o livro: as abas dos capítulos dele fecham, perguntando se há
  /// alterações. false: o usuário cancelou.
  Future<bool> closeBook() async {
    if (!book.isOpen) return true;
    _rememberPlace();
    for (final t in [...doc.tabs]) {
      if (book.docAt(doc.tabPath(t)) == null) continue;
      if (!await closeTab(t)) return false;
    }
    book.close();
    return true;
  }

  void _open(String path, {Offset? at}) {
    // Já aberto: só ganha a tela.
    for (final t in doc.tabs) {
      if (doc.tabPath(t) == path) {
        doc.activateTab(t);
        _addRecent(path);
        return;
      }
    }
    final verdict = locks.inspect(path);
    _pendingRecents.add(path);
    doc.open(
      path,
      lockOwner: verdict is LockedBy ? verdict.lock.owner : null,
      at: at,
    );
  }

  /// Salva; sem arquivo (ou só leitura), pergunta onde. Devolve se salvou.
  Future<bool> save() async {
    if (!doc.isOpen) return false;
    if (doc.path == null || doc.readOnly) return saveAs();
    // Só espera quando pergunta: o ODT segue na hora, como antes.
    if (_mustWarnFormat(doc.path!)) {
      switch (await _askForeignFormat(doc.path!)) {
        case ForeignFormatChoice.keep:
          break;
        case ForeignFormatChoice.useOdt:
          return saveAs(prefer: DocFormat.odt);
        case ForeignFormatChoice.cancel:
          return false;
      }
    }
    if (outside.mustAsk && !await outside.beforeSave()) return false;
    // Uma queda depois daqui ainda reabre perto.
    _rememberPlace();
    _autoSnapshotBeforeSave(doc.path!);
    final done = _nextSaveResult();
    doc.save();
    return done;
  }

  /// O aviso de formato (C2) vem uma vez por arquivo, e só com alguém para
  /// perguntar. O "Salvar como" não avisa: quem escolheu o formato ali foi a
  /// pessoa.
  bool _mustWarnFormat(String path) =>
      onForeignFormat != null &&
      isForeignFormat(path) &&
      !_foreignFormatOk.contains(path);

  Future<ForeignFormatChoice> _askForeignFormat(String path) async {
    final choice = await onForeignFormat!(path);
    if (choice == ForeignFormatChoice.keep) _foreignFormatOk.add(path);
    return choice;
  }

  /// Pergunta onde salvar. Com [prefer], o nome sugerido vem nesse formato
  /// (o "Salvar em ODT…" do aviso de formato).
  Future<bool> saveAs({DocFormat? prefer}) async {
    if (!doc.isOpen) return false;
    // Uma cópia recuperada sugere o arquivo de onde veio.
    final current = doc.path ?? doc.recovered?.original;
    final name = current == null
        ? '${labels.untitled}.odt'
        : File(current).uri.pathSegments.last;
    final target = await dialogs.pickSave(
      suggestedName: prefer == null ? name : nameWithFormat(name, prefer),
      initialDirectory: current == null ? null : File(current).parent.path,
      labels: labels.formats,
      text: labels.save,
    );
    if (target == null) return false;
    // Uma cópia de um arquivo só leitura: reabre a cópia, agora editável.
    if (doc.readOnly) _reopenAfterSave = target;
    final done = _nextSaveResult();
    doc.saveAs(target);
    final ok = await done;
    if (ok) _addRecent(target);
    final reopen = _reopenAfterSave;
    _reopenAfterSave = null;
    if (ok && reopen != null) {
      // A aba só leitura dá lugar à cópia, editável.
      final old = doc.currentTab;
      if (old != null) await doc.closeTab(old);
      _open(reopen);
    }
    return ok;
  }

  /// Fecha uma aba (a da tela, sem [tab]): pergunta se há alterações, com a
  /// aba na tela. false: o usuário cancelou.
  Future<bool> closeTab([DocTab? tab]) async {
    final t = tab ?? doc.currentTab;
    if (t == null) return true;
    return closeTabs([t]);
  }

  /// Fecha várias abas, uma a uma, da esquerda para a direita: cada uma com
  /// alterações vem à tela e pergunta, e para no primeiro "Cancelar". As que
  /// já fecharam ficam fechadas (B4). Um [_syncChapterFiles] só, no fim.
  Future<bool> closeTabs(List<DocTab> tabs) async {
    final ok = await _confirmTabs(tabs, closeEach: true);
    // Um capítulo renomeado com a aba aberta ("agora não"): o arquivo segue.
    _syncChapterFiles();
    return ok;
  }

  /// "Fechar as outras": todas menos [keep].
  Future<bool> closeOthers(DocTab keep) => closeTabs([
    for (final t in doc.tabs)
      if (t != keep) t,
  ]);

  /// "Fechar as da direita": as que estão depois de [from].
  Future<bool> closeToTheRight(DocTab from) {
    final i = doc.tabs.indexOf(from);
    return closeTabs(i < 0 ? const [] : doc.tabs.sublist(i + 1));
  }

  /// "Fechar todas".
  Future<bool> closeAll() => closeTabs([...doc.tabs]);

  /// O único laço que pergunta pelas alterações de várias abas: o fechar de
  /// uma, de várias e o sair passam por ele. [closeEach]: cada aba fecha logo
  /// depois da resposta (o fechar de abas); sem ele, só se pergunta, e quem
  /// chama fecha tudo depois (o sair não fecha nada se a pessoa cancela na
  /// segunda).
  Future<bool> _confirmTabs(
    List<DocTab> tabs, {
    required bool closeEach,
  }) async {
    for (final t in [...tabs]) {
      if (!doc.tabs.contains(t)) continue;
      if (doc.tabModified(t)) {
        if (t != doc.currentTab) doc.activateTab(t);
        if (!await _confirmDiscard()) return false;
      }
      if (closeEach) {
        _rememberClosed(t);
        await doc.closeTab(t);
      }
    }
    return true;
  }

  // ------------------------------ as abas fechadas (B4, só na memória) --

  /// Os últimos caminhos fechados, o mais recente primeiro (no máximo 10).
  /// Nunca vai ao disco, nem com o "Guardar recentes" ligado.
  final _closed = <String>[];
  static const _maxClosed = 10;

  /// O que reabre é um arquivo de verdade: não um instantâneo, uma cópia
  /// recuperada, um modelo aberto como novo nem um documento sem arquivo.
  void _rememberClosed(DocTab t) {
    final path = doc.tabPath(t);
    if (path == null || path.isEmpty) return;
    if (t.viewing != null || t.recovered != null || t.asNew) return;
    _closed
      ..remove(path)
      ..insert(0, path);
    if (_closed.length > _maxClosed) _closed.removeLast();
  }

  bool get canReopenClosed => _closed.isNotEmpty;

  /// Reabre o último fechado (Ctrl+Shift+T). Se ele já está numa aba, só
  /// troca para ela; se sumiu do disco, passa ao seguinte; um capítulo do
  /// livro aberto reabre como capítulo (e não vai aos recentes, A3).
  /// false: não havia nada para reabrir.
  Future<bool> reopenClosed() async {
    while (_closed.isNotEmpty) {
      final path = _closed.removeAt(0);
      if (tabOf(path) != null) {
        _open(path);
        return true;
      }
      if (!File(path).existsSync()) continue;
      if (book.chapterAt(path) case final node?) {
        openChapter(node);
      } else {
        _open(path);
      }
      return true;
    }
    return false;
  }

  /// "Copiar o caminho": o caminho do arquivo da aba, como texto, na área do
  /// sistema.
  Future<void> copyTabPath(DocTab tab) async {
    final path = doc.tabPath(tab);
    if (path == null || path.isEmpty) return;
    doc.clipboard.copyText(path);
  }

  /// "Mostrar na pasta": o gerenciador de arquivos na pasta do arquivo.
  Future<void> showTabInFolder(DocTab tab) async {
    final path = doc.tabPath(tab);
    if (path == null || path.isEmpty) return;
    await openFolder(File(path).parent.path);
  }

  Future<bool> _nextSaveResult() => doc.kit.events
      .firstWhere((e) => e is DocumentSaved || e is SaveFailed)
      .then((e) => e is DocumentSaved)
      .timeout(const Duration(seconds: 60), onTimeout: () => false);

  /// Fechar a janela: pergunta se há alterações, e fecha o documento no
  /// motor (tira a trava). false: o usuário cancelou.
  Future<bool> requestExit() async {
    // Antes das perguntas: elas trocam a aba da tela.
    _rememberPlace();
    // Uma pergunta por aba com alterações, cada uma na tela; nenhuma fecha
    // antes do fim das respostas.
    if (!await _confirmTabs(doc.tabs, closeEach: false)) return false;
    if (doc.tabs.isEmpty && !await _confirmDiscard()) return false;
    await doc.close();
    _syncChapterFiles();
    // Saiu direito: as cópias desta sessão não servem (as de uma sessão que
    // caiu e não foram escolhidas ficam).
    doc.recovery?.deleteSession();
    return true;
  }

  /// true: pode seguir (salvou ou descartou, ou não havia o que salvar).
  Future<bool> _confirmDiscard() async {
    if (!doc.isOpen || !doc.modified || doc.readOnly) return true;
    final ask = onUnsaved;
    final choice = ask == null ? UnsavedChoice.cancel : await ask();
    return switch (choice) {
      UnsavedChoice.save => save(),
      UnsavedChoice.discard => true,
      UnsavedChoice.cancel => false,
    };
  }

  @override
  void dispose() {
    book.dispose();
    doc.removeListener(_onDoc);
    super.dispose();
  }
}
