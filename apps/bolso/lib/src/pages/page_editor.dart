// O texto de um documento, parágrafo a parágrafo, e a escrita nele (D-133,
// D-139): o que se toca vira um campo no lugar, Enter divide, apagar no começo
// junta, e cada mudança se desfaz. Sem nada da tela: quem desenha é a
// `reader_page.dart`.
//
// Só o campo aberto existe. O que muda vai ao diário (`pending.dart`) numa
// pausa curta, e ao fechar.
import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:psito_quill_book/chapter_text.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/odf_text.dart' show sceneStyleName;
import 'package:psito_quill_book/overlay.dart';
import 'package:psito_quill_book/paragraphs.dart';

import '../library.dart';
import '../pending.dart' show wordsIn;
import 'runs_controller.dart';

/// O corpo do texto, para quem não diz o estilo.
const bodyStyle = 'Text body';

class PageItem {
  PageItem(this.origin, this.para, {this.frame, this.blocks = const []})
    : _read = para,
      _born = false,
      touched = false;

  /// Um parágrafo nascido aqui, depois de [above]: do mesmo estilo, tem a cara
  /// dele, como no computador (D-146).
  PageItem.after(PageItem? above, this.para)
    : _read = para,
      _born = true,
      touched = true,
      blocks = const [],
      frame = above != null && above.para.style == para.style
          ? above._frameNow
          : null;

  /// Ainda não se leu: não há blocos para mostrar, e o texto é o de [para].
  bool _born;
  TextBlock? get _frameNow => para.style == _read.style ? frame : null;

  /// O texto lido de novo.
  void readAs(PageItem now) {
    origin = now.origin;
    _read = para;
    blocks = now.blocks;
    frame = now.frame;
    _born = now._born;
  }

  /// O lugar dele na base; null é novo. Muda quando o texto vai ao computador
  /// no meio da escrita.
  int? origin;
  Para para;

  /// O parágrafo como se leu: os blocos que ele mostra, e um vazio com a cara
  /// dele. [frame] é null num nascido aqui.
  Para _read;
  List<TextBlock> blocks;
  TextBlock? frame;

  /// Mexido ou nascido aqui: vazio, ainda ocupa a linha dele. Um vazio do
  /// arquivo é só um espaço do papel, e não aparece.
  bool touched;
  final key = GlobalKey();

  /// O que dele está selecionado na página (`page_selection.dart`).
  final selection = SelectionListenerNotifier();

  /// O texto que se vê: num travado, com os números das notas e as caixas.
  String get plain => !para.locked || blocks.isEmpty
      ? para.text
      : [
          for (final b in blocks)
            for (final r in b.runs) r.text,
        ].join();

  TextBlock look(Map<String, TextLook> styles) {
    final f = _frameNow, style = styles[para.style];
    return (f != null && _born ? heirOf(f, style) : f) ??
        blockOfStyle(para.style, style);
  }

  List<TextBlock> shown(Map<String, TextLook> styles) {
    if (para == _read && !_born) return blocks;
    final l = look(styles);
    return [
      if (para.text.trim().isNotEmpty) l.withRuns(runsOf(para, l.look)),
      // As caixas que estavam junto dele.
      for (final b in blocks)
        if (b.source < 0) b,
    ];
  }
}

/// Onde estava o cursor: o parágrafo e a posição; null sem campo aberto.
typedef _Caret = ({int at, int offset})?;

typedef _Was = (PageItem, Para);

/// Um passo do desfazer: os parágrafos [before] viraram [after] em [at]. Só o
/// trecho mudado: um capítulo longo não se copia a cada passo.
typedef _Step = ({
  int at,
  List<_Was> before,
  List<_Was> after,
  _Caret from,
  _Caret to,
});

/// Quantos passos se desfazem.
const _maxSteps = 200;

/// Avisa quando os parágrafos ou o campo mudam; o que se digita dentro do campo
/// só mexe na barra ([tools]).
class PageEditor extends ChangeNotifier implements LiveText {
  PageEditor(this._library, this._folder, this._id);
  final Library _library;
  final String _folder, _id;

  List<PageItem> items = [];

  /// O parágrafo de que a lista parte: os de antes crescem para cima.
  int start = 0;

  /// De onde o texto partiu; o que já foi ao computador vira a base nova.
  List<Para> _base = const [];

  /// O estilo do texto corrido deste documento: o editável mais usado.
  String body = bodyStyle;

  /// A lista tem de recomeçar em [start]: o que mudou está longe da tela.
  VoidCallback? onFar;

  /// Muda com o cursor, o texto e os passos: a barra de escrever.
  final tools = ValueNotifier(0);

  /// Escrevendo: há um campo, ou há pouco havia (desfazer pode fechá-lo).
  bool writing = false;
  int? active;
  RunsController? field;

  /// Um por campo: o mesmo nó passado de um campo a outro já tem o foco, e o
  /// teclado não se liga ao novo.
  FocusNode? focus;

  /// As palavras do texto de agora, e as de quando se começou a escrever nesta
  /// página.
  int get words => wordsIn(items.map((i) => i.para));
  int? _wordsBefore;
  int get wordsNow => words - (_wordsBefore ?? words);

  final _done = <_Step>[], _undone = <_Step>[];

  /// O parágrafo do campo, e o cursor, antes do que se está digitando; null
  /// se nada mudou desde o último passo.
  _Was? _typing;
  int _typingFrom = 0;
  int _offset = 0;
  bool _shrinking = false;
  Timer? _pause, _save;
  bool _gone = false;

  @override
  void dispose() {
    _leave();
    _gone = true;
    field?.dispose();
    focus?.dispose();
    tools.dispose();
    super.dispose();
  }

  // --------------------------------------------------------------- o texto --

  /// O texto lido de novo. O mesmo texto fica com o que se pode desfazer, e só
  /// a cara dele se troca; outro começa do zero, em [at].
  void put(List<PageItem> now, List<Para> base, {required int at}) {
    var same = now.length == items.length && items.isNotEmpty;
    for (var i = 0; same && i < now.length; i++) {
      same = now[i].para == items[i].para;
    }
    if (same) {
      _forgetOrigins();
      for (final (i, x) in items.indexed) {
        x.readAs(now[i]);
      }
    } else {
      items = now;
      start = at;
      _done.clear();
      _undone.clear();
    }
    _base = base;
    body = _mostUsed();
    notifyListeners();
  }

  /// Um que o desfazer traga de volta é novo para a base que vem.
  void _forgetOrigins() {
    final here = items.toSet();
    for (final s in [..._done, ..._undone]) {
      for (final (i, _) in [...s.before, ...s.after]) {
        if (!here.contains(i)) i.origin = null;
      }
    }
  }

  @override
  void flush() => _flush();

  /// O que está na tela acabou de ir: daqui em diante, muda-se a partir dele.
  @override
  void rebase() {
    _forgetOrigins();
    for (final (i, x) in items.indexed) {
      x.origin = i;
    }
    _base = [for (final x in items) x.para];
  }

  /// Começa a escrever. Entre uma vez e outra o texto pode ter ido ao
  /// computador: a base é a que o diário diz.
  void _enter() {
    if (writing) return;
    writing = true;
    _wordsBefore ??= words;
    _library.live = this;
    final edit = _library.pending.textOf(_folder, _id);
    if (edit == null) return rebase();
    final paras = edit.paras;
    if (paras.length != items.length) return;
    for (final (i, x) in items.indexed) {
      if (x.para != paras[i]) return;
    }
    // Com a mesma base, um que o desfazer traga de volta ainda é o de antes.
    if (!listEquals(_base, edit.base)) _forgetOrigins();
    _base = edit.base;
    for (final (i, x) in items.indexed) {
      x.origin = edit.now[i].origin;
    }
  }

  /// Guarda e deixa de ser o texto aberto.
  void _leave() {
    commit();
    _flush();
    writing = false;
    if (identical(_library.live, this)) _library.live = null;
  }

  /// Fecha o campo e o teclado.
  void close() {
    if (!writing) return;
    _leave();
    _drop();
    notifyListeners();
  }

  String _mostUsed() {
    final count = <String, int>{};
    for (final i in items) {
      final p = i.para;
      if (p.locked || p.text.isEmpty || headingLevel(p.style) != null) continue;
      count[p.style] = (count[p.style] ?? 0) + 1;
    }
    var best = bodyStyle, n = 0;
    count.forEach((s, c) {
      if (c > n) (best, n) = (s, c);
    });
    return best;
  }

  // ------------------------------------------------------------- guardar --

  void _changed() {
    _save?.cancel();
    _save = Timer(const Duration(milliseconds: 400), _flush);
  }

  void _flush() {
    if (_save == null) return;
    _save!.cancel();
    _save = null;
    final before = _library.pending.failed;
    _library.pending.putText(
      _folder,
      _id,
      TextEdit(_base, [
        for (final i in items) (origin: i.origin, para: i.para),
      ]),
    );
    if (before != _library.pending.failed && !_gone) notifyListeners();
  }

  // ------------------------------------------------------------ desfazer --

  void _push(_Step s) {
    _undone.clear();
    _done.add(s);
    if (_done.length > _maxSteps) _done.removeAt(0);
  }

  /// O que se digitou até aqui vira um passo.
  void commit() {
    _pause?.cancel();
    final was = _typing;
    _typing = null;
    if (was == null || was.$1.para == was.$2) return;
    final i = active!;
    _push((
      at: i,
      before: [was],
      after: [(was.$1, was.$1.para)],
      from: (at: i, offset: _typingFrom),
      to: (at: i, offset: _offset),
    ));
  }

  _Caret get _caret => active == null ? null : (at: active!, offset: _offset);

  bool get canUndo => _done.isNotEmpty || _typing != null;
  bool get canRedo => _undone.isNotEmpty;
  void _tell() => tools.value++;

  void undo() {
    commit();
    if (_done.isEmpty) return _tell();
    final s = _done.removeLast();
    _undone.add(s);
    _put(s.at, s.after.length, s.before, s.from);
  }

  void redo() {
    commit();
    if (_undone.isEmpty) return;
    final s = _undone.removeLast();
    _done.add(s);
    _put(s.at, s.before.length, s.after, s.to);
  }

  /// Põe [now] no lugar dos [count] parágrafos em [at], com o cursor em
  /// [caret], à vista.
  void _put(int at, int count, List<_Was> now, _Caret caret) {
    bool built(int i) =>
        i >= 0 && i < items.length && items[i].key.currentContext != null;
    var near = false;
    for (var i = at - 1; i <= at + count; i++) {
      near |= built(i);
    }
    _drop();
    items.replaceRange(at, at + count, [for (final (i, _) in now) i]);
    for (final (i, p) in now) {
      i
        ..para = p
        ..touched = true;
    }
    if (at < start) start += now.length - count;
    start = start.clamp(0, items.length);
    if (!near) {
      // Longe da tela: a lista recomeça ali.
      start = at.clamp(0, items.length);
      onFar?.call();
    }
    if (caret != null) _openAt(caret.at, caret.offset);
    notifyListeners();
    _changed();
  }

  // -------------------------------------------------------------- editar --

  /// Fecha o campo. Quem chama pode ser ele mesmo, no meio de uma mudança:
  /// ele só se desfaz depois do quadro.
  void _drop() {
    final f = field, n = focus;
    field = null;
    focus = null;
    active = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      f?.dispose();
      n?.dispose();
    });
  }

  /// Escreve no parágrafo [i], com o cursor em [offset].
  void open(int i, int offset) {
    _enter();
    _openAt(i, offset);
    notifyListeners();
  }

  /// Escreve num texto sem nada à vista: no parágrafo vazio dele, ou num novo.
  void openEmpty() {
    final i = items.indexWhere((x) => !x.para.locked);
    i < 0 ? append() : open(i, items[i].para.text.length);
  }

  void _openAt(int i, int offset) {
    commit();
    _drop();
    active = i;
    items[i].touched = true;
    _offset = offset;
    field = RunsController(items[i].para.runs, offset: offset)
      ..smart = _library.smartMarks
      ..onSmart = commit
      ..onNewLine = _split
      ..onStartDeleted = _joinUp
      ..addListener(_onField);
    _last = field!.version;
    final node = focus = FocusNode();
    void ask() => WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_gone && node == focus) node.requestFocus();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_gone || node != focus) return;
      if (items[active!].key.currentContext != null) {
        return node.requestFocus();
      }
      // Colou-se tanto que o campo caiu fora do que está montado: a lista
      // recomeça nele, ou o teclado iria embora.
      start = active!;
      onFar?.call();
      notifyListeners();
      ask();
    });
  }

  String _last = '';
  void _onField() {
    final f = field!, i = items[active!];
    final before = _offset;
    if (f.selection.isValid) _offset = max(0, f.selection.extentOffset - 1);
    if (f.version == _last) {
      _tell(); // o cursor andou: os botões
      return;
    }
    _last = f.version;
    final was = i.para, now = Para(was.style, f.runs);
    // Um passo é uma frase, ou o que se fez até uma pausa; apagar não se
    // mistura com escrever.
    final shrinks = now.text.length < was.text.length;
    if (_typing != null && shrinks != _shrinking) {
      final at = _offset;
      _offset = before;
      commit();
      _offset = at;
    }
    _shrinking = shrinks;
    if (_typing == null) {
      _typing = (i, was);
      _typingFrom = before;
      _undone.clear();
    }
    i.para = now;
    _pause?.cancel();
    if (!shrinks &&
        _offset - _typingFrom > 2 &&
        _offset <= now.text.length &&
        now.text[_offset - 1] == ' ' &&
        '.!?…'.contains(now.text[_offset - 2])) {
      commit();
    } else {
      _pause = Timer(const Duration(seconds: 1), commit);
    }
    _changed();
    _tell();
  }

  void toggle({required bool bold}) {
    commit();
    field!.toggle(bold: bold);
    commit();
  }

  void insertDash() {
    commit();
    field!.insertDash();
  }

  /// O campo pediu uma quebra: o que está depois vira parágrafos novos. O
  /// cursor fica antes das [tail] últimas letras, que já estavam lá.
  void _split(List<List<ParaRun>> parts, int tail) {
    commit();
    final i = active!, from = _caret, was = (items[i], items[i].para);
    final style = items[i].para.style;
    // Depois de um título ou de uma cena vem o texto.
    final next = headingLevel(style) != null || style == sceneStyleName
        ? body
        : style;
    items[i].para = Para(style, parts.first);
    _drop();
    // O do livro de que os novos vêm depois: é a cara dele que o computador dá.
    final above = items.take(i + 1).where((x) => x.origin != null).lastOrNull;
    items.insertAll(i + 1, [
      for (final p in parts.skip(1)) PageItem.after(above, Para(next, p)),
    ]);
    final at = i + parts.length - 1;
    if (i < start) start += parts.length - 1;
    final offset = max(0, items[at].para.text.length - tail);
    _push((
      at: i,
      before: [was],
      after: [for (final x in items.getRange(i, at + 1)) (x, x.para)],
      from: from,
      to: (at: at, offset: offset),
    ));
    _openAt(at, offset);
    notifyListeners();
    _changed();
  }

  /// Apagar no começo do parágrafo: junta com o de cima.
  bool _joinUp() {
    final i = active!;
    if (i == 0) return false;
    final above = items[i - 1];
    commit();
    final mine = items[i].para;
    final before = [(above, above.para), (items[i], mine)], from = _caret;
    if (above.para.locked && mine.text.isNotEmpty) return false;
    _drop();
    items.removeAt(i);
    if (i <= start && start > 0) start--;
    final at = above.para.text.length, locked = above.para.locked;
    if (!locked) {
      above.para = Para(above.para.style, [...above.para.runs, ...mine.runs]);
    }
    final to = locked ? null : (at: i - 1, offset: at);
    _push((
      at: i - 1,
      before: before,
      after: [(above, above.para)],
      from: from,
      to: to,
    ));
    if (to != null) _openAt(to.at, to.offset);
    notifyListeners();
    _changed();
    return true;
  }

  void setStyle(String style) {
    final i = active;
    if (i == null) return;
    commit();
    final x = items[i], was = x.para;
    if (style == was.style) return;
    x.para = Para(style, was.runs);
    notifyListeners();
    _push((
      at: i,
      before: [(x, was)],
      after: [(x, x.para)],
      from: _caret,
      to: _caret,
    ));
    _changed();
  }

  /// Se o trecho tem um parágrafo que só o computador muda, ou uma caixa que
  /// sairia junto.
  bool canRemove(int first, int last) => !items
      .getRange(first, last + 1)
      .any((x) => x.para.locked || x.blocks.any((b) => b.source < 0));

  /// Tira do ponto [from] do parágrafo [first] ao ponto [to] do [last], num
  /// passo só. Os inteiros somem; dos cortados, o que sobra se junta.
  void removeRange(int first, int from, int last, int to) {
    _enter();
    commit();
    _drop();
    final gone = items.sublist(first, last + 1);
    final before = [for (final x in gone) (x, x.para)];
    final a = gone.first, z = gone.last;
    final whole =
        from == 0 &&
        to == z.para.text.length &&
        gone.length < items.length &&
        first != last;
    if (!whole) {
      a
        ..para = Para(a.para.style, [
          ..._cut(a.para.runs, 0, from),
          ..._cut(z.para.runs, to, z.para.text.length),
        ])
        ..touched = true;
    }
    final kept = [if (!whole) a];
    items.replaceRange(first, last + 1, kept);
    if (start > first) {
      start = start > last ? start - gone.length + kept.length : first;
    }
    _push((
      at: first,
      before: before,
      after: [for (final x in kept) (x, x.para)],
      from: null,
      to: null,
    ));
    _changed();
    _leave();
    notifyListeners();
  }

  /// O pedaço de [runs] entre [from] e [to].
  static List<ParaRun> _cut(List<ParaRun> runs, int from, int to) {
    final out = <ParaRun>[];
    var at = 0;
    for (final r in runs) {
      final a = (from - at).clamp(0, r.text.length);
      final z = (to - at).clamp(0, r.text.length);
      if (a < z) {
        out.add(
          ParaRun(r.text.substring(a, z), bold: r.bold, italic: r.italic),
        );
      }
      at += r.text.length;
    }
    return out;
  }

  /// Desfaz sem abrir o campo: o "Desfazer" do aviso.
  void undoClosed() {
    _enter();
    undo();
    close();
  }

  /// Um parágrafo novo no fim.
  void append() {
    _enter();
    commit();
    final x = PageItem.after(
      items.where((x) => x.origin != null).lastOrNull,
      Para(body, const []),
    );
    final at = items.length;
    items.add(x);
    _push((
      at: at,
      before: const [],
      after: [(x, x.para)],
      from: _caret,
      to: (at: at, offset: 0),
    ));
    _openAt(at, 0);
    notifyListeners();
  }
}
