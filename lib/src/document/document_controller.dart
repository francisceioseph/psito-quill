// O estado do documento aberto, montado a partir dos eventos do motor.
//
// Observer: a UI escuta este ChangeNotifier, e ele escuta o QuillKit. Nada
// aqui é adivinhado: o negrito ativo, o cursor, o "modificado", o desfazer
// e a página vêm do motor.
import 'dart:convert';
import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui' show Offset, Rect, Size;

import 'package:flutter/foundation.dart';

import '../book/docx_import.dart' show KitConverter;
import '../diagnostics/diagnostic_log.dart';
import '../kit/lok/lo_styles.dart';
import '../kit/lok/lok_payloads.dart';
import '../kit/lok/quill_macros.dart';
import '../kit/quill_kit.dart';
import '../kit/lok/vcl_keys.dart';
import 'comments.dart';
import 'doc_tab.dart';
import 'outside_change.dart' show DiskStamp;
import 'fodt.dart';
import 'outline.dart';
import 'indent_keys.dart';
import 'paragraph_format.dart';
import 'paste_plan.dart';
import 'recovery.dart';
import 'references.dart';
import 'review.dart';
import 'search.dart';
import 'style_patch.dart';
import 'system_clipboard.dart';

export 'doc_tab.dart' show DocStatus, DocTab;
export '../kit/quill_kit.dart' show DocLink, PrintOutcome, Printed;
export '../kit/lok/lok_payloads.dart' show DocLanguage;

part 'layout_format.dart';
part 'page_format.dart';
part 'scene_ops.dart';

/// O que trava a tela (D-066).
enum BusyKind { opening, saving, working }

enum KitStatus { starting, ready, failed }

/// Onde a vaga de ladrilho aparece.
class TilePlacement {
  const TilePlacement(this.slot, this.key, this.textureId);
  final int slot;
  final TileKey key;
  final int textureId;
}

/// Mensagens para a barra de status (o texto final vem da l10n).
sealed class DocMessage {
  const DocMessage();
}

class SavedMessage extends DocMessage {
  const SavedMessage(this.path);
  final String path;
}

class ErrorMessage extends DocMessage {
  const ErrorMessage(this.detail);
  final String detail;
}

class OpenFailedMessage extends DocMessage {
  const OpenFailedMessage(this.path, this.detail);
  final String path, detail;
}

/// Um aviso já traduzido pela página (exportado, impresso, D-076).
class NoticeMessage extends DocMessage {
  const NoticeMessage(this.text, {this.failed = false});
  final String text;

  /// Não deu certo: o aviso fica na tela até a pessoa fechar (D-168).
  final bool failed;
}

/// Os limites do zoom.
/// Com várias páginas lado a lado, cabe ver o capítulo inteiro (D-047).
const double minZoom = 0.2, maxZoom = 3.0;

/// Onde a busca está: quantas achou, se não achou, e o que foi trocado.
@immutable
class SearchStatus {
  const SearchStatus({
    this.query,
    this.count,
    this.notFound = false,
    this.replaced,
  });
  final SearchQuery? query;

  /// Ocorrências (da busca de todas), ou null se não contou.
  final int? count;
  final bool notFound;

  /// Quantas o "substituir todas" trocou.
  final int? replaced;
}

/// Um menu de contexto do motor, pronto para mostrar onde foi o clique.
class PendingContextMenu {
  const PendingContextMenu(this.twips, this.items);
  final Offset twips;
  final List<EngineMenuItem> items;
}

/// Um tamanho de página, em centésimos de milímetro (retrato).
@immutable
class PageSize {
  const PageSize(this.id, this.width, this.height);
  final String id;
  final int width, height;
}

/// Os tamanhos da faixa Layout. O 6×9 pol. e o 5,5×8,5 pol. são os do livro
/// impresso sob demanda.
const pageSizes = [
  PageSize('a4', 21000, 29700),
  PageSize('a5', 14800, 21000),
  PageSize('carta', 21590, 27940),
  PageSize('livro6x9', 15240, 22860),
  PageSize('livro55x85', 13970, 21590),
];

/// Margens da página (cm): esquerda, direita, em cima, embaixo.
typedef PageMargins = ({double left, double right, double top, double bottom});

class DocumentController extends ChangeNotifier {
  DocumentController(
    this.kit, {
    SystemClipboard? clipboard,
    this.deferOpenWork = false,
  }) : clipboard = clipboard ?? KitSystemClipboard(kit) {
    _sub = kit.events.listen(_onEvent);
  }

  final QuillKit kit;

  /// A área do sistema (D-099): o plugin é o dono quando o Quill copia.
  final SystemClipboard clipboard;
  late final StreamSubscription<KitEvent> _sub;

  KitStatus kitStatus = KitStatus.starting;
  String engineVersion = '';
  DocStatus docStatus = DocStatus.none;

  /// O arquivo do documento. null: um documento novo, ainda sem arquivo.
  String? path;
  String? _openingPath;

  /// Aberto só para leitura porque outro está com o arquivo ([lockOwner]).
  bool readOnly = false;
  String? lockOwner;

  /// Tamanho do documento em twips.
  Size documentSize = Size.zero;
  Rect cursor = Rect.zero;
  bool cursorVisible = false;
  List<Rect> selection = const [];
  final Map<String, String> commandStates = {};
  DocMessage? message;

  /// As fontes instaladas (do motor), em ordem.
  List<String> fonts = const [];

  /// A régua do parágrafo do cursor (o callback 35, D-046).
  RulerInfo? ruler;

  /// A classe de cada fonte da lista ([FontClass]), para os filtros.
  Map<String, int> fontClasses = const {};

  /// Os estilos do documento (nomes de programa do LibreOffice).
  List<String> paragraphStyles = const [];
  List<String> characterStyles = const [];

  /// A busca em curso, e os retângulos das ocorrências para realçar.
  SearchStatus search = const SearchStatus();
  List<Rect> searchHighlights = const [];

  /// O menu do clique direito, até a página mostrá-lo.
  PendingContextMenu? contextMenu;
  Offset? _contextAt;

  /// A imagem selecionada (twips), ou null.
  Rect? graphic;

  /// O cursor está numa tabela.
  bool inTable = false;

  /// O zoom da página (1 = 100 %).
  double zoom = 1.0;

  /// A escala atual (pixels físicos por lógico × zoom) × 1000.
  int scaleMilli = 1000;
  final Map<int, TilePlacement> _tiles = {};

  /// Os ladrilhos da escala atual, para desenhar.
  Iterable<TilePlacement> get tiles =>
      _tiles.values.where((t) => t.key.scaleMilli == scaleMilli);

  /// Os da escala anterior (antes do último zoom), que a página desenha
  /// esticados por baixo até os novos chegarem. Saem quando a vaga é reusada.
  Iterable<TilePlacement> get staleTiles => _previousScale == null
      ? const []
      : _tiles.values.where((t) => t.key.scaleMilli == _previousScale);
  int? _previousScale;

  bool isOn(String command) => commandStates[command] == 'true';
  bool _enabled(String command) => commandStates[command] == 'enabled';

  bool get isOpen => docStatus == DocStatus.open;
  bool get canEdit => isOpen && !readOnly && !reading;

  /// O modo Leitura (D-089): só ler e folhear. Não muda o documento nem a
  /// trava, então vale para qualquer aba.
  bool get reading => _reading;
  bool _reading = false;
  set reading(bool v) {
    if (v == _reading) return;
    _reading = v;
    // Na Leitura nada se edita: a escolha do colar sai, ou o Esc que sai da
    // Leitura ficaria preso nela, escondida (M3).
    _forgetPaste();
    // A faixa e o painel Formatar leem o canEdit.
    stateRevision++;
    notifyListeners();
  }

  /// O nome do instantâneo que a aba da tela mostra (D-081); null num
  /// documento.
  String? get viewing => _current?.viewing;

  /// Uma cópia recuperada (D-073) conta como modificada até ser salva: ela
  /// não é o arquivo de ninguém.
  bool get modified => isOn('.uno:ModifiedStatus') || recovered != null;
  bool get canUndo =>
      canEdit && (_enabled('.uno:Undo') || (_current?.macroUndo ?? false));
  bool get canRedo => canEdit && _enabled('.uno:Redo');
  bool get hasSelection => selection.isNotEmpty;

  /// A seleção como texto simples (M4), ou null: sem seleção (nada vai ao
  /// motor), ou o motor não respondeu em 1 s.
  Future<String?> selectedText() {
    if (!isOpen || !hasSelection) return Future.value();
    return _askSelection();
  }

  /// A seleção ou, sem ela, a palavra do cursor, que fica selecionada (o
  /// `.uno:SelectWord`, sondado no f5-sinonimos). A pergunta vai na mesma
  /// fila, logo atrás: não espera o aviso da seleção.
  Future<String?> wordAtCursor() {
    if (!isOpen) return Future.value();
    if (!hasSelection) userKit.uno('.uno:SelectWord');
    return _askSelection();
  }

  /// Troca a seleção por [text], com a formatação dela; um Ctrl+Z desfaz (a
  /// macro `Trocar`, D-124). O texto do IME por cima da seleção pede dois, e o
  /// `.uno:ThesaurusFromContext` às vezes não faz nada na 24.2.
  void replaceWord(String text) {
    if (!canEdit || busy != null || text.isEmpty) return;
    uno(quillMacro('Trocar', [MacroText(text)]));
    _edited();
    _current?.macroUndo = true;
  }

  /// Solta a seleção, com o cursor no fim dela (o Esc do motor).
  void dropSelection() => postKey(0, VclKey.escape);

  Future<String?> _askSelection() {
    final done = Completer<String?>();
    _selectionWaiters.add(done);
    kit.requestTextSelection();
    return done.future.timeout(
      const Duration(seconds: 1),
      onTimeout: () => null,
    );
  }

  /// Quem pediu a seleção, na ordem: o motor responde na ordem dos pedidos
  /// (como o [_copyWaiters] do exportTo). Quem desistiu (o tempo passou)
  /// continua na fila até a resposta dele chegar, para ela não ir à
  /// pergunta seguinte.
  final _selectionWaiters = Queue<Completer<String?>>();

  void _releaseSelectionWaiters() {
    for (final c in _selectionWaiters) {
      if (!c.isCompleted) c.complete(null);
    }
    _selectionWaiters.clear();
  }

  /// Página do cursor e total.
  (int, int)? get page =>
      parsePageStatus(commandStates['.uno:StatePageNumber']);

  /// As palavras do motor. Na 24.2, ao abrir, ele às vezes não manda a
  /// contagem até a primeira edição (D-054); até lá vale a da cópia
  /// temporária, que o LibreOffice conta ao gravá-la.
  ({int words, int characters, bool selection})? get wordCount =>
      parseWordCount(commandStates['.uno:StateWordCount']) ??
      switch ((snapshot.words, snapshot.characters)) {
        (final w?, final c?) => (words: w, characters: c, selection: false),
        _ => null,
      };

  /// O estilo de parágrafo do cursor, com o nome que o motor mostra.
  String? get paragraphStyle => commandStates['.uno:StyleApply'];

  /// O mesmo estilo, pelo nome de programa ("Heading 1").
  String? get paragraphStyleId => switch (paragraphStyle) {
    null || '' => null,
    final s => styleIdFromState(s),
  };

  /// Os estilos criados pelo autor (os que não vêm de fábrica).
  List<String> get customParagraphStyles => [
    for (final s in paragraphStyles)
      if (!loBuiltinParagraphStyles.contains(s)) s,
  ];

  /// Recuos do parágrafo, em cm: "left", "right", "firstline".
  Map<String, double> get paragraphIndents =>
      parseMeasures(commandStates['.uno:LeftRightParaMargin']);

  /// Espaço antes e depois do parágrafo, em cm: "upper", "lower".
  Map<String, double> get paragraphSpacing =>
      parseMeasures(commandStates['.uno:ULSpacing']);

  /// O entrelinhas pelos botões: 100, 150 ou 200 (%); null se é outro.
  int? get lineSpacing => isOn('.uno:SpacePara1')
      ? 100
      : isOn('.uno:SpacePara15')
      ? 150
      : isOn('.uno:SpacePara2')
      ? 200
      : null;

  /// A cor da fonte e o realce, em RGB; null é a automática (ou nenhum).
  int? get fontColor => _color('.uno:Color');
  int? get highlightColor => _color('.uno:CharBackColor');
  int? _color(String command) {
    final v = int.tryParse(commandStates[command] ?? '');
    return v == null || v < 0 ? null : v;
  }

  bool get landscape => commandStates['.uno:Orientation'] == 'IsLandscape';

  /// O tamanho da imagem selecionada, em cm.
  Size? get graphicSizeCm =>
      switch (parseObjectSize(commandStates['.uno:Size'])) {
        final s? when graphic != null => Size(s.width / 1000, s.height / 1000),
        _ => null,
      };
  String? get fontName => commandStates['.uno:CharFontName'];
  double? get fontSize =>
      double.tryParse(commandStates['.uno:FontHeight'] ?? '');

  void start() => kit.start();

  // ------------------------------------------------------ as abas (D-054) --

  /// As abas abertas, na ordem da fileira.
  final List<DocTab> tabs = [];
  DocTab? _current;

  /// A aba da tela (null: nenhum documento).
  DocTab? get currentTab => _current;

  /// Sobe quando a aba da tela muda (a vista devolve a rolagem dela).
  int tabRevision = 0;

  /// Quantas abas ficam carregadas no motor. Passou disso, a salva usada há
  /// mais tempo é fechada no motor e reabre ao voltar.
  static const maxLoadedTabs = 8;

  /// O que o limite nunca descarrega, além das abas modificadas: a
  /// referência fixa do livro (D-113, emenda ao D-054). Ela conta no limite.
  bool Function(String path)? keepLoaded;

  int _tabSerial = 0, _useClock = 0;

  /// O motor ainda não confirmou o documento da tela (abrindo ou trocando):
  /// os eventos de documento que chegam até lá são do anterior, e saem.
  bool _switching = false;

  /// As abas esperando o DocumentOpened, na ordem dos pedidos.
  final _pendingOpens = <DocTab>[];

  /// Os documentos que o limite mandou fechar (a aba fica).
  final _unloading = <int>{};

  /// Um documento novo, vazio, que dá lugar ao que está abrindo.
  DocTab? _replaceWhenOpened;

  /// De onde se veio ao abrir: se falhar, volta para ela.
  DocTab? _cameFrom;

  /// A rolagem da página, que a vista escreve (sem avisar ninguém).
  Offset scrollPosition = Offset.zero;

  // ------------------------------------- o cursor quieto (A1, D-100) --

  /// Uma aba reabriu no motor (o limite a descarregou): o motor manda o
  /// cursor no começo ao abrir, e o controlador o põe de volta onde estava.
  /// Nenhum dos dois é da pessoa, e a vista não rola até eles. Desliga na
  /// primeira ação da pessoa ([userKit]), nunca por tempo. Numa troca de aba
  /// carregada não liga: a 24.2 não manda cursor depois do activate (a sonda
  /// a1-ativar). Sem aviso próprio: a vista o lê quando o cursor muda.
  bool get cursorQuiet => _cursorQuiet;
  bool _cursorQuiet = false;

  /// O cursor a pôr de volta quando a aba que reabre chegar (em twips).
  Rect? _cursorToRestore;

  /// O kit, numa ação da pessoa (uma tecla, um clique, um comando, colar):
  /// desliga o [cursorQuiet]. Toda entrada da pessoa passa por aqui; o que o
  /// Quill pede sozinho (as listas, o papel, as cópias, o clique que repõe o
  /// cursor) vai direto pelo [kit].
  QuillKit get userKit {
    _cursorQuiet = false;
    // Qualquer ação da pessoa muda o topo do desfazer (ou a vontade dela): a
    // escolha do último colar some (M3, D-101).
    _forgetPaste();
    return kit;
  }

  String? tabPath(DocTab t) => t.asNew
      ? (t == _current ? path : t.path)
      : t == _current
      ? (path ?? _openingPath)
      : (t.path ?? t.openingPath);
  bool tabModified(DocTab t) => t == _current ? modified : t.modified;

  bool get _pristine => isOpen && path == null && !modified && !_switching;

  void _stash(DocTab t) {
    t
      ..status = docStatus
      ..path = path
      ..openingPath = _openingPath
      ..readOnly = readOnly
      ..lockOwner = lockOwner
      ..documentSize = documentSize
      ..cursor = cursor
      ..cursorVisible = cursorVisible
      ..selection = selection
      ..commandStates = Map.of(commandStates)
      ..ruler = ruler
      ..paragraphStyles = paragraphStyles
      ..characterStyles = characterStyles
      ..graphic = graphic
      ..inTable = inTable
      ..zoom = zoom
      ..viewColumns = viewColumns
      ..bookMode = bookMode
      ..snapshot = snapshot
      ..editedSinceCopy = _editedSinceCopy || _exporting != null
      ..recoveryDirty = _recoveryDirty
      ..recovered = recovered
      ..scroll = scrollPosition;
  }

  void _restore(DocTab t) {
    docStatus = t.status;
    path = t.path;
    _openingPath = t.openingPath;
    readOnly = t.readOnly;
    lockOwner = t.lockOwner;
    documentSize = t.documentSize;
    cursor = t.cursor;
    cursorVisible = t.cursorVisible;
    selection = t.selection;
    commandStates
      ..clear()
      ..addAll(t.commandStates);
    ruler = t.ruler;
    paragraphStyles = t.paragraphStyles;
    characterStyles = t.characterStyles;
    graphic = t.graphic;
    inTable = t.inTable;
    zoom = t.zoom;
    viewColumns = t.viewColumns;
    bookMode = t.bookMode;
    snapshot = t.snapshot;
    _editedSinceCopy = t.editedSinceCopy;
    _recoveryDirty = t.recoveryDirty;
    recovered = t.recovered;
    scrollPosition = t.scroll;
    t.commandStates = const {};
  }

  /// O que é da tela e não do documento: sai ao trocar de aba.
  /// Com [keepTiles], a página continua a mostrar o que mostrava (D-145).
  void _clearTransient({bool keepTiles = false}) {
    _forgetPaste();
    _held = false;
    _waitingInput.clear();
    if (!keepTiles) _tiles.clear();
    _previousScale = null;
    message = null;
    search = const SearchStatus();
    searchHighlights = const [];
    contextMenu = null;
    _contextAt = null;
    _countingForReplace = false;
    _pendingGraphicHeight = null;
    // A cópia em andamento era do outro documento: quando chegar, sai.
    _exporting = null;
    _exportAgain = false;
    _outlineTimer?.cancel();
    _autosaveTimer?.cancel();
    _autosaveTimer = null;
    endTextSearch();
  }

  DocTab _newTab() => DocTab(++_tabSerial)..lastUsed = ++_useClock;

  /// Leva [t] para a tela. Os eventos dela valem quando o motor confirmar.
  void activateTab(DocTab t) {
    // Durante uma troca pode trocar de novo (o motor faz na ordem); durante
    // uma abertura, não (o DocumentOpened é da aba que está abrindo).
    if (t == _current || !tabs.contains(t) || _pendingOpens.isNotEmpty) return;
    _flushRecovery();
    if (_current case final c?) _stash(c);
    _current = t;
    tabRevision++;
    _cursorQuiet = false;
    _cursorToRestore = null;
    t.lastUsed = ++_useClock;
    _clearTransient();
    _restore(t);
    _oldStates.clear();
    if (_recoveryDirty) _scheduleAutosave();
    if (t.engineId case final id?) {
      _switching = true;
      kit.activate(id);
      if (_liveOutline && _editedSinceCopy) refreshSnapshot();
    } else {
      // O limite fechou este no motor: reabre, com o zoom, a rolagem e o
      // cursor (a vista não segue os cursores da reabertura).
      _reopen(t);
    }
    notifyListeners();
  }

  /// Reabre no motor a aba da tela [t], que não está nele (o limite a
  /// descarregou), no lugar dela: o cursor quieto, e o cursor de volta onde
  /// estava quando ela chegar.
  void _reopen(DocTab t) {
    if (!_held) {
      commandStates.clear();
      docStatus = DocStatus.opening;
    }
    _switching = true;
    _pendingOpens.add(t);
    _cursorQuiet = true;
    _cursorToRestore = cursor == Rect.zero ? null : cursor;
    t.disk = DiskStamp.of(_openingPath ?? path);
    kit.open(_openingPath ?? path ?? '');
  }

  /// O documento abriu no ponto em que a pessoa parou (D-119): a vista rola
  /// até o cursor quando tem medidas, uma vez. O cursor pode chegar antes
  /// delas, e a restauração da rolagem (zero) passaria por cima.
  bool takeOpenedAtPlace() {
    final v = _openedAtPlace;
    _openedAtPlace = false;
    return v;
  }

  bool _openedAtPlace = false;

  /// A aba reaberta chegou: o cursor volta por um clique no lugar guardado
  /// (sondado no a1-link: sem o Ctrl, o clique num link não o abre). O
  /// clique é do Quill, não da pessoa: vai pelo [kit], sem desligar o
  /// cursor quieto, e a vista não toca o som da máquina de escrever.
  void _putCursorBack() {
    final r = _cursorToRestore;
    _cursorToRestore = null;
    if (r == null) return;
    final (x, y) = ((r.left + 1).round(), r.center.dy.round());
    kit.postMouse(MouseEventType.down, x, y);
    kit.postMouse(MouseEventType.up, x, y);
  }

  /// Muda a ordem das abas: [t] vai para a posição [to] da fileira, já sem
  /// ela (o índice de depois de mover). Só a ordem: o motor não sabe dela, e
  /// a aba da tela continua a mesma, então o [tabRevision] não sobe (ele
  /// diz à vista que a aba da tela mudou, e ela restauraria a rolagem).
  void moveTab(DocTab t, int to) {
    final from = tabs.indexOf(t);
    if (from < 0 || to < 0 || to >= tabs.length || to == from) return;
    tabs
      ..removeAt(from)
      ..insert(to, t);
    notifyListeners();
  }

  /// A próxima aba (ou a anterior, com [back]), dando a volta.
  void cycleTab({bool back = false}) {
    final c = _current;
    if (c == null || tabs.length < 2) return;
    final i = tabs.indexOf(c);
    activateTab(tabs[(i + (back ? -1 : 1)) % tabs.length]);
  }

  /// Fecha a aba no motor (sem perguntar: quem chama pergunta antes).
  Future<void> closeTab(
    DocTab t, {
    Duration timeout = const Duration(seconds: 3),
  }) async {
    if (!tabs.contains(t)) return;
    if (_pendingOpens.contains(t)) {
      // Abrindo (o limite a reabre, ou um pedido seguido): espera o motor
      // responder e fecha depois. Se falhar, a aba já sai sozinha.
      await kit.events
          .firstWhere((_) => !_pendingOpens.contains(t))
          .timeout(timeout, onTimeout: () => const DocumentClosed());
      if (!tabs.contains(t) || _pendingOpens.contains(t)) return;
    }
    final id = t.engineId;
    if (id == null) {
      // Não está no motor (o limite, ou ainda abrindo e falhou).
      _removeTab(t);
      notifyListeners();
      return;
    }
    final closed = kit.events.firstWhere(
      (e) => e is DocumentClosed && e.id == id,
    );
    kit.closeDocument(id);
    await closed.timeout(
      timeout,
      onTimeout: () {
        _onEvent(DocumentClosed(id));
        return DocumentClosed(id);
      },
    );
  }

  /// Fecha [t] no motor e a abre de novo de [newPath], no mesmo lugar da
  /// fileira (D-100): o arquivo mudou de nome (C5) ou de conteúdo (restaurar
  /// um instantâneo). É o descarregar do limite (D-054) com um caminho novo:
  /// 1. fecha no motor e espera o DocumentClosed (o LibreOffice só solta a
  ///    trava `.~lock` aí: nada mexe no arquivo com ele aberto);
  /// 2. roda o [between] (o renomear);
  /// 3. a aba passa a ser de [newPath];
  /// 4. se é a da tela, reabre, com a rolagem e o cursor (o A1). Uma de
  ///    fundo fica descarregada e reabre quando voltar à tela.
  /// O que a aba tinha sem salvar se perde: quem chama salva ou guarda antes.
  /// Se o [between] falhar, a aba fica no caminho velho, e devolve false.
  /// Com [hold] (D-145), a tela não mostra "abrindo": a página fica como está
  /// até o documento novo pintar por cima.
  Future<bool> reloadTab(
    DocTab t,
    String newPath, {
    Future<bool> Function()? between,
    Duration timeout = const Duration(seconds: 3),
    bool hold = false,
  }) async {
    if (!tabs.contains(t) || _pendingOpens.contains(t)) return false;
    final screen = t == _current;
    if (t.engineId case final id?) {
      final closed = kit.events
          .firstWhere((e) => e is DocumentClosed && e.id == id)
          .then((_) => true)
          .timeout(timeout, onTimeout: () => false);
      _unloading.add(id);
      t
        ..engineId = null
        ..paperScheme = null;
      if (screen && hold && isOpen) {
        final waiting = [..._waitingInput];
        _clearTransient(keepTiles: true);
        _waitingInput.addAll(waiting);
        _held = _switching = true;
        selection = const [];
        graphic = null;
        _notifyView();
      } else if (screen) {
        // Até reabrir, nada vai ao motor: a tela mostra "abrindo".
        _clearTransient();
        docStatus = DocStatus.opening;
        notifyListeners();
      }
      kit.closeDocument(id);
      if (!await closed) {
        // O motor não confirmou: o arquivo pode estar aberto, e fica.
        _unloading.remove(id);
        if (screen && t == _current) _reopen(t);
        return false;
      }
    }
    // O que a aba tinha sem salvar saiu com o documento: a cópia de
    // recuperação dela não é mais do arquivo que volta.
    _forgetRecovery(t, null);
    final ok = await (between?.call() ?? Future.value(true));
    if (ok) {
      if (t == _current) {
        path = _openingPath = newPath;
      } else {
        t.path = t.openingPath = newPath;
      }
    }
    if (t == _current) {
      _editedSinceCopy = _recoveryDirty = false;
      _reopen(t);
      notifyListeners();
    } else {
      t
        ..commandStates = const {}
        ..editedSinceCopy = false
        ..recoveryDirty = false;
    }
    return ok;
  }

  /// Outro programa mudou o arquivo de [t] desde que o motor o leu ou gravou
  /// (D-152). Só conta o que o Quill pode salvar por cima, e só com a aba no
  /// motor: fora dele, ela lê o arquivo de novo ao voltar.
  bool changedOutside(DocTab t) {
    final screen = t == _current;
    final path = screen ? this.path : t.path;
    if (t.engineId == null ||
        path == null ||
        t.disk == null ||
        t.viewing != null ||
        (screen ? readOnly : t.readOnly)) {
      return false;
    }
    final now = DiskStamp.of(path);
    return now != null && now != t.disk;
  }

  void _removeTab(DocTab t) {
    final i = tabs.indexOf(t);
    if (i < 0) return;
    tabs.removeAt(i);
    _forgetRecovery(t, t == _current ? recovered : t.recovered);
    if (t == _current) recovered = null;
    _pendingOpens.remove(t);
    if (t != _current) return;
    _current = null;
    _held = false;
    tabRevision++;
    _switching = false;
    if (tabs.isEmpty) return;
    // A vizinha da direita, ou a da esquerda se era a última. Um instantâneo
    // volta para o capítulo de onde saiu (D-081), pelo serial: depois de
    // arrastar as abas, a da esquerda pode ser outra. Se o capítulo já
    // fechou, vale a regra de antes (a da esquerda).
    final origin = t.viewing == null
        ? null
        : tabs.where((x) => x.serial == t.origin).firstOrNull;
    final next =
        origin ??
        (t.viewing != null && i > 0
            ? tabs[i - 1]
            : tabs[i.clamp(0, tabs.length - 1)]);
    activateTab(next);
  }

  /// Fecha no motor as abas salvas usadas há mais tempo, além do limite.
  void _enforceLimit() {
    final loaded = [
      for (final t in tabs)
        if (t.engineId != null) t,
    ];
    if (loaded.length <= maxLoadedTabs) return;
    final candidates = [
      for (final t in loaded)
        if (t != _current &&
            t.path != null &&
            !t.modified &&
            !(keepLoaded?.call(t.path!) ?? false) &&
            t.status == DocStatus.open)
          t,
    ]..sort((a, b) => a.lastUsed.compareTo(b.lastUsed));
    for (final t in candidates.take(loaded.length - maxLoadedTabs)) {
      final id = t.engineId!;
      _unloading.add(id);
      t
        ..engineId = null
        ..paperScheme = null;
      kit.closeDocument(id);
    }
  }

  /// Abre numa aba nova. [path] vazio abre um documento novo. [lockOwner]: o
  /// arquivo está com outro, e abre só para leitura. [viewing]: um
  /// instantâneo (D-081), só para leitura, com esse nome na aba. Um
  /// documento novo e vazio na tela dá lugar a este quando ele abrir.
  /// [asNew]: [path] é uma cópia (a de um modelo), e o documento abre sem
  /// arquivo, como um novo.
  void open(
    String path, {
    String? lockOwner,
    RecoveryEntry? recovered,
    String? viewing,
    bool asNew = false,
    Offset? at,
  }) {
    _flushRecovery();
    final previous = _current;
    _replaceWhenOpened = previous != null && _pristine ? previous : null;
    _cameFrom = previous;
    if (previous != null) _stash(previous);
    final t = _newTab()
      ..viewing = viewing
      ..origin = viewing == null ? null : previous?.serial
      ..asNew = asNew;
    tabs.insert(previous == null ? tabs.length : tabs.indexOf(previous) + 1, t);
    _current = t;
    tabRevision++;
    // O lugar em que a pessoa parou (D-119). Ao contrário da aba que reabre,
    // a vista segue este cursor: não há rolagem guardada.
    _cursorQuiet = false;
    _cursorToRestore = at == null
        ? null
        : Rect.fromCenter(center: at, width: 2, height: 2);
    _openedAtPlace = at != null;
    _pendingOpens.add(t);
    _switching = true;
    _clearTransient();
    scrollPosition = Offset.zero;
    zoom = 1.0;
    viewColumns = 1;
    bookMode = false;
    ruler = null;
    snapshot = FodtSnapshot.empty;
    _editedSinceCopy = false;
    _recoveryDirty = false;
    this.recovered = recovered;
    t.recovered = recovered;
    this.path = null;
    documentSize = Size.zero;
    cursor = Rect.zero;
    _openingPath = path.isEmpty ? null : path;
    a11yParagraph = null;
    docStatus = DocStatus.opening;
    readOnly = lockOwner != null || viewing != null;
    this.lockOwner = lockOwner;
    selection = const [];
    commandStates.clear();
    graphic = null;
    inTable = false;
    notifyListeners();
    t.disk = DiskStamp.of(path);
    kit.open(path);
  }

  /// Fecha todos os documentos no motor e espera a confirmação. O
  /// LibreOffice deixa uma trava (.~lock) ao lado do arquivo enquanto está
  /// aberto; sair sem fechar deixa a trava, e a próxima abertura pode vir só
  /// para leitura.
  Future<void> close({Duration timeout = const Duration(seconds: 3)}) async {
    if (tabs.isEmpty) {
      if (docStatus == DocStatus.none) return;
      final closed = kit.events.firstWhere((e) => e is DocumentClosed);
      kit.close();
      await closed.timeout(timeout, onTimeout: () => const DocumentClosed());
      return;
    }
    // As de fora da tela primeiro: fechar a da tela traria outra para ela.
    for (final t in [
      for (final t in tabs)
        if (t != _current) t,
    ]) {
      await closeTab(t, timeout: timeout);
    }
    if (_current case final c?) await closeTab(c, timeout: timeout);
  }

  /// A área visível mudou (rolagem, tamanho da janela, escala).
  void setViewport(Rect visibleTwips, int scaleMilli) {
    _viewport = visibleTwips;
    if (scaleMilli != this.scaleMilli) {
      _previousScale = this.scaleMilli;
      this.scaleMilli = scaleMilli;
      notifyListeners();
    }
    if (isOpen) kit.setViewport(scaleMilli, visibleTwips);
  }

  /// Tira os ladrilhos abaixo do fim do documento, que encolheu.
  void _dropTilesPast(double height) => _tiles.removeWhere(
    (_, t) =>
        t.key.row * kit.tileSize * twipsPerPixel * 1000 / t.key.scaleMilli >=
        height,
  );

  void setZoom(double value) {
    final z =
        (value.clamp(minZoom, maxZoom) * 20).roundToDouble() /
        20; // passos de 5 %
    if (z == zoom) return;
    zoom = z;
    notifyListeners();
  }

  void zoomIn() => setZoom(zoom + 0.1);
  void zoomOut() => setZoom(zoom - 0.1);

  // ------------------------------------------------------------ edição --

  void postKey(int charCode, int keyCode) {
    if (holdsInput) return whenReady(() => postKey(charCode, keyCode));
    if (!isOpen || busy != null) return;
    userKit.postKey(KeyEventType.input, charCode: charCode, keyCode: keyCode);
    userKit.postKey(KeyEventType.up, charCode: charCode, keyCode: keyCode);
    _edited(moved: VclKey.moves(keyCode));
  }

  /// Texto confirmado pelo teclado ou pelo IME.
  void insertText(String text) {
    if (holdsInput) return whenReady(() => insertText(text));
    if (canEdit && busy == null && text.isNotEmpty) {
      final rune = text.runes.length == 1 ? text.runes.first : -1;
      if (!_composing &&
          graphic == null &&
          rune >= 0x20 &&
          rune != 0x7f &&
          rune <= 0xFFFF) {
        // Um caractere digitado vai como tecla: o autocorrigir do motor (as
        // aspas curvas, o travessão) só age nas teclas, não no texto do IME
        // (sondado, D-076). Com uma imagem selecionada, não: o Writer
        // ignora a tecla, e o texto do IME tira a seleção e digita.
        userKit.postKey(KeyEventType.input, charCode: rune);
        userKit.postKey(KeyEventType.up, charCode: rune);
      } else {
        userKit.extTextInput(text, commit: true);
      }
      _composing = false;
      _edited();
    }
  }

  /// O IME está compondo (o `´` esperando a letra): o texto confirmado
  /// fecha a composição pelo `extTextInput`.
  bool _composing = false;

  // --------------------------------------- a Estrutura ao vivo (D-047) --

  /// O painel Estrutura está aberto: a cópia se refaz numa pausa de 2 s na
  /// digitação. Fechado, não (ninguém paga por uma cópia que não vê).
  bool get liveOutline => _liveOutline;
  set liveOutline(bool v) {
    if (v == _liveOutline) return;
    _liveOutline = v;
    if (!v) {
      _outlineTimer?.cancel();
    } else if (_editedSinceCopy) {
      refreshSnapshot();
    }
  }

  bool _liveOutline = false;
  bool _editedSinceCopy = false;
  Timer? _outlineTimer;

  /// A pausa de digitação que refaz a Estrutura.
  static const outlinePause = Duration(seconds: 2);

  /// [moved]: uma tecla que só anda pelo texto.
  void _edited({bool moved = false}) {
    _editedSinceCopy = true;
    _markRecovery(moved: moved);
    if (!moved && (changesFresh || changes.isNotEmpty)) _staleChanges();
    if (!_liveOutline) return;
    _outlineTimer?.cancel();
    _outlineTimer = Timer(outlinePause, refreshSnapshot);
  }

  /// Leva o cursor ao título [e] da Estrutura. Sondado (D-047): a 24.2 não
  /// tem um comando de ir para o título; a busca do texto dele seleciona o
  /// título. Para não parar num parágrafo com o mesmo texto antes dele
  /// ("Cena 1" dentro de "Cena 10", um título repetido), vai ao começo do
  /// documento e procura uma vez a mais que as ocorrências antes do título
  /// (D-072). A vista rola até o cursor. A busca não acende o Localizar.
  /// O começo do documento ("Início do documento" na Estrutura). Não muda
  /// o documento: vale também só para leitura.
  void goToStart() {
    if (isOpen) userKit.uno('.uno:GoToStartOfDoc');
  }

  void goToHeading(OutlineEntry e) {
    if (!isOpen || e.searchKey.isEmpty) return;
    _jumpToText(e.searchKey, e.occurrence);
  }

  /// Vai ao começo e procura [key] uma vez a mais que [occurrence].
  void _jumpToText(String key, int occurrence) {
    userKit.uno('.uno:GoToStartOfDoc');
    final args = searchArgs(
      SearchQuery(key, matchCase: true),
      SearchCommand.next,
    );
    for (var i = 0; i <= occurrence; i++) {
      _headingSearches++;
      userKit.uno('.uno:ExecuteSearch', args);
    }
  }

  /// A cena (ou a ocorrência da busca no livro) a saltar quando o capítulo
  /// que está abrindo tiver a cópia.
  ({String path, int? index, TextHit? hit})? _pendingScene;

  /// As respostas da busca do salto a um título, que não são do Localizar.
  int _headingSearches = 0;

  // ------------------------------------- a busca no texto (D-050) --

  /// A cópia da busca: feita na primeira busca no texto e apagada quando a
  /// busca fecha (`endTextSearch`). A busca é modal: o documento não muda
  /// enquanto ela está aberta, então uma cópia basta.
  String? _searchCopyPath;
  Completer<bool>? _searchCopyReady;

  /// A contagem de palavras e caracteres quando a cópia foi feita (D-062):
  /// muda com o texto, e não com a página (a `statusRevision` sobe também ao
  /// rolar ou ao saltar a uma ocorrência).
  String? _searchCopyCount;

  /// As ocorrências de [query] no documento, com a página e o contexto. A
  /// cópia é lida num isolate a cada busca: o texto do livro não fica na
  /// memória do app.
  ///
  /// Com [fresh], a cópia é refeita se o documento mudou desde ela: o painel
  /// Localizar fica aberto enquanto se escreve (a busca única é modal e não
  /// precisa).
  Future<TextSearchResult> searchText(
    SearchQuery q, {
    int limit = 50,
    bool fresh = false,
  }) async {
    if (!isOpen || q.text.trim().length < 2) return TextSearchResult.empty;
    final path = await searchCopy(fresh: fresh);
    if (path == null) return TextSearchResult.empty;
    try {
      return await Isolate.run(
        () => searchOdfText(File(path).readAsStringSync(), q, limit: limit),
      );
    } on Object catch (e, stack) {
      diagnostics?.error(e, stack);
      return TextSearchResult.empty;
    }
  }

  /// A cópia da busca (um ODT plano), feita agora ou a que já está aqui; null
  /// se o motor não gravou. Com [fresh], refeita se o documento mudou desde
  /// ela. Sai com [endTextSearch].
  Future<String?> searchCopy({bool fresh = false}) async {
    if (!isOpen) return null;
    // Mudou: a contagem do motor (pega também o desfazer) ou uma edição
    // daqui (a contagem chega depois, pelo callback).
    final count = '${commandStates['.uno:StateWordCount']}#$_editSerial';
    if (fresh && _searchCopyReady != null && _searchCopyCount != count) {
      endTextSearch();
    }
    if (_searchCopyReady == null) {
      _searchCopyCount = count;
      final path = '$copyDir/$_copyPrefix$pid-${_copies++}.fodt';
      _searchCopyPath = path;
      _searchCopyReady = Completer<bool>();
      kit.exportCopy(path, 'fodt');
    }
    final ok = await _searchCopyReady!.future;
    final path = _searchCopyPath;
    return !ok || _disposed ? null : path;
  }

  /// A última cópia de recuperação da aba de fundo com o arquivo [file]
  /// (Fase 3, Etapa 6): uma aba de fundo não muda, e sair dela gravou a cópia
  /// (`_flushRecovery`). null: a aba não está aberta ou não tem cópia (sem
  /// edições desde que salvou, ou o salvamento automático desligado).
  String? backgroundCopyOf(String file) {
    final store = recovery;
    if (store == null) return null;
    for (final t in tabs) {
      // Sem olhar o "modificado" da aba: ele chega tarde (D-080). A cópia
      // existir basta, porque salvar e fechar a apagam.
      if (t == _current || t.path != file) continue;
      final copy = store.copyPath(store.idFor(t.serial));
      return File(copy).existsSync() ? copy : null;
    }
    return null;
  }

  /// Fecha a busca: a cópia sai.
  void endTextSearch() {
    // Quem ainda espera a cópia velha recebe "sem resultado", em vez de
    // esperar para sempre.
    if (_searchCopyReady case final r? when !r.isCompleted) r.complete(false);
    if (_searchCopyPath case final p?) _deleteCopy(p);
    _searchCopyPath = null;
    _searchCopyReady = null;
  }

  /// Leva o cursor a uma ocorrência e a seleciona (só ela, pelo contexto).
  void goToHit(TextHit hit) {
    if (!isOpen) return;
    // O painel Localizar, se abrir depois, mostra a palavra, não a expressão.
    search = SearchStatus(query: SearchQuery(hit.match));
    userKit.uno(
      '.uno:ExecuteSearch',
      searchArgs(SearchQuery(hit.regex, regex: true), SearchCommand.next),
    );
  }

  // ------------------------------------------ comentários (D-088) --

  String _author = '';

  /// O nome nos comentários novos (as Preferências). Vale para os
  /// documentos abertos depois: a 24.2 não troca o de um aberto.
  String get author => _author;
  set author(String v) {
    if (v == _author) return;
    _author = v;
    if (kitStatus == KitStatus.ready) kit.setAuthor(v);
  }

  /// Os comentários do documento da tela, como o motor manda. As conversas,
  /// na ordem do texto, saem de [commentThreads].
  List<DocComment> comments = const [];

  /// Muda a cada comentário novo, mudado ou apagado (o painel e a marca na
  /// página leem por ela).
  int commentRevision = 0;

  void _setComments(List<DocComment> list) {
    comments = list;
    commentRevision++;
  }

  /// Comenta a seleção (ou a palavra do cursor).
  void insertComment(String text) {
    if (text.trim().isEmpty) return;
    _edits('.uno:InsertAnnotation', commentArgs(text: text));
  }

  void replyComment(String id, String text) {
    if (text.trim().isEmpty) return;
    _edits('.uno:ReplyComment', commentArgs(id: id, text: text));
  }

  void editComment(String id, String text) =>
      _edits('.uno:EditAnnotation', commentArgs(id: id, text: text));

  /// Resolve, ou reabre um resolvido: o motor alterna.
  void toggleResolved(String id) =>
      _edits('.uno:ResolveComment', commentArgs(id: id));

  void deleteComment(String id) =>
      _edits('.uno:DeleteComment', commentArgs(id: id));

  /// Um comando que muda o documento sem passar pelo texto: o motor só diz
  /// "modificado" depois de quase meio segundo, e a uma aba que saiu da tela
  /// não diz. Sem isto, quem grava antes de mexer no arquivo (a IA, o
  /// telefone) não gravava, e lia o de antes (D-164).
  void _edits(String command, [String args = '']) {
    uno(command, args);
    if (canEdit && !isOn('.uno:ModifiedStatus')) {
      _onEvent(const CommandStateChanged('.uno:ModifiedStatus', 'true'));
    }
  }

  /// Leva o cursor ao começo do trecho comentado, e a vista rola até ele.
  void goToComment(DocComment c) {
    final r = c.range.firstOrNull ?? c.anchor;
    if (!isOpen || r == null) return;
    final at = Offset(r.left + 1, r.center.dy);
    userKit.postMouse(MouseEventType.down, at.dx.round(), at.dy.round());
    userKit.postMouse(MouseEventType.up, at.dx.round(), at.dy.round());
  }

  // ------------------------------- o controle de alterações (D-089) --

  /// A Revisão: o que se digita vira alteração (`.uno:TrackChanges`).
  bool get tracking => isOn('.uno:TrackChanges');

  /// As alterações à mostra na página (o riscado e o sublinhado do motor).
  bool get showChanges => commandStates['.uno:ShowTrackedChanges'] != 'false';

  /// Há alterações para aceitar ou rejeitar.
  bool get hasChanges => _enabled('.uno:AcceptAllTrackedChanges');

  /// As alterações, só com o painel aberto ([liveChanges]): os callbacks
  /// chegam a cada tecla na Revisão, e a lista é pedida numa pausa.
  List<TrackedChange> changes = const [];
  int changesRevision = 0;

  /// O [changes] é o do texto de agora: uma edição move os trechos.
  bool changesFresh = false;

  /// A cópia já foi pedida para esta lista (ela pode não ter o que falta).
  bool _askedTexts = false;

  /// Alguém pediu a lista com o painel fechado (o mouse sobre o texto).
  bool _peeking = false;

  (List<TrackedChange>, List<ReviewText>)? _reviewFrom;
  List<ReviewItem> _review = const [];

  /// As alterações como a pessoa as decide (D-158), na ordem do texto.
  List<ReviewItem> get review {
    final from = (changes, snapshot.review);
    if (_reviewFrom case final f?
        when identical(f.$1, from.$1) && identical(f.$2, from.$2)) {
      return _review;
    }
    _reviewFrom = from;
    return _review = reviewItems(changes, snapshot.review);
  }

  int? _pickedChange;

  /// A alteração escolhida no painel ou no texto.
  ReviewItem? get pickedReview {
    final id = _pickedChange;
    if (id == null) return null;
    for (final item in review) {
      if (item.changes.any((c) => c.index == id)) return item;
    }
    return null;
  }

  void pickReview(ReviewItem? item) {
    if (item?.id == _pickedChange) return;
    _pickedChange = item?.id;
    changesRevision++;
    notifyListeners();
  }

  /// A alteração em [twips]; null: nenhuma, ou a lista é de antes da edição.
  ReviewItem? reviewAt(Offset twips) {
    if (!changesFresh || !showChanges) return null;
    for (final item in review) {
      if (item.contains(twips)) return item;
    }
    return null;
  }

  /// O mouse parou no texto: pede a lista, se há o que mostrar e ela não é a
  /// de agora. Com o painel fechado, ninguém paga por ela ao digitar.
  void peekChanges() {
    if (changesFresh || _peeking || !hasChanges || !showChanges) return;
    _peeking = true;
    _requestChanges();
  }

  void _setChanges(List<TrackedChange> list, {bool fresh = false}) {
    changes = list;
    changesFresh = fresh;
    _peeking = false;
    if (!fresh) {
      _pickedChange = null;
      _askedTexts = false;
      _dropDecisions();
    }
    changesRevision++;
  }

  /// O texto mudou: os trechos da lista podem ter andado.
  void _staleChanges() {
    changesFresh = _askedTexts = _peeking = false;
    if (_liveChanges) {
      _changesSoon();
    } else if (changes.isNotEmpty) {
      changes = const [];
    }
  }

  /// O motor cortou um trecho que a cópia não tem: outra cópia, uma vez por
  /// lista. Ao digitar, só numa pausa, como a Estrutura.
  void _wantTexts() {
    if (_askedTexts || !reviewNeedsCopy(changes, snapshot.review)) return;
    _askedTexts = true;
    if (_liveChanges && _editedSinceCopy) {
      _outlineTimer?.cancel();
      _outlineTimer = Timer(outlinePause, refreshSnapshot);
    } else {
      refreshSnapshot();
    }
  }

  void acceptReview(ReviewItem item) => _decide([item], accept: true);
  void rejectReview(ReviewItem item) => _decide([item], accept: false);

  /// Todas as do lote [lot] (D-159), de uma vez.
  void decideLot(String lot, {required bool accept}) =>
      _decide(reviewLots(review)[lot] ?? const [], accept: accept);

  /// As marcas por decidir, e a que o motor está decidindo.
  final _toDecide = <({int index, bool accept})>[];
  int? _deciding;
  int _decidingTries = 0;

  /// Uma marca por vez: decidir a primeira pode resolver o par dela, e o motor,
  /// com um número que não existe mais, decide outra alteração, a do cursor
  /// (D-159). A seguinte só vai se a lista nova ainda a tem.
  void _decide(List<ReviewItem> items, {required bool accept}) {
    for (final item in items) {
      for (final c in item.changes) {
        _toDecide.add((index: c.index, accept: accept));
      }
    }
    if (_deciding == null) _decideNext();
  }

  void _decideNext() {
    _deciding = null;
    while (_toDecide.isNotEmpty) {
      final next = _toDecide.removeAt(0);
      if (!changes.any((c) => c.index == next.index)) continue;
      _deciding = next.index;
      _decidingTries = 0;
      (next.accept ? acceptChange : rejectChange)(next.index);
      _requestChanges();
      return;
    }
  }

  /// Chegou uma lista: a marca saiu, e vai a seguinte; ou a lista é de antes.
  void _decidedOne() {
    if (_deciding == null) return;
    if (!changes.any((c) => c.index == _deciding)) return _decideNext();
    if (++_decidingTries > 20) return _dropDecisions();
    _changesTimer?.cancel();
    _changesTimer = Timer(
      Duration(milliseconds: 10 * _decidingTries),
      _requestChanges,
    );
  }

  void _dropDecisions() {
    _toDecide.clear();
    _deciding = null;
  }

  /// Leva o cursor ao começo de [item] e o deixa escolhido.
  void goToReview(ReviewItem item) {
    pickReview(item);
    goToChange(item.lead);
  }

  bool _liveChanges = false;
  Timer? _changesTimer;
  static const changesPause = Duration(milliseconds: 300);

  bool get liveChanges => _liveChanges;
  set liveChanges(bool v) {
    if (v == _liveChanges) return;
    _liveChanges = v;
    if (v) {
      _requestChanges();
    } else {
      _changesTimer?.cancel();
      _setChanges(const []);
    }
  }

  void _requestChanges() {
    _changesTimer?.cancel();
    if (isOpen) kit.requestCommandValues('.uno:AcceptTrackedChanges');
  }

  void _changesSoon() {
    if (!_liveChanges) return;
    _changesTimer?.cancel();
    _changesTimer = Timer(changesPause, _requestChanges);
  }

  /// Liga ou desliga a Revisão; o motor alterna.
  void setTracking(bool on) {
    if (on != tracking) uno('.uno:TrackChanges');
  }

  /// Mostra ou esconde as alterações na página (não muda o documento).
  void toggleShowChanges() {
    if (isOpen) userKit.uno('.uno:ShowTrackedChanges');
  }

  static String _changeArgs(String command, int index) => jsonEncode({
    command: {'type': 'unsigned short', 'value': index},
  });

  void acceptChange(int index) => _edits(
    '.uno:AcceptTrackedChange',
    _changeArgs('AcceptTrackedChange', index),
  );
  void rejectChange(int index) => _edits(
    '.uno:RejectTrackedChange',
    _changeArgs('RejectTrackedChange', index),
  );
  void acceptAllChanges() => _edits('.uno:AcceptAllTrackedChanges');

  /// A do cursor (ou a selecionada pela anterior e a próxima).
  bool get hasCurrentChange => _enabled('.uno:AcceptTrackedChange');
  void acceptCurrentChange() => _edits('.uno:AcceptTrackedChange');
  void rejectCurrentChange() => _edits('.uno:RejectTrackedChange');
  void rejectAllChanges() => _edits('.uno:RejectAllTrackedChanges');

  /// Seleciona a alteração seguinte (ou a anterior) a partir da escolhida, ou
  /// do cursor. Sem a lista (o painel fechado), quem anda é o motor.
  void nextChange({bool back = false}) {
    if (isOpen && changesFresh && review.isNotEmpty) {
      final list = review;
      var at = list.indexWhere((r) => r.id == pickedReview?.id);
      if (at >= 0) {
        at += back ? -1 : 1;
      } else {
        // A primeira que começa depois do cursor.
        at = list.indexWhere((r) {
          final s = startOf(r.lead.range);
          if (s == null) return false;
          return (s.top - cursor.top).abs() > 20
              ? s.top > cursor.top
              : s.left > cursor.left;
        });
        if (at < 0) at = back ? list.length : 0;
        if (back) at--;
      }
      goToReview(list[at % list.length]);
      return;
    }
    if (isOpen) {
      userKit.uno(
        back ? '.uno:PreviousTrackedChange' : '.uno:NextTrackedChange',
      );
    }
  }

  /// Leva o cursor ao começo da alteração.
  void goToChange(TrackedChange c) {
    final r = startOf(c.range);
    if (!isOpen || r == null) return;
    userKit.postMouse(
      MouseEventType.down,
      (r.left + 1).round(),
      r.center.dy.round(),
    );
    userKit.postMouse(
      MouseEventType.up,
      (r.left + 1).round(),
      r.center.dy.round(),
    );
  }

  // ------------------------------------------ várias páginas (D-047) --

  /// Quantas páginas lado a lado, e se é o modo livro (a primeira sozinha, à
  /// direita; depois, as pares à esquerda).
  int viewColumns = 1;
  bool bookMode = false;

  /// Manda o `.uno:ViewLayout` só se mudou.
  void setViewLayout({required int columns, bool book = false}) {
    if (!isOpen || (columns == viewColumns && book == bookMode)) return;
    viewColumns = columns;
    bookMode = book;
    // As colunas seguem o zoom sozinhas (D-047): não é uma ação da pessoa.
    kit.uno(
      '.uno:ViewLayout',
      '{"ViewLayout.Columns":{"type":"short","value":$columns},"ViewLayout.BookMode":{"type":"boolean","value":$book}}',
    );
    notifyListeners();
  }

  /// A pré-edição foi cancelada (o `´` e depois Esc): o motor tira o `´` e
  /// sai do modo de entrada composta. Sem isso, o `´` ficava no texto.
  void cancelComposition() {
    _composing = false;
    if (canEdit) userKit.extTextInput('', commit: true);
  }

  /// Pré-edição do IME (o `´` antes do `a`): aparece no documento, mas a
  /// próxima chamada a substitui.
  void composeText(String text) {
    if (!canEdit) return;
    _composing = text.isNotEmpty;
    userKit.extTextInput(text, commit: false);
  }

  void postMouse(
    MouseEventType type,
    Offset twips, {
    int count = 1,
    int buttons = 1,
    int modifier = 0,
  }) {
    if (isOpen) {
      userKit.postMouse(
        type,
        twips.dx.round(),
        twips.dy.round(),
        count: count,
        buttons: buttons,
        modifier: modifier,
      );
    }
  }

  /// Um comando do motor que muda o documento. No modo só leitura, nada.
  void uno(String command, [String args = '']) {
    if (!canEdit) return;
    userKit.uno(command, args);
    _markRecovery();
  }

  /// O Ctrl+Z e o Ctrl+Y vão com o `Repair` (C4, sondado na 24.2): o
  /// grupo de desfazer de uma macro (a cena nova) não leva a vista, e o LOK
  /// só desfaz a ação "de outra vista" assim. O Quill tem uma vista por
  /// documento, então o `Repair` só tira essa trava.
  void undo() => uno('.uno:Undo', _repair);
  static const _repair = '{"Repair":{"type":"boolean","value":true}}';

  /// Manter o parágrafo na mesma página que o seguinte (D-061, sondado na
  /// 24.2: o `ParaKeepTogether` vira o `fo:keep-with-next`). O motor não diz
  /// o estado, e sem o valor o comando não alterna.
  void setKeepWithNext(bool keep) => uno(
    '.uno:ParaKeepTogether',
    '{"ParaKeepTogether":{"type":"boolean","value":$keep}}',
  );

  /// Não dividir as linhas do parágrafo entre duas páginas (o `ParaSplit`
  /// falso vira o `fo:keep-together`).
  void setKeepLinesTogether(bool keep) => uno(
    '.uno:ParaSplit',
    '{"ParaSplit":{"type":"boolean","value":${!keep}}}',
  );
  void redo() => uno('.uno:Redo', _repair);
  void selectAll() {
    if (isOpen) userKit.uno('.uno:SelectAll');
  }

  void applyParagraphStyle(String style) => uno(
    '.uno:StyleApply',
    '{"Style":{"type":"string","value":${_json(style)}},"FamilyName":{"type":"string","value":"ParagraphStyles"}}',
  );

  void setFontName(String name) => uno(
    '.uno:CharFontName',
    '{"CharFontName.FamilyName":{"type":"string","value":${_json(name)}}}',
  );

  void setFontSize(double points) => uno(
    '.uno:FontHeight',
    '{"FontHeight.Height":{"type":"float","value":$points}}',
  );

  static String _json(String s) =>
      '"${s.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';

  void applyCharacterStyle(String style) => uno(
    '.uno:StyleApply',
    '{"Style":{"type":"string","value":${_json(style)}},"FamilyName":{"type":"string","value":"CharacterStyles"}}',
  );

  /// Cria um estilo de parágrafo com a formatação do parágrafo do cursor, e
  /// já o aplica. O motor responde "success: false", mas cria (D-030).
  void newStyleFromSelection(String name) {
    uno(
      '.uno:StyleNewByExample',
      '{"Param":{"type":"string","value":${_json(name)}},"Family":{"type":"short","value":2}}',
    );
    refreshStyles();
    refreshSnapshot();
  }

  /// Muda o estilo [name] para ficar como o parágrafo do cursor.
  void updateStyleFromSelection(String name) {
    uno(
      '.uno:StyleUpdateByExample',
      '{"StyleName":{"type":"string","value":${_json(name)}},"Family":{"type":"short","value":2}}',
    );
    refreshSnapshot();
  }

  // ------------------------- a página, as notas e os links (D-075, D-076) --

  /// As cópias que alguém espera (`exportTo`): o caminho e o aviso.
  final _copyWaiters = <String, Completer<bool>>{};

  /// Uma mudança de estilos pela cópia em andamento (uma por vez).
  bool _patching = false;

  /// O link em que o cursor está (o callback 1 traz, D-076).
  DocLink? link;

  /// Um Ctrl+clique esperando o cursor (`expectLinkClick`).
  bool _linkClick = false;
  Timer? _linkClickTimer;
  void Function()? _linkOtherwise;

  /// O Ctrl+clique parou num link: a página pergunta se abre.
  void Function(DocLink link)? onLinkClicked;

  // ------------------------------- o salvamento automático (D-073) --

  /// Onde ficam as cópias de recuperação; null: nenhuma (os testes que não
  /// pedem, o `--bench`).
  RecoveryStore? recovery;

  /// A preferência (ligada por padrão). Desligar apaga as cópias da sessão.
  bool get autosave => _autosave;
  set autosave(bool v) {
    if (v == _autosave) return;
    _autosave = v;
    if (v) {
      if (_recoveryDirty) _scheduleAutosave();
    } else {
      _autosaveTimer?.cancel();
      _autosaveTimer = null;
      recovery?.deleteSession();
    }
  }

  bool _autosave = true;

  /// De quanto em quanto tempo, com alterações, e a pausa da digitação que
  /// a cópia espera (ela ocupa a fila do motor: ~0,3 s num capítulo de 30
  /// páginas, ~0,65 s num documento de 300).
  static Duration autosaveEvery = const Duration(seconds: 60);
  static Duration autosavePause = const Duration(seconds: 2);

  /// O nome que a cópia guarda ("Dustland — A poeira"): o Workspace põe,
  /// porque sabe do livro. null: o nome do arquivo.
  String? Function(String? path)? recoveryTitle;

  /// A cópia recuperada que esta aba abriu (até ser salva ou fechada).
  RecoveryEntry? recovered;

  /// Mudou desde a última cópia de recuperação.
  bool _recoveryDirty = false;

  /// Sobe a cada edição mandada daqui (a cópia da busca sabe que ficou velha).
  int _editSerial = 0;
  DateTime _lastEdit = DateTime.fromMillisecondsSinceEpoch(0);

  /// Há quanto tempo ninguém escreve no documento da tela.
  Duration get quietFor => DateTime.now().difference(_lastEdit);
  Timer? _autosaveTimer;

  /// As cópias que o motor está gravando: o caminho e de que aba.
  final _recoveryWrites =
      <String, ({DocTab tab, String id, String? original, String? title})>{};

  void _markRecovery({bool moved = false}) {
    _editSerial++;
    _recoveryDirty = true;
    _lastEdit = DateTime.now();
    // Uma edição logo depois de salvar (D-154): a 24.2 não avisa que o
    // documento voltou a ter o que salvar, porque para ela o "modificado" nem
    // chegou a mudar. Sem isto, fechar perderia o texto sem perguntar.
    if (!moved &&
        !isOn('.uno:ModifiedStatus') &&
        _lastEdit.difference(_savedAt) < savedSettle) {
      _onEvent(const CommandStateChanged('.uno:ModifiedStatus', 'true'));
    }
    _scheduleAutosave();
  }

  /// Quando o motor disse que salvou, e quanto o aviso de "modificado" dele
  /// ainda pode faltar (medido: até uns 100 ms).
  DateTime _savedAt = DateTime(0);
  static const savedSettle = Duration(seconds: 1);

  /// Uma edição de agora há pouco, que o motor pode ainda não ter avisado.
  bool get justEdited => DateTime.now().difference(_lastEdit) < savedSettle;

  void _scheduleAutosave([Duration? after]) {
    if (!_autosave || recovery == null) return;
    if (after == null && _autosaveTimer != null) return;
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(after ?? autosaveEvery, _autosaveTick);
  }

  void _autosaveTick() {
    _autosaveTimer = null;
    if (_disposed || !_recoveryDirty) return;
    // Abrindo, salvando ou trocando de aba: tenta depois da pausa.
    if (busy != null || _switching || !isOpen) {
      return _scheduleAutosave(autosavePause);
    }
    final quiet = DateTime.now().difference(_lastEdit);
    if (quiet < autosavePause) return _scheduleAutosave(autosavePause - quiet);
    _writeRecovery();
  }

  /// Sair da aba da tela (outra aba, ou abrir uma nova) é uma pausa: a cópia
  /// sai agora, antes da troca na fila do motor.
  void _flushRecovery() {
    _autosaveTimer?.cancel();
    _autosaveTimer = null;
    if (_recoveryDirty && !_switching && isOpen && busy == null) {
      _writeRecovery(leaving: true);
    }
  }

  /// Com [leaving] (a aba vai para o fundo), grava mesmo sem o "modificado":
  /// o motor avisa a mudança bem depois da edição (visto na integração, D-080),
  /// e uma aba de fundo não grava outra cópia. Se ela desfez tudo, a próxima
  /// cópia, quando voltar à tela, apaga.
  void _writeRecovery({bool leaving = false}) {
    final store = recovery, tab = _current;
    if (store == null || tab == null || !_autosave || readOnly) return;
    final id = store.idFor(tab.serial);
    if (!leaving && !isOn('.uno:ModifiedStatus')) {
      // Desfez tudo (o arquivo já é o documento), ou o motor ainda não avisou
      // a mudança. A marca de edição fica: o aviso pede a cópia de novo, e
      // sair da aba a grava (salvar tira a marca).
      store.delete(id);
      return;
    }
    _recoveryDirty = false;
    if (!store.ensureDir()) return;
    final at = store.writingPath(id);
    if (_recoveryWrites.containsKey(at)) {
      // A anterior ainda está na fila do motor: esta vai depois dela.
      _recoveryDirty = true;
      return _scheduleAutosave(autosavePause);
    }
    // Uma gravação desta aba ainda na fila: a nova a substitui.
    _recoveryWrites[at] = (
      tab: tab,
      id: id,
      original: path ?? recovered?.original,
      title: recoveryTitle?.call(path) ?? recovered?.title,
    );
    kit.exportCopy(at, 'odt');
  }

  void _recoveryWritten(
    ({DocTab tab, String id, String? original, String? title}) w, {
    required bool ok,
  }) {
    final store = recovery;
    if (store == null) return;
    if (!ok || !tabs.contains(w.tab)) {
      // Falhou, ou a aba fechou no meio (fechar já apagou a cópia).
      store.dropWriting(w.id);
      return;
    }
    store.commit(w.id, original: w.original, title: w.title);
    // A cópia nova tem tudo: a recuperada que a aba abriu sai (no Linux, o
    // motor continua lendo o arquivo aberto mesmo apagado).
    final adopted = w.tab == _current ? recovered : w.tab.recovered;
    if (adopted != null && adopted.id != w.id) store.delete(adopted.id);
  }

  /// A aba salvou ou fechou: as cópias dela (e a recuperada que ela abriu)
  /// não servem mais.
  void _forgetRecovery(DocTab t, RecoveryEntry? adopted) {
    final store = recovery;
    if (store == null) return;
    store.delete(store.idFor(t.serial));
    if (adopted != null) store.delete(adopted.id);
  }

  // --------------------------------------------------- a cópia (D-044) --

  /// O que se sabe do documento pela última cópia temporária: as
  /// propriedades dos estilos, as fontes declaradas e os títulos.
  FodtSnapshot snapshot = FodtSnapshot.empty;

  /// A cópia em andamento (o caminho), e se outra foi pedida no meio.
  String? _exporting;
  bool _exportAgain = false;
  int _copies = 0;

  /// Onde vão as cópias: o `$XDG_RUNTIME_DIR` fica na memória e é só do
  /// usuário; sem ele, a pasta temporária.
  static String get copyDir =>
      copyDirOverride ??
      Platform.environment['XDG_RUNTIME_DIR'] ??
      Directory.systemTemp.path;

  /// Os testes põem as cópias numa pasta deles (test/flutter_test_config.dart).
  @visibleForTesting
  static String? copyDirOverride;

  /// O começo do nome das cópias deste processo.
  static String get copyPrefixOfThisProcess => '$_copyPrefix$pid-';
  static const _copyPrefix = 'psito-quill-copia-';

  /// Pede uma cópia nova. Ao abrir, ao salvar e ao mudar um estilo; nunca a
  /// cada tecla (a cópia grava o documento inteiro na fila do motor).
  void refreshSnapshot() {
    if (!isOpen) return;
    _editedSinceCopy = false;
    if (_exporting != null) {
      _exportAgain = true;
      return;
    }
    final path = '$copyDir/$_copyPrefix$pid-${_copies++}.fodt';
    _exporting = path;
    kit.exportCopy(path, 'fodt');
  }

  Future<void> _readCopy(String path) async {
    final tab = _current;
    FodtSnapshot? snap;
    try {
      snap = await Isolate.run(() => parseFodt(File(path).readAsStringSync()));
    } on Object catch (e, stack) {
      diagnostics?.error(e, stack);
      snap = null;
    } finally {
      _deleteCopy(path);
    }
    if (_disposed || snap == null || !isOpen) return;
    if (tab != _current) {
      // Trocou de aba no meio: a cópia é da outra.
      tab?.snapshot = snap;
      return;
    }
    if (!identical(snapshot.review, snap.review)) changesRevision++;
    snapshot = snap;
    _forgetOldStates();
    _takePendingScene();
    notifyListeners();
  }

  /// O que o documento reaberto não disse até a cópia chegar era do de antes
  /// (D-145): a 24.2 às vezes não manda a contagem ao abrir (D-054), e vale a
  /// da cópia. Fora do [_readCopy]: uma função ali que use o controlador o
  /// levaria junto para o isolate, que o recusa.
  void _forgetOldStates() {
    commandStates.removeWhere((k, _) => _oldStates.contains(k));
    _oldStates.clear();
  }

  /// A cópia tem o texto do livro: sai assim que é lida (com a trava que o
  /// LibreOffice deixa ao lado).
  static void _deleteCopy(String path) {
    final f = File(path);
    for (final victim in [
      f,
      File('${f.parent.path}/.~lock.${f.uri.pathSegments.last}#'),
    ]) {
      try {
        if (victim.existsSync()) victim.deleteSync();
      } on FileSystemException {
        // Já foi.
      }
    }
  }

  /// Cópias de uma sessão que caiu antes de apagar (o perfil só aceita um
  /// Quill por vez, então nenhuma é de outro processo vivo).
  static void cleanStaleCopies() {
    try {
      for (final f in Directory(copyDir).listSync().whereType<File>()) {
        if (f.uri.pathSegments.last.startsWith(_copyPrefix)) {
          _deleteCopy(f.path);
        }
      }
    } on FileSystemException {
      // Sem acesso à pasta: nada a limpar.
    }
  }

  void refreshStyles() {
    if (isOpen) kit.requestCommandValues('.uno:StyleApply');
  }

  // --------------------------------------------- caractere e parágrafo --

  /// [rgb] null volta à cor automática.
  void setFontColor(int? rgb) =>
      uno('.uno:Color', '{"Color.Color":{"type":"long","value":${rgb ?? -1}}}');

  /// [rgb] null tira o realce.
  void setHighlight(int? rgb) => uno(
    '.uno:CharBackColor',
    '{"CharBackColor.Color":{"type":"long","value":${rgb ?? -1}}}',
  );

  /// Recuos em cm. Os nomes "LRSpace.*" são os que o 24.2 aceita (D-032).
  void setIndents({double? left, double? right, double? firstLine}) {
    final args = {
      if (left != null) 'LRSpace.LeftMargin': _mm100(left),
      if (right != null) 'LRSpace.RightMargin': _mm100(right),
      if (firstLine != null) 'LRSpace.FirstLineIndent': _mm100(firstLine),
    };
    if (args.isEmpty) return;
    uno(
      '.uno:LeftRightParaMargin',
      '{${args.entries.map((e) => '"${e.key}":{"type":"long","value":${e.value}}').join(',')}}',
    );
  }

  /// Entrelinhas proporcional, em %.
  void setLineSpacing(int percent) => uno(
    '.uno:LineSpacing',
    '{"LineSpacing.Mode":{"type":"short","value":0},"LineSpacing.Height":{"type":"short","value":$percent}}',
  );

  /// Mais (ou menos) espaço antes e depois do parágrafo, em passos do motor.
  /// O `.uno:ULSpacing` com valores não funciona no 24.2 (D-032).
  void changeParagraphSpacing({required bool increase}) =>
      uno(increase ? '.uno:ParaspaceIncrease' : '.uno:ParaspaceDecrease');

  static int _mm100(double cm) => (cm * 1000).round();

  // ------------------------------------------------------------ página --

  void setPageSize(PageSize size) {
    final (w, h) = landscape
        ? (size.height, size.width)
        : (size.width, size.height);
    uno(
      '.uno:AttributePageSize',
      '{"AttributePageSize.Width":{"type":"long","value":$w},"AttributePageSize.Height":{"type":"long","value":$h}}',
    );
    // A régua vertical lê as margens da cópia (D-046).
    refreshSnapshot();
  }

  /// Na 24.2, o `.uno:AttributePage` só muda a marca da orientação, e a
  /// página continua do mesmo jeito. Como no painel lateral do LibreOffice,
  /// o Quill troca a largura e a altura antes (D-036).
  void setLandscape(bool value) {
    if (pageSizeMm100 case (final w, final h)) {
      final (long, short) = w > h ? (w, h) : (h, w);
      final (nw, nh) = value ? (long, short) : (short, long);
      uno(
        '.uno:AttributePageSize',
        '{"AttributePageSize.Width":{"type":"long","value":$nw},"AttributePageSize.Height":{"type":"long","value":$nh}}',
      );
    }
    uno(
      '.uno:AttributePage',
      '{"AttributePage.Landscape":{"type":"boolean","value":$value}}',
    );
    // A régua vertical lê as margens da cópia (D-046).
    refreshSnapshot();
  }

  /// O tamanho da página, em 1/100 mm. O motor não diz, e o Quill tira do
  /// tamanho do documento: no LOK, o Writer põe [_pageGap] twips em volta e
  /// entre as páginas (medido na 24.2). Vale para documentos com um tamanho
  /// de página só. Com páginas lado a lado, a pilha é de fileiras, e a
  /// largura vem da régua do motor.
  (int, int)? get pageSizeMm100 {
    if (documentSize.isEmpty) return null;
    final pages = page?.$2 ?? 1;
    final rows = bookMode
        ? pages ~/ 2 + 1
        : (pages + viewColumns - 1) ~/ viewColumns;
    int mm100(double twips) => (twips * 2540 / 1440).round();
    final w = viewColumns > 1
        ? ruler?.pageWidth
        : mm100(documentSize.width - 2 * _pageGap);
    final h = (documentSize.height - _pageGap) / rows - _pageGap;
    if (w == null || w <= 0 || h <= 0) return null;
    return (w, mm100(h));
  }

  static const _pageGap = 284;

  void setPageMargins(PageMargins m) {
    uno(
      '.uno:PageLRMargin',
      '{"PageLRMargin.Left":{"type":"long","value":${_mm100(m.left)}},"PageLRMargin.Right":{"type":"long","value":${_mm100(m.right)}}}',
    );
    uno(
      '.uno:PageULMargin',
      '{"PageULMargin.Upper":{"type":"long","value":${_mm100(m.top)}},"PageULMargin.Lower":{"type":"long","value":${_mm100(m.bottom)}}}',
    );
    // A régua vertical lê as margens da cópia (D-046).
    refreshSnapshot();
  }

  // ------------------------- o parágrafo avançado e as propriedades (D-091) --

  /// A cor de fundo dos parágrafos da seleção; [rgb] null tira. O motor só
  /// diz a cor depois de mudá-la, não ao mover o cursor: não há "a atual".
  void setParagraphBackground(int? rgb) => uno(
    '.uno:BackgroundColor',
    '{"BackgroundColor":{"type":"long","value":${rgb ?? -1}}}',
  );

  /// Os lados com borda do parágrafo do cursor (o motor não diz a largura nem
  /// a cor). null: ele ainda não disse.
  int? get paragraphBorderSides =>
      borderSidesFromState(commandStates['.uno:BorderOuter']);

  /// As tabulações do parágrafo do cursor, pela régua, medidas do recuo do
  /// parágrafo (a medida da API e da janela).
  List<TabStopSpec> get paragraphTabs =>
      tabsFromRuler(ruler, leftIndentMm100: _leftIndentMm100);

  /// O recuo esquerdo do parágrafo do cursor, em 1/100 mm.
  int get _leftIndentMm100 =>
      ((paragraphIndents['left'] ?? (ruler?.indent ?? 0) / 1000) * 1000)
          .round();

  /// "Não adicionar intervalo entre parágrafos do mesmo estilo", pelo
  /// estilo do parágrafo do cursor: o motor não diz o do parágrafo.
  bool get noSpaceSameStyleOfStyle =>
      (paragraphStyleId == null
          ? null
          : snapshot.styles[paragraphStyleId]?.noSpaceSameStyle) ??
      false;

  void setNoSpaceSameStyle(bool on) => uno(quillMacro('Intervalo', [on]));

  void setParagraphBorders(BorderSpec b) => uno(
    quillMacro('Bordas', [
      b.sides & BorderSides.box,
      b.weight.mm100,
      b.color & 0xFFFFFF,
      b.distanceMm100.clamp(0, 5000),
    ]),
  );

  /// Volta às tabulações do estilo (a única que ainda grava a lista, e é
  /// para apagar: as outras vão por diferença, D-102).
  void resetTabStops() =>
      uno(quillMacro('Tabulacoes', [tabsMacroArg(const [])]));

  /// Uma tabulação a mais em cada parágrafo da seleção, ou o tipo trocado se
  /// já há uma ali. [positionMm100] é do recuo do parágrafo (D-102).
  void putTabStop(
    int positionMm100,
    TabAlign align, [
    TabLeader leader = TabLeader.none,
  ]) {
    if (!canEdit) return;
    uno(
      quillMacro('PorTabulacao', [
        positionMm100.clamp(0, 999999),
        align.api,
        leader.char,
      ]),
    );
  }

  void removeTabStop(int positionMm100) {
    if (!canEdit) return;
    uno(quillMacro('TirarTabulacao', [positionMm100.clamp(0, 999999)]));
  }

  /// Anda com a tabulação, com o mesmo tipo e preenchimento (um Ctrl+Z só).
  void moveTabStop(int fromMm100, int toMm100) {
    if (!canEdit) return;
    uno(
      quillMacro('MoverTabulacao', [
        fromMm100.clamp(0, 999999),
        toMm100.clamp(0, 999999),
      ]),
    );
  }

  // ---------------------------- o Tab e o Backspace que recuam (D-102) --

  /// A preferência "Tab no começo do parágrafo recua" (Settings.tabIndents).
  bool tabIndents = true;

  /// O Tab, o Shift+Tab ou o Backspace: se o cursor está no x da primeira
  /// linha (e não há seleção, tabela nem lista), vai à macro que confere o
  /// começo do parágrafo, pelo [userKit] (é entrada da pessoa), e devolve
  /// true. false: quem chama manda a tecla ao motor, sem macro.
  bool indentKey(IndentKey key) {
    if (!canEdit) return false;
    final route = indentRouteFor(
      key,
      enabled: tabIndents,
      hasSelection: hasSelection,
      inTable: inTable,
      inList: isOn('.uno:DefaultBullet') || isOn('.uno:DefaultNumbering'),
      caretAtFirstLine: caretAtFirstLine(
        cursor: cursor,
        ruler: ruler,
        leftCm: paragraphIndents['left'] ?? (ruler?.indent ?? 0) / 1000,
        firstLineCm: paragraphIndents['firstline'] ?? 0,
        pxPerTwip: zoom / 15,
      ),
    );
    if (route == IndentRoute.key) return false;
    uno(switch (key) {
      IndentKey.tab => quillMacro('RecuoNoTab', [0]),
      IndentKey.shiftTab => quillMacro('RecuoNoTab', [1]),
      IndentKey.backspace => quillMacro('RecuoNoBackspace'),
    });
    return true;
  }

  @visibleForTesting
  void debugSetCursorQuiet(bool on) => _cursorQuiet = on;

  /// O que a janela do parágrafo mudou, cada parte por um comando.
  void applyParagraph(ParagraphChanges c) {
    if (!canEdit || c.isEmpty) return;
    if (c.clearBackground) {
      setParagraphBackground(null);
    } else if (c.background case final rgb?) {
      setParagraphBackground(rgb);
    }
    if (c.noSpaceSameStyle case final on?) setNoSpaceSameStyle(on);
    if (c.borders case final b?) setParagraphBorders(b);
    if (c.tabs case final after?) {
      // Só a diferença: o preenchimento que o motor tem e a régua não lê
      // fica como está (D-102, o defeito 1 do M5).
      final d = tabsDiff(paragraphTabs, after);
      for (final r in d.removed) {
        removeTabStop(r.positionMm100);
      }
      for (final a in [...d.added, ...d.changed]) {
        putTabStop(a.positionMm100, a.align, a.leader);
      }
    }
  }

  /// O título, o assunto, o autor, as etiquetas e o comentário. Não entram no
  /// Ctrl+Z; o documento fica modificado.
  void setDocumentProperties(DocProperties p) {
    if (!canEdit) return;
    uno(propertiesMacro(p));
    refreshSnapshot();
  }

  // ------------------------------------- as referências (D-090) --

  /// O sumário no começo do parágrafo do cursor, até [levels] níveis.
  void insertToc(String title, {int levels = 3}) =>
      uno(quillMacro('Sumario', [MacroText(title), levels.clamp(1, 10)]));

  /// A tabela das legendas do tipo [kind] (as figuras ou as tabelas).
  void insertCaptionTable(String title, CaptionKind kind) =>
      uno(quillMacro('Figuras', [MacroText(title), MacroName(kind.sequence)]));

  /// O índice remissivo, com as entradas marcadas.
  void insertIndex(String title) =>
      uno(quillMacro('Remissivo', [MacroText(title)]));

  /// Atualiza os sumários, os índices e as referências do documento. O
  /// `.uno:UpdateAllIndexes` numa aba aberta trava a edição depois, na 24.2:
  /// vai pela macro.
  void updateIndexes() {
    uno(quillMacro('Atualizar'));
    refreshSnapshot();
  }

  /// A seleção vira uma entrada do índice remissivo; com [all], cada
  /// ocorrência dela (a palavra inteira, com as mesmas maiúsculas).
  void markIndexEntry({bool all = false}) {
    if (!hasSelection) return;
    uno(quillMacro('MarcarEntrada', [all]));
  }

  /// A legenda depois da imagem selecionada ou da tabela do cursor, com o
  /// [label] ("Figura") e o número; o cursor fica no fim, para o texto.
  void insertCaption(CaptionKind kind, String label) {
    if (graphic == null && !inTable) return;
    uno(quillMacro('Legenda', [MacroText(label), MacroName(kind.engineName)]));
    refreshSnapshot();
  }

  void insertBookmark(String name) {
    uno('.uno:InsertBookmark', bookmarkArgs(name.trim()));
    refreshSnapshot();
  }

  /// Ir não muda o documento: vale também só para leitura.
  void goToBookmark(String name) {
    if (!isOpen) return;
    userKit.uno(quillMacro('IrMarcador', [MacroText(name)]));
  }

  void deleteBookmark(String name) {
    uno('.uno:DeleteBookmark', bookmarkArgs(name));
    refreshSnapshot();
  }

  /// A referência ao título [index] da Estrutura. O título ganha um marcador
  /// de referência, se ainda não tem.
  void insertHeadingRef(int index, RefFormat format) {
    final outline = snapshot.outline;
    if (index < 0 || index >= outline.length) return;
    uno(
      headingRefMacro(
        index,
        outline[index].text,
        newHeadingMark(DateTime.now(), _headingMarks++),
        format,
      ),
    );
  }

  int _headingMarks = 0;

  /// A referência a um marcador: deste capítulo, ou de outro do livro (o
  /// compilar junta tudo; aqui ela mostra o erro do motor até lá).
  void insertBookmarkRef(String name, RefFormat format) =>
      uno('.uno:InsertField', bookmarkRefArgs(name, format));

  void insertCaptionRef(CaptionEntry caption, RefFormat format) =>
      uno('.uno:InsertField', captionRefArgs(caption, format));

  // ---------------------------------------------- imagens e tabelas --

  void insertImage(String path) => uno(
    '.uno:InsertGraphic',
    '{"FileName":{"type":"string","value":${_json(Uri.file(path).toString())}}}',
  );

  /// Arrasta a imagem selecionada de [from] para [to] (twips): pela alça,
  /// redimensiona; pelo meio, move.
  void dragGraphic(Offset from, Offset to) {
    if (!canEdit || graphic == null) return;
    userKit.setGraphicSelection(
      GraphicDrag.start,
      from.dx.round(),
      from.dy.round(),
    );
    userKit.setGraphicSelection(GraphicDrag.end, to.dx.round(), to.dy.round());
  }

  /// Muda o tamanho da imagem selecionada, em cm (a aba Imagem, D-043).
  ///
  /// A 24.2 não aceita o `.uno:Size` com valores; o tamanho vai pelas alças,
  /// como o mouse. A alça do canto sempre mantém a proporção (manda a
  /// largura); sem a proporção, vai a alça da direita e, quando o novo
  /// retângulo chega, a de baixo.
  void setGraphicSizeCm({
    double? width,
    double? height,
    required bool keepRatio,
  }) {
    final r = graphic;
    if (!canEdit || r == null || r.isEmpty) return;
    double twips(double cm) => cm * 1440 / 2.54;
    if (keepRatio) {
      final w = width != null
          ? twips(width)
          : twips(height!) * r.width / r.height;
      dragGraphic(
        r.bottomRight,
        Offset(r.left + w, r.top + w * r.height / r.width),
      );
      return;
    }
    if (width != null) {
      // Antes da alça: a resposta do motor pode chegar logo.
      _pendingGraphicHeight = height == null ? null : twips(height);
      dragGraphic(r.centerRight, Offset(r.left + twips(width), r.center.dy));
    } else if (height != null) {
      dragGraphic(r.bottomCenter, Offset(r.center.dx, r.top + twips(height)));
    }
  }

  /// A altura que falta, sem a proporção: vai quando o motor manda o
  /// retângulo depois da largura.
  double? _pendingGraphicHeight;

  void insertTable(int rows, int columns) => uno(
    '.uno:InsertTable',
    '{"Rows":{"type":"long","value":$rows},"Columns":{"type":"long","value":$columns}}',
  );

  // ------------------------------------------------- localizar e trocar --

  void find(SearchQuery q, {bool backward = false}) =>
      _search(q, SearchCommand.next, backward: backward);

  /// Acha todas: conta e seleciona.
  void findAll(SearchQuery q) => _search(q, SearchCommand.all);

  /// Troca a ocorrência selecionada e vai para a próxima.
  void replace(SearchQuery q, String replacement) {
    if (canEdit) _search(q, SearchCommand.replace, replacement: replacement);
  }

  /// Troca todas. O motor não diz quantas: o Quill conta antes (D-031).
  void replaceAll(SearchQuery q, String replacement) {
    if (!canEdit || q.isEmpty) return;
    _countingForReplace = true;
    search = SearchStatus(query: q);
    userKit.uno('.uno:ExecuteSearch', searchArgs(q, SearchCommand.all));
    userKit.uno(
      '.uno:ExecuteSearch',
      searchArgs(q, SearchCommand.replaceAll, replacement: replacement),
    );
  }

  bool _countingForReplace = false;

  void _search(
    SearchQuery q,
    SearchCommand c, {
    String replacement = '',
    bool backward = false,
  }) {
    if (!isOpen || q.isEmpty) return;
    // Uma resposta perdida do salto a um título não engole a do Localizar.
    _headingSearches = 0;
    search = SearchStatus(query: q);
    userKit.uno(
      '.uno:ExecuteSearch',
      searchArgs(q, c, replacement: replacement, backward: backward),
    );
  }

  void clearSearch() {
    search = const SearchStatus();
    searchHighlights = const [];
    notifyListeners();
  }

  // ------------------------------------------------ menu de contexto --

  /// Clique direito em [twips]: o motor responde com o menu dele
  /// (sugestões de ortografia, se a palavra estiver errada).
  void requestContextMenu(Offset twips) {
    if (!isOpen) return;
    _contextAt = twips;
    final (x, y) = (twips.dx.round(), twips.dy.round());
    userKit.postMouse(MouseEventType.down, x, y, buttons: 4);
    userKit.postMouse(MouseEventType.up, x, y, buttons: 4);
  }

  void clearContextMenu() {
    if (contextMenu == null) return;
    contextMenu = null;
    notifyListeners();
  }

  /// Um item do menu do motor (".uno:SpellCheckApplySuggestion?...").
  void runEngineCommand(String command) {
    if (command.isEmpty) return;
    if (canEdit || command == '.uno:Copy') userKit.uno(command);
  }

  /// Os idiomas com ortografia instalada (pedidos uma vez, ao abrir).
  List<DocLanguage> languages = const [];

  /// O idioma onde está o cursor (ou o da seleção).
  DocLanguage? get language =>
      parseLanguage(commandStates['.uno:LanguageStatus']);

  /// Muda o idioma da seleção ou, sem seleção, do parágrafo (D-063): [name]
  /// é o nome que o motor deu na lista; null tira a verificação; [reset]
  /// volta ao idioma do estilo.
  void setLanguage(String? name, {bool reset = false}) {
    if (!canEdit) return;
    final where = hasSelection ? 'Current_' : 'Paragraph_';
    final what = reset ? 'RESET_LANGUAGES' : name ?? 'LANGUAGE_NONE';
    userKit.uno(
      '.uno:LanguageStatus',
      jsonEncode({
        'Language': {'type': 'string', 'value': '$where$what'},
      }),
    );
    _edited();
  }

  /// Liga e desliga a ortografia automática (os sublinhados vermelhos).
  void toggleSpellOnline() {
    if (isOpen) userKit.uno('.uno:SpellOnline');
  }

  // ---------------------------------------------- copiar, recortar, colar --
  //
  // Copiar guarda a seleção no motor pela macro Copiar (`getTransferable`,
  // com os estilos, D-098), e o plugin passa a ser o dono da área do
  // sistema, com o HTML e o texto (D-099). Ao colar, o dono decide
  // ([pasteActionFor]): o Quill cola a guardada pela macro Colar, em
  // qualquer aba; outro programa, o HTML limpo, ou o texto. A ordem na fila
  // do motor garante que um colar logo depois de um copiar lê a cópia nova,
  // e que o recortar lê a seleção antes de apagá-la.

  /// Há o que copiar: um texto selecionado, ou só uma imagem (que não tem
  /// texto, mas a macro guarda e a área leva no HTML).
  bool get canCopy => isOpen && (hasSelection || graphic != null);

  void copy() {
    if (!canCopy) return;
    userKit.uno(quillMacro('Copiar'));
    clipboard.copySelection();
  }

  void cut() {
    if (!canEdit || !canCopy) return;
    userKit.uno(quillMacro('Copiar'));
    clipboard.copySelection();
    userKit.uno('.uno:Delete');
  }

  // ------------------------------------ as opções de colar (M3, D-101) --
  //
  // Depois de um colar que tinha duas formas (a formatação, ou só o texto),
  // a pessoa pode trocar. O controlador lembra só a forma e a marca do
  // colar no desfazer, nunca o conteúdo: a troca desfaz (o Ctrl+Z do motor,
  // uma ação só, a sonda m3-desfazer) e lê a área de novo.

  /// O último colar que ainda pode ser trocado. Some na primeira ação da
  /// pessoa ([userKit]), ao trocar de aba e ao perder o foco da janela.
  PasteUndoable? get lastPaste => _lastPaste;
  PasteUndoable? _lastPaste;

  /// O colar acabou de ir ao motor e espera a lista do desfazer, que diz a
  /// marca dele: a forma com que entrou, e se há o que mesclar.
  ({PasteForm form, bool canMerge})? _pasteAwaitingMark;

  /// A troca que espera a lista do desfazer para conferir o topo.
  Completer<String?>? _undoTopCheck;

  /// O Ctrl+V cola com a formatação (true, o padrão) ou só o texto (a
  /// preferência `colarComFormatacao`). O Ctrl+Shift+V é sempre só o texto.
  bool pasteKeepsFormat = true;

  /// Quanto a troca espera a lista do desfazer. Sem a resposta, não troca:
  /// desfazer sem conferir poderia desfazer outra coisa.
  Duration undoCheckTimeout = const Duration(seconds: 1);

  void _forgetPaste() {
    _lastPaste = null;
    _pasteAwaitingMark = null;
  }

  /// Os pedidos de abrir a escolha pelo teclado (o Ctrl sozinho, o comando
  /// `editar.opcoesDeColar`). A vista abre o menu quando o número muda.
  int pasteChoiceOpens = 0;

  void openPasteChoice() {
    if (_lastPaste == null || busy != null) return;
    pasteChoiceOpens++;
    notifyListeners();
  }

  /// A janela perdeu o foco: a pessoa pode copiar outra coisa em outro
  /// programa, e a área lida de novo na troca não seria mais a do colar (o
  /// defeito 2). A escolha some.
  void dismissPasteChoice() {
    if (_lastPaste == null && _pasteAwaitingMark == null) return;
    _forgetPaste();
    notifyListeners();
  }

  /// O colar foi ao motor: pede a lista do desfazer, cujo topo é ele (a
  /// sonda: pedida logo atrás na fila, o topo já é o colar). Pelo [kit],
  /// não pelo [userKit]: não é uma ação da pessoa.
  void _offerPasteChoice(PasteForm form, {required bool canMerge}) {
    _pasteAwaitingMark = (form: form, canMerge: canMerge);
    kit.requestCommandValues('.uno:Undo');
  }

  /// A lista do desfazer chegou: completa a conferência da troca, ou dá a
  /// marca ao colar que acabou de ir.
  void _onUndoList(String json) {
    final top = undoTopMark(json);
    if (_undoTopCheck case final check? when !check.isCompleted) {
      check.complete(top);
      return;
    }
    final pasted = _pasteAwaitingMark;
    _pasteAwaitingMark = null;
    if (pasted == null || top == null) return;
    // Os cursores do colar chegam antes desta resposta (vêm durante o colar,
    // e ela vem da tarefa seguinte da fila): o cursor já é o de depois.
    _lastPaste = PasteUndoable(
      form: pasted.form,
      canMerge: pasted.canMerge,
      at: cursor,
      undoMark: top,
    );
    notifyListeners();
  }

  /// Desfaz o último colar e cola de novo na outra [form]. false: não há o que trocar, ou o topo do desfazer não é mais o
  /// colar (nada vai ao motor, e a escolha some).
  Future<bool> repasteAs(PasteForm form) async {
    final last = _lastPaste;
    if (last == null || !canEdit || last.form == form) return false;
    final check = _undoTopCheck = Completer<String?>();
    kit.requestCommandValues('.uno:Undo');
    final top = await check.future.timeout(
      undoCheckTimeout,
      onTimeout: () => null,
    );
    _undoTopCheck = null;
    // Enquanto esperava, a pessoa agiu (o userKit esqueceu o colar), ou o
    // topo do desfazer é outra coisa: desfazer apagaria o que não é o colar.
    if (_lastPaste != last || top != last.undoMark || !canEdit) {
      _forgetPaste();
      notifyListeners();
      return false;
    }
    undo();
    await _pasteForm(form);
    return true;
  }

  /// Ctrl+V: com a formatação.
  Future<void> paste() => _paste(plainOnly: false);

  /// Ctrl+Shift+V (M2): só o texto, no estilo do parágrafo do cursor.
  Future<void> pastePlain() => _paste(plainOnly: true);

  /// O colar que mescla (D-151): o negrito e o itálico da origem, no estilo do
  /// parágrafo do cursor.
  Future<void> pasteMerged() async {
    if (canEdit) await _pasteForm(PasteForm.merge);
  }

  Future<void> _paste({required bool plainOnly}) async {
    if (!canEdit) return;
    if (plainOnly) {
      // O Ctrl+Shift+V pede só o texto: não há outra forma a oferecer.
      final content = await clipboard.read(rich: false);
      if (!canEdit) return;
      _dispatchPaste(pasteActionFor(content, plainOnly: true));
      return;
    }
    await _pasteForm(pasteKeepsFormat ? PasteForm.keep : PasteForm.text);
  }

  /// Cola na [form] pedida. Se a área tinha mais de uma
  /// ([offersPasteChoice]), a escolha fica oferecida.
  Future<void> _pasteForm(PasteForm form) async {
    final content = await clipboard.read(
      rich: true,
      html: form == PasteForm.merge,
    );
    // A leitura espera o dono da área: a aba pode ter virado só leitura.
    if (!canEdit) return;
    PasteAction? action;
    if (form == PasteForm.merge) {
      action = mergeActionFor(content);
      if (action is PasteMerged) {
        _dispatchPaste(action);
        _offerPasteChoice(form, canMerge: true);
        return;
      }
      // Um RTF: sem as marcas, o texto ainda entra no estilo daqui.
      form = action == null ? PasteForm.text : PasteForm.keep;
    }
    final twoForms = offersPasteChoice(content);
    action ??= pasteActionFor(content, plainOnly: false);
    if (form == PasteForm.text && twoForms) {
      // O texto da mesma área: o dono de fora dá o text/plain dele; a cópia
      // do Quill já traz o texto.
      final plain = content is QuillCopy
          ? content
          : await clipboard.read(rich: false);
      if (!canEdit) return;
      action = pasteActionFor(plain, plainOnly: true);
    }
    _dispatchPaste(action);
    if (twoForms && action is! PasteNothing) {
      _offerPasteChoice(
        action is PastePlain ? PasteForm.text : PasteForm.keep,
        canMerge:
            content is QuillCopy ||
            (content is ForeignRich && content.mime == 'text/html'),
      );
    }
  }

  void _dispatchPaste(PasteAction action) {
    switch (action) {
      case PasteQuillCopy():
        userKit.uno(quillMacro('Colar'));
      case PasteRich(:final mime, :final data):
        userKit.pasteData(mime, data);
      case PastePlain(:final text):
        userKit.pasteText(text);
      case PasteMerged(:final paragraphs):
        userKit.uno(
          quillMacro('ColarMesclado', [MacroOps(mergeOps(paragraphs))]),
        );
      case PasteNothing():
        break;
    }
  }

  // ------------------------------------------------------------ salvar --

  // ------------------------------- o trabalho depois de abrir (D-068) --

  /// O que o Quill pede ao motor ao abrir (a cópia da Estrutura e dos
  /// estilos, as listas de fontes, de estilos e de idiomas) espera o primeiro
  /// ladrilho: tudo roda na thread do motor, e a cópia de um capítulo
  /// atrasava a primeira tela. Sem ladrilho (sem a vista), vai depois de 1 s.
  ///
  /// Ligado no app (`main.dart`); nos testes, o trabalho vai na hora, como
  /// antes, salvo nos que conferem o adiamento.
  final bool deferOpenWork;
  Timer? _openWork;
  static const openWorkFallback = Duration(seconds: 1);

  void _deferOpenWork() {
    if (!deferOpenWork) {
      _runOpenWork();
      return;
    }
    _openWork?.cancel();
    _openWork = Timer(openWorkFallback, _runOpenWork);
  }

  void _runOpenWork() {
    _openWork?.cancel();
    _openWork = null;
    if (!isOpen || _disposed) return;
    if (fonts.isEmpty) kit.requestCommandValues('.uno:CharFontName');
    if (languages.isEmpty) kit.requestCommandValues('.uno:LanguageStatus');
    kit.requestCommandValues('.uno:StyleApply');
    kit.requestCommandValues('.uno:ViewAnnotations');
    refreshSnapshot();
  }

  // ------------------------------------------- ocupado (Etapa 8, D-066) --

  /// Salvando: de pedir até o motor responder (salvo ou falhou).
  bool _saving = false;

  /// Se o motor nunca responder, a tela não fica travada para sempre.
  Timer? _savingGuard;
  static const savingTimeout = Duration(seconds: 90);

  /// O que trava a tela: abrir o documento da tela, ou salvar. null: nada.
  BusyKind? get busy => docStatus == DocStatus.opening
      ? BusyKind.opening
      : _saving
      ? BusyKind.saving
      : _working || _held
      ? BusyKind.working
      : null;

  // ---------------------------- o trabalho que a pessoa não pediu (D-145) --

  /// O capítulo da tela reabre no motor por baixo da página que continua a
  /// mostrar o de antes ([reloadTab] com `hold`).
  bool _held = false;

  /// Um trabalho do Quill, não da pessoa (o texto do telefone que entra): a
  /// tela não muda por causa dele.
  bool _quiet = false;

  /// A área que a vista pediu por último: quem reabre no lugar a pede de novo.
  Rect _viewport = Rect.zero;

  /// Os estados que são do documento de antes, até o de agora dizer os dele.
  final _oldStates = <String>{};

  /// Ocupado sem a pessoa ter pedido: o que ela digita espera, e entra depois.
  bool get holdsInput => (_held || _quiet) && busy != null;
  final _waitingInput = <void Function()>[];

  /// Faz [input] agora, ou quando o trabalho quieto acabar, na ordem.
  void whenReady(void Function() input) =>
      holdsInput ? _waitingInput.add(input) : input();

  void _runWaitingInput() {
    if (_waitingInput.isEmpty || busy != null || _switching) return;
    final inputs = [..._waitingInput];
    _waitingInput.clear();
    final quiet = _cursorQuiet;
    for (final f in inputs) {
      f();
    }
    // O cursor voltou ao lugar dele: a vista não corre atrás dos que o motor
    // ainda manda da reabertura.
    _cursorQuiet = quiet;
  }

  /// Faz [work] sem véu nem aviso na tela.
  Future<T> quietly<T>(Future<T> Function() work) async {
    _quiet = true;
    try {
      return await work();
    } finally {
      _quiet = false;
      if (!_disposed) _runWaitingInput();
    }
  }

  /// Um trabalho de várias etapas no motor (dividir ou juntar capítulos,
  /// D-079): a tela trava como ao salvar, para uma tecla no meio não cair
  /// entre a cópia e o corte.
  bool _working = false;
  Future<T> whileWorking<T>(Future<T> Function() work) async {
    _working = true;
    _quiet ? _notifyView() : notifyListeners();
    try {
      return await work();
    } finally {
      _working = false;
      if (!_disposed) _quiet ? _notifyView() : notifyListeners();
    }
  }

  /// O progresso que o motor mandou (0 a 100); null: sem número.
  int? progress;

  /// Um trabalho do motor com progresso que não é abrir nem salvar: só
  /// aparece no rodapé, sem travar nada.
  String? backgroundTask;

  void _endSaving() {
    _saving = false;
    _savingGuard?.cancel();
    _savingGuard = null;
  }

  /// Só a vista lê (o parágrafo para o leitor de tela): não refaz nada pesado.
  void _notifyView() {
    _viewOnly = true;
    super.notifyListeners();
    _viewOnly = false;
  }

  // ------------------------------ o documento no leitor de tela (D-067) --

  /// Ligado pela preferência ou com o leitor de tela ativo. Vale para cada
  /// documento aberto (o motor guarda por vista).
  bool _accessibility = false;
  bool get accessibility => _accessibility;

  /// O texto do parágrafo do cursor e onde o cursor está nele, como o motor
  /// diz; null com a acessibilidade desligada.
  String? a11yParagraph;
  int a11yCaret = 0;

  void setAccessibility(bool on) {
    if (on == _accessibility) return;
    _accessibility = on;
    if (!on) {
      a11yParagraph = null;
      a11yCaret = 0;
    }
    if (isOpen) kit.setAccessibility(on);
    _notifyView();
  }

  /// Carrega o dicionário de português enquanto a tela inicial está aberta
  /// (D-069): o motor abre um documento oculto com uma frase, e a ortografia
  /// automática faz o resto. Sem isso, o primeiro capítulo espera ~800 ms
  /// pelo dicionário. O arquivo é uma cópia como as outras (o motor apaga; se
  /// sobrar, a limpeza das cópias leva).
  void preloadSpelling() {
    if (isOpen) return;
    final path = '$copyDir/$_copyPrefix$pid-ortografia.fodt';
    try {
      File(path).writeAsStringSync(_spellingSample);
    } on FileSystemException {
      return;
    }
    kit.preloadSpelling(path);
  }

  static const _spellingSample =
      '<?xml version="1.0" encoding="UTF-8"?>'
      '<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" '
      'xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" '
      'xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0" '
      'xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0" '
      'office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.text">'
      '<office:styles><style:default-style style:family="paragraph">'
      '<style:text-properties fo:language="pt" fo:country="BR"/></style:default-style></office:styles>'
      '<office:body><office:text><text:p>O livro começa aqui.</text:p></office:text></office:body>'
      '</office:document>';

  /// Só a barra de status lê o progresso: não refaz a faixa nem o painel.
  void _notifyStatus() {
    statusRevision++;
    _viewOnly = true;
    super.notifyListeners();
    _viewOnly = false;
  }

  /// Salva por cima, no formato do próprio arquivo. false se não há arquivo
  /// (documento novo) ou se está só para leitura: aí é "Salvar como".
  bool save() {
    final p = path;
    if (p == null || !isOpen || readOnly) return false;
    saveAs(p);
    return true;
  }

  /// Salva em [target] e passa a ser aquele arquivo.
  void saveAs(String target) {
    if (!isOpen) return;
    final dot = target.lastIndexOf('.');
    _saving = true;
    _savingGuard?.cancel();
    _savingGuard = Timer(savingTimeout, () {
      if (!_saving || _disposed) return;
      _endSaving();
      notifyListeners();
    });
    // Só o rodapé diz: a faixa não se refaz por um instante (D-145).
    _notifyStatus();
    kit.saveAs(
      target,
      dot < 0 ? 'odt' : target.substring(dot + 1).toLowerCase(),
    );
  }

  /// Troca o esquema de cor do papel ("PsitoQuillClaro", por exemplo). Com
  /// [invert], o Quill inverte a luminosidade dos ladrilhos (o papel escuro,
  /// D-074).
  ///
  /// O esquema vale só para o documento da tela (D-054, emenda): o
  /// controlador lembra o escolhido, e cada aba ganha o dela ao abrir ou ao
  /// voltar para a tela. A inversão é do motor todo.
  void setPaperScheme(String name, {PaperInvert? invert}) {
    _paperScheme = name;
    kit.setPaperInvert(invert);
    if (docStatus == DocStatus.open && !_switching) {
      _applyPaperScheme(force: true);
    }
  }

  String? _paperScheme;

  /// Manda o esquema escolhido ao documento da tela, se ele ainda não tem.
  /// [force]: manda mesmo assim (a inversão mudou e os ladrilhos refazem).
  void _applyPaperScheme({bool force = false}) {
    final name = _paperScheme, t = _current;
    if (name == null || t == null) return;
    if (!force && t.paperScheme == name) return;
    t.paperScheme = name;
    kit.uno(
      '.uno:ChangeTheme',
      '{"NewTheme":{"type":"string","value":"$name"}}',
    );
    kit.repaintAll();
  }

  /// Os eventos que são de um documento (e não do motor, nem de uma cópia).
  static bool _ofDocument(KitEvent e) =>
      e is TilePlaced ||
      e is CursorMoved ||
      e is CursorVisibility ||
      e is SelectionChanged ||
      e is CommandStateChanged ||
      e is DocumentSizeChanged ||
      e is SearchResult ||
      e is SearchNotFound ||
      e is ContextMenuReady ||
      e is RulerUpdated ||
      e is GraphicSelected ||
      e is TableSelected ||
      e is CommentChanged ||
      e is TrackedChangesChanged ||
      (e is CommandValues &&
          (e.command == '.uno:StyleApply' ||
              e.command == '.uno:ViewAnnotations' ||
              e.command == '.uno:AcceptTrackedChanges'));

  void _onEvent(KitEvent e) {
    // Até o motor confirmar o documento da tela, o que chega é do anterior.
    if (_switching && _ofDocument(e)) return;
    switch (e) {
      case KitReady(:final version):
        kitStatus = KitStatus.ready;
        engineVersion = version;
        if (_author.isNotEmpty) kit.setAuthor(_author);
      case KitFailed(:final message):
        kitStatus = KitStatus.failed;
        this.message = ErrorMessage(message);
      case DocumentOpened(:final size, :final id):
        progress = null;
        final tab = _pendingOpens.isEmpty
            ? _current
            : _pendingOpens.removeAt(0);
        tab?.engineId = id;
        final held = _held && tab == _current;
        if (tab != null && tab != _current) {
          // Abriu, mas outra aba já está na tela (dois pedidos seguidos).
          tab
            ..status = DocStatus.open
            ..path = tab.recovered == null && !tab.asNew
                ? tab.openingPath
                : null
            ..documentSize = size;
          if (tab.recovered != null) tab.openingPath = null;
          return;
        }
        _switching = false;
        if (_replaceWhenOpened case final old?) {
          _replaceWhenOpened = null;
          unawaited(closeTab(old));
        }
        _cameFrom = null;
        _enforceLimit();
        docStatus = DocStatus.open;
        // A cópia recuperada abre como um documento novo, sem arquivo.
        path = recovered == null && !(_current?.asNew ?? false)
            ? _openingPath
            : null;
        if (recovered != null) _openingPath = null;
        documentSize = size;
        // O LOK manda a posição do cursor ao abrir, mas o "cursor visível"
        // só depois da primeira tecla. O cursor começa visível; só some se o
        // motor disser (com uma imagem selecionada, por exemplo).
        cursorVisible = true;
        if (_accessibility) kit.setAccessibility(true);
        if (held) {
          // O que a tela lê do de antes (a contagem, a Estrutura, os
          // comentários) fica até chegar o do novo.
          _held = false;
          commandStates.remove('.uno:ModifiedStatus');
          _oldStates.addAll(commandStates.keys);
          _dropTilesPast(size.height);
        } else {
          _oldStates.clear();
          snapshot = FodtSnapshot.empty;
          _setComments(const []);
          _setChanges(const []);
        }
        if (_liveChanges) _requestChanges();
        _applyPaperScheme();
        _putCursorBack();
        _deferOpenWork();
        if (held) {
          // A vista não mudou de medida, e não pediria os ladrilhos.
          kit.setViewport(scaleMilli, _viewport);
          _runWaitingInput();
        }
      case DocumentOpenFailed(:final message):
        progress = null;
        _cursorToRestore = null;
        if (_held) {
          _held = false;
          _waitingInput.clear();
          _tiles.clear();
        }
        final tab = _pendingOpens.isEmpty
            ? _current
            : _pendingOpens.removeAt(0);
        final failed = OpenFailedMessage(
          (tab == _current ? _openingPath : tab?.openingPath) ?? '',
          message,
        );
        _replaceWhenOpened = null;
        final back = _cameFrom;
        _cameFrom = null;
        if (tab != null &&
            tab == _current &&
            back != null &&
            tabs.contains(back)) {
          // Volta para a aba de onde se veio; o motor nem saiu dela.
          tabs.remove(tab);
          _current = back;
          tabRevision++;
          _switching = false;
          _restore(back);
          this.message = failed;
        } else if (tab != null && tab != _current) {
          tabs.remove(tab);
          return;
        } else {
          if (tab != null) tabs.remove(tab);
          _current = null;
          _switching = false;
          docStatus = DocStatus.failed;
          this.message = failed;
        }
      case DocumentActivated(:final id, :final size):
        if (_current?.engineId != id) return;
        _switching = false;
        a11yParagraph = null;
        if (_accessibility) kit.setAccessibility(true);
        documentSize = size;
        _applyPaperScheme();
        // O motor descarta os callbacks das abas de fundo: a lista vem de novo.
        _setComments(const []);
        kit.requestCommandValues('.uno:ViewAnnotations');
        _setChanges(const []);
        if (_liveChanges) _requestChanges();
      case DocumentClosed(:final id):
        if (_unloading.remove(id)) return;
        final tab = [
          for (final t in tabs)
            if (t.engineId == id) t,
        ].firstOrNull;
        if (tab != null && tab != _current) {
          tabs.remove(tab);
          _forgetRecovery(tab, tab.recovered);
          break;
        }
        docStatus = DocStatus.none;
        // O motor sem documento não responde à seleção (o kit volta sem
        // evento); a resposta de um pedido de antes já chegou (a fila do kit
        // é uma só, em ordem). Quem ainda espera, espera à toa.
        _releaseSelectionWaiters();
        snapshot = FodtSnapshot.empty;
        viewColumns = 1;
        bookMode = false;
        ruler = null;
        _exportAgain = false;
        cursorVisible = false;
        _tiles.clear();
        path = null;
        readOnly = false;
        lockOwner = null;
        graphic = null;
        inTable = false;
        contextMenu = null;
        commandStates.clear();
        _setComments(const []);
        _setChanges(const []);
        if (tab != null) _removeTab(tab);
      case DocumentSizeChanged(:final size):
        documentSize = size;
      case TilePlaced(:final slot, :final key):
        _tiles[slot] = TilePlacement(slot, key, kit.textureId(slot));
        if (_openWork != null) _runOpenWork();
      case CursorMoved(:final rect, link: final l):
        cursor = rect;
        if (l != link) {
          link = l;
          // O menu de contexto e a faixa mostram "Abrir o link" pelo estado.
          stateRevision++;
        }
        if (_linkClick) _settleLinkClick(l);
      case CursorVisibility(:final visible):
        cursorVisible = visible;
      case SelectionChanged(:final rects):
        // Os comandos que pedem uma seleção (o Aa, marcar a entrada) estão na
        // faixa memoizada: muda a revisão só quando ela aparece ou some, não
        // a cada retângulo de um arrasto.
        if (selection.isEmpty != rects.isEmpty) stateRevision++;
        selection = rects;
      case CommandStateChanged(:final command, :final value):
        _oldStates.remove(command);
        if (commandStates[command] == value) return;
        commandStates[command] = value;
        if (command == '.uno:ModifiedStatus' && value == 'true') {
          _markRecovery();
        }
        if (statusOnlyStates.contains(command)) {
          // A página e as palavras mudam ao rolar e a cada tecla, e só a barra
          // de status e a Estrutura as leem: não refazem a faixa nem o painel.
          statusRevision++;
          _viewOnly = true;
          super.notifyListeners();
          _viewOnly = false;
          return;
        }
      case CommandValues(command: '.uno:StyleApply', :final json):
        final lists = parseStyleLists(json);
        paragraphStyles = lists.paragraph;
        characterStyles = lists.character;
      case CommandValues(command: '.uno:LanguageStatus', :final json):
        languages = parseLanguageList(json);
      case CommandValues(command: '.uno:ViewAnnotations', :final json):
        _setComments(parseCommentList(json));
      case CommentChanged():
        _setComments(applyCommentChange(comments, e));
      case CommandValues(command: '.uno:Undo', :final json):
        _onUndoList(json);
        return;
      case CommandValues(command: '.uno:AcceptTrackedChanges', :final json):
        if (!_liveChanges && !_peeking && _deciding == null) return;
        _setChanges(parseTrackedChanges(json), fresh: true);
        _decidedOne();
        _wantTexts();
      case TrackedChangesChanged():
        _staleChanges();
        return;
      case CommandValues(:final command, :final json):
        if (command != '.uno:CharFontName') return;
        fonts = parseFontList(json);
        // Os filtros da lista de fontes (D-045): uma chamada ao fontconfig
        // para a lista toda, quando ela chega.
        final classes = kit.fontClasses(fonts);
        fontClasses = {
          for (var i = 0; i < fonts.length; i++) fonts[i]: classes[i],
        };
      case SearchResult() || SearchNotFound() when _headingSearches > 0:
        _headingSearches--;
        return;
      case SearchResult(:final matches, :final all):
        searchHighlights = [for (final m in matches) ...m];
        if (_countingForReplace) {
          _countingForReplace = false;
          search = SearchStatus(query: search.query, replaced: matches.length);
          searchHighlights = const [];
        } else {
          search = SearchStatus(
            query: search.query,
            count: all ? matches.length : search.count,
          );
        }
      case SearchNotFound():
        _countingForReplace = false;
        searchHighlights = const [];
        search = SearchStatus(query: search.query, notFound: true, count: 0);
      case ContextMenuReady(:final items):
        final at = _contextAt;
        if (at == null) return;
        _contextAt = null;
        contextMenu = PendingContextMenu(at, items);
      case RulerUpdated(:final ruler):
        if (ruler == this.ruler) return;
        this.ruler = ruler;
      case GraphicSelected(:final rect):
        graphic = rect;
        if (_pendingGraphicHeight case final h?
            when rect != null && !rect.isEmpty) {
          _pendingGraphicHeight = null;
          dragGraphic(rect.bottomCenter, Offset(rect.center.dx, rect.top + h));
        }
      case TableSelected(inTable: final t):
        if (t == inTable) return;
        inTable = t;
      case DocumentSaved(:final path):
        _endSaving();
        this.path = path;
        _current?.disk = DiskStamp.of(path);
        _savedAt = DateTime.now();
        readOnly = false;
        lockOwner = null;
        commandStates['.uno:ModifiedStatus'] = 'false';
        if (_current case final t?) _forgetRecovery(t, recovered);
        recovered = null;
        _recoveryDirty = false;
        _autosaveTimer?.cancel();
        _autosaveTimer = null;
        message = SavedMessage(path);
        refreshSnapshot();
      case CopyExported(:final path, :final ok):
        if (_copyWaiters.remove(path) case final c?) {
          c.complete(ok);
          return;
        }
        if (_recoveryWrites.remove(path) case final w?) {
          _recoveryWritten(w, ok: ok);
          return;
        }
        if (path == _searchCopyPath) {
          if (!ok) _searchCopyPath = null;
          _searchCopyReady?.complete(ok);
          return;
        }
        if (path != _exporting) {
          // Uma cópia que ninguém espera mais (o documento fechou): sai.
          _deleteCopy(path);
          return;
        }
        _exporting = null;
        if (ok) {
          unawaited(_readCopy(path));
        } else {
          _deleteCopy(path);
        }
        if (_exportAgain) {
          _exportAgain = false;
          refreshSnapshot();
        }
        return;
      case SaveFailed(:final message):
        _endSaving();
        this.message = ErrorMessage(message);
      case A11yParagraph(:final text, :final caret):
        a11yParagraph = text;
        a11yCaret = caret;
        _notifyView();
        return;
      case A11yCaret(:final caret):
        a11yCaret = caret;
        _notifyView();
        return;
      case ProgressStarted(:final label):
        progress = 0;
        backgroundTask = busy == null ? label : null;
        _notifyStatus();
        return;
      case ProgressValue(:final percent):
        progress = percent;
        _notifyStatus();
        return;
      case ProgressFinished():
        if (progress == null && backgroundTask == null) return;
        progress = null;
        backgroundTask = null;
        _notifyStatus();
        return;
      case OtherKitEvent():
        return;
      // As conversões são do livro (D-071) e da mudança de estilos (D-075);
      // a impressão, de quem a pediu (D-076).
      case FileConverted():
        return;
      case Printed():
        return;
      // A janela de salvar responde ao KitFileDialogs, que ouve o kit.
      case SavePathPicked():
        return;
      // A área do sistema responde ao KitSystemClipboard (D-099).
      case ClipboardRead():
        return;
      // A seleção como texto vai a quem a pediu (o selectedText, M4); o
      // copiar e o colar não a usam desde o D-099.
      case TextSelectionContent(:final text):
        if (_selectionWaiters.isNotEmpty) {
          final done = _selectionWaiters.removeFirst();
          if (!done.isCompleted) done.complete(text);
        }
        return;
    }
    // Ladrilhos, cursor e seleção mudam só a vista (D-037).
    _viewOnly =
        e is TilePlaced ||
        e is CursorMoved ||
        e is CursorVisibility ||
        e is SelectionChanged;
    notifyListeners();
    _viewOnly = false;
  }

  /// Sobe a cada mudança que não é só da vista (os estados, a imagem, a
  /// tabela, o arquivo). Os painéis pesados se refazem só quando ela muda.
  int stateRevision = 0;
  bool _viewOnly = false;

  /// Os estados que só a barra de status e a Estrutura leem.
  static const statusOnlyStates = {
    '.uno:StatePageNumber',
    '.uno:StateWordCount',
  };

  /// Sobe quando um dos [statusOnlyStates] muda (e com a [stateRevision]).
  int statusRevision = 0;

  @override
  void notifyListeners() {
    if (!_viewOnly) {
      stateRevision++;
      statusRevision++;
    }
    super.notifyListeners();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    clipboard.dispose();
    _outlineTimer?.cancel();
    _savingGuard?.cancel();
    _openWork?.cancel();
    _autosaveTimer?.cancel();
    _linkClickTimer?.cancel();
    _changesTimer?.cancel();
    for (final c in _copyWaiters.values) {
      if (!c.isCompleted) c.complete(false);
    }
    _releaseSelectionWaiters();
    if (_exporting case final p?) _deleteCopy(p);
    endTextSearch();
    _sub.cancel();
    super.dispose();
  }
}
