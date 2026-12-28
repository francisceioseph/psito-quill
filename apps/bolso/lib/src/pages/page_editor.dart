// O texto de um documento, parágrafo a parágrafo, com um cursor e uma seleção só
// (D-150): Enter divide, apagar no começo junta, o que se escreve toma o lugar
// do trecho selecionado, e cada mudança se desfaz. Ler e escrever são o mesmo
// texto (D-139). Sem nada da tela: quem desenha é a `reader_page.dart`, quem
// recebe os dedos é a `page_touch.dart`, e o teclado é a `page_input.dart`.
//
// Toda mudança de texto passa pelo [PageEditor.replace]. O que muda vai ao
// diário (`pending.dart`) numa pausa curta, e ao fechar.
import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter/widgets.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/odf_text.dart' show sceneStyleName;
import 'package:psito_quill_book/overlay.dart';
import 'package:psito_quill_book/paragraphs.dart';

import '../library.dart';
import '../pending.dart' show wordsIn;
import 'page_input.dart';
import 'page_item.dart';
import 'typing.dart';

/// O separador de cena, o mesmo do computador.
const sceneSeparator = '* * *';

/// O corpo do texto, para quem não diz o estilo.
const bodyStyle = 'Text body';

/// Onde estavam o cursor e a seleção: o lado parado e o que anda.
typedef _Caret = ({Pos base, Pos extent});

typedef _Was = (PageItem, Para);

/// O que está no lugar do teclado.
enum WritePanel { format, insert }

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

/// O que se copiou daqui, com as marcas e os estilos: vale enquanto a área de
/// transferência tiver o mesmo texto.
({String text, String doc, List<Para> paras})? _copied;

/// Avisa quando os parágrafos mudam de número, de cara ou de vez; o que se
/// digita num só mexe nele ([PageItem.turn]), e o cursor, em [tools].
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

  /// A lista recomeça no parágrafo [i], à vista.
  void goTo(int i) {
    start = i;
    onFar?.call();
    notifyListeners();
  }

  /// Muda com o cursor, o texto e os passos: a barra de escrever.
  final tools = ValueNotifier(0);

  /// Escrevendo: há um cursor, com o teclado ou um painel.
  bool writing = false;

  /// O parágrafo em que se escreve; null só lendo.
  int? get active => writing && items.isNotEmpty ? extent.para : null;

  /// O painel no lugar do teclado. A ligação com ele continua: sem isto, o
  /// teclado que desce encerraria a escrita.
  WritePanel? get panel => _panel;
  WritePanel? _panel;

  void showPanel(WritePanel p) {
    if (!writing) return;
    _panel = p;
    SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    notifyListeners();
  }

  void togglePanel(WritePanel p) => _panel == p ? showKeyboard() : showPanel(p);

  /// O teclado de volta, no lugar do painel.
  void showKeyboard() {
    keyboardUp();
    if (writing) input.open();
  }

  /// O teclado subiu: o painel dá o lugar.
  void keyboardUp() {
    if (_panel == null) return;
    _panel = null;
    notifyListeners();
  }

  late final input = PageInput(this);

  /// As palavras do texto de agora, e as de quando se começou a escrever nesta
  /// página.
  int get words => wordsIn(items.map((i) => i.para));
  int? _wordsBefore;
  int get wordsNow => words - (_wordsBefore ?? words);

  final _done = <_Step>[], _undone = <_Step>[];

  /// O parágrafo em que se digita, e o cursor, antes do que se está digitando;
  /// null se nada mudou desde o último passo.
  _Was? _typing;
  _Caret _typingFrom = (base: const Pos(0, 0), extent: const Pos(0, 0));
  bool _shrinking = false;
  Timer? _pause, _save;
  bool _gone = false;

  @override
  void dispose() {
    _leave();
    _gone = true;
    input.close();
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
      this.base = extent = const Pos(0, 0);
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

  /// Fecha o teclado e só se lê.
  void close() {
    if (!writing) return;
    _panel = null;
    _leave();
    composing = null;
    _next = null;
    base = extent;
    input.close();
    notifyListeners();
  }

  String _mostUsed() => mostUsedStyle(items.map((i) => i.para));

  /// O estilo do texto corrido de [paras].
  static String mostUsedStyle(Iterable<Para> paras) {
    final count = <String, int>{};
    for (final p in paras) {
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
    _push((
      at: items.indexOf(was.$1),
      before: [was],
      after: [(was.$1, was.$1.para)],
      from: _typingFrom,
      to: _caret,
    ));
  }

  _Caret get _caret => (base: base, extent: extent);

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
    bool built(int i) => i >= 0 && i < items.length && items[i].box != null;
    var near = false;
    for (var i = at - 1; i <= at + count; i++) {
      near |= built(i);
    }
    items.replaceRange(at, at + count, [for (final (i, _) in now) i]);
    for (final (i, p) in now) {
      i
        ..para = p
        ..touched = true;
      i.turn.value++;
    }
    if (at < start) start += now.length - count;
    start = start.clamp(0, items.length);
    if (!near) {
      // Longe da tela: a lista recomeça ali.
      start = at.clamp(0, items.length);
      onFar?.call();
    }
    _place(caret.base, caret.extent);
    _edited();
  }

  // ---------------------------------------------------- o cursor e o trecho --

  /// O lado parado e o lado que anda da seleção; iguais, é só o cursor.
  Pos base = const Pos(0, 0), extent = const Pos(0, 0);

  /// De que lado de uma quebra de linha o cursor está.
  TextAffinity affinity = TextAffinity.downstream;

  /// O trecho que o teclado ainda compõe.
  (Pos, Pos)? composing;

  /// As marcas escolhidas para o que se escrever a seguir.
  int? _next;

  bool get collapsed => base == extent;
  Pos get from => extent < base ? extent : base;
  Pos get to => extent < base ? base : extent;

  /// Onde está o cursor, no texto do parágrafo dele.
  int get offset => extent.offset;

  Pos get _end => items.isEmpty
      ? const Pos(0, 0)
      : Pos(items.length - 1, items.last.plain.length);
  bool get allSelected => from == const Pos(0, 0) && to == _end;

  Pos clamp(Pos p) {
    if (items.isEmpty) return const Pos(0, 0);
    final i = p.para.clamp(0, items.length - 1);
    return Pos(i, p.offset.clamp(0, items[i].plain.length));
  }

  void _place(Pos b, Pos e) {
    final was = active;
    base = clamp(b);
    extent = clamp(e);
    affinity = TextAffinity.downstream;
    composing = null;
    _next = null;
    // Um vazio do arquivo não se vê: com o cursor nele, sim.
    if (active case final i?) items[i].touched = true;
    if (was != active) _turned = true;
  }

  /// A vez passou a outro parágrafo: a página toda sabe.
  bool _turned = false;

  /// O cursor ou a seleção mudaram, e o texto não.
  void _moved() {
    input.sync();
    if (_turned) {
      _turned = false;
      notifyListeners();
    }
    _tell();
  }

  /// Os parágrafos mudaram de número ou de cara.
  void _edited() {
    _turned = false;
    input.sync();
    notifyListeners();
    _tell();
    _changed();
  }

  void select(
    Pos base,
    Pos extent, {
    TextAffinity affinity = TextAffinity.downstream,
  }) {
    base = clamp(base);
    extent = clamp(extent);
    if (base == this.base &&
        extent == this.extent &&
        affinity == this.affinity) {
      return;
    }
    commit();
    _place(base, extent);
    this.affinity = affinity;
    _moved();
  }

  void moveTo(Pos p, {TextAffinity affinity = TextAffinity.downstream}) =>
      select(p, p, affinity: affinity);
  void selectAll() => select(const Pos(0, 0), _end);

  (Pos, Pos) wordAt(Pos p) {
    final (a, z) = wordIn(items[p.para].plain, p.offset);
    return (Pos(p.para, a), Pos(p.para, z));
  }

  (Pos, Pos) paraAt(Pos p) =>
      (Pos(p.para, 0), Pos(p.para, items[p.para].plain.length));

  /// O lugar uma letra para o lado [by], passando de parágrafo.
  Pos step(Pos p, int by) {
    final t = items[p.para].plain;
    if (by < 0) {
      return p.offset > 0
          ? Pos(p.para, letterBefore(t, p.offset))
          : p.para == 0
          ? p
          : Pos(p.para - 1, items[p.para - 1].plain.length);
    }
    return p.offset < t.length
        ? Pos(p.para, letterAfter(t, p.offset))
        : p.para == items.length - 1
        ? p
        : Pos(p.para + 1, 0);
  }

  /// O que o teclado diz do cursor e do que ainda compõe.
  void typedAt(Pos base, Pos extent, (Pos, Pos)? composing) {
    base = clamp(base);
    extent = clamp(extent);
    final next = _next;
    if (base != this.base || extent != this.extent) {
      if (extent.para != this.extent.para) commit();
      _place(base, extent);
    } else {
      _next = next;
    }
    this.composing = composing;
    _moved();
  }

  /// Escreve no parágrafo [i], com o cursor em [offset] e o teclado aberto.
  void open(
    int i,
    int offset, {
    TextAffinity affinity = TextAffinity.downstream,
  }) {
    final was = writing;
    _enter();
    commit();
    _place(Pos(i, offset), Pos(i, offset));
    this.affinity = affinity;
    if (!was) _turned = true;
    showKeyboard();
    _moved();
  }

  /// Escreve num texto sem nada à vista: no parágrafo vazio dele, ou num novo.
  void openEmpty() {
    final i = items.indexWhere((x) => !x.para.locked);
    i < 0 ? append() : open(i, items[i].para.text.length);
  }

  // -------------------------------------------------------------- editar --

  /// Uma mudança encostou no que só o computador muda.
  VoidCallback? onRefused;

  bool _refuse() {
    onRefused?.call();
    return false;
  }

  /// Faz [change] com o texto aberto; quem só lê volta a só ler.
  bool _within(bool Function() change) {
    if (writing) return change();
    _enter();
    final ok = change();
    if (ok) base = extent;
    _leave();
    notifyListeners();
    return ok;
  }

  /// Troca o que há entre [a] e [b] por [parts], um parágrafo em cada: o
  /// primeiro continua o de [a], e o que vinha depois de [b] fecha o último,
  /// com o cursor entre os dois. Um item nulo em [styles] é a regra do Enter; os
  /// outros trazem o estilo deles. false se não se pode.
  bool replace(
    Pos a,
    Pos b,
    List<List<ParaRun>> parts, {
    bool typing = false,
    List<Para>? styles,
  }) {
    final head = items[a.para], last = items[b.para];
    // Um vazio depois de um travado: some, e o travado não muda.
    if (parts.isEmpty &&
        b.para == a.para + 1 &&
        b.offset == 0 &&
        a.offset == head.plain.length &&
        head.para.locked &&
        !last.para.locked &&
        last.para.text.isEmpty &&
        !last.hasBox) {
      _swap(b.para, 1, const [], const [], a);
      return true;
    }
    for (var i = a.para; i <= b.para; i++) {
      if (items[i].para.locked) return _refuse();
    }
    final before = cutRuns(head.para.runs, 0, a.offset);
    final after = cutRuns(last.para.runs, b.offset, last.para.text.length);
    if (parts.length < 2) {
      final middle = parts.firstOrNull ?? const <ParaRun>[];
      final at = Pos(
        a.para,
        a.offset + middle.fold(0, (n, r) => n + r.text.length),
      );
      if (a.para == b.para) {
        final now = head.para.withRuns([...before, ...middle, ...after]);
        if (typing) {
          _type(head, now, at);
        } else {
          _swap(a.para, 1, [head], [now], at);
        }
        return true;
      }
      // Apagar do começo de um parágrafo até o meio de outro deixa o outro.
      final keep = a.offset == 0 && after.isNotEmpty ? last : head;
      for (var i = a.para; i <= b.para; i++) {
        if (items[i] != keep && items[i].hasBox) return _refuse();
      }
      _swap(
        a.para,
        b.para - a.para + 1,
        [keep],
        [
          keep.para.withRuns([...before, ...middle, ...after]),
        ],
        at,
      );
      return true;
    }
    for (var i = a.para + 1; i < b.para; i++) {
      if (items[i].hasBox) return _refuse();
    }
    final style = head.para.style, align = head.para.align;
    // Depois de um título ou de uma cena vem o texto.
    final next = headingLevel(style) != null || style == sceneStyleName
        ? body
        : style;
    Para made(int i, List<ParaRun> runs) => styles != null
        ? styles[i].withRuns(runs)
        : Para(next, runs, align: next == style ? align : ParaAlign.style);
    // O do livro de que os novos vêm depois: é a cara dele que o computador dá.
    final above = items
        .take(a.para + 1)
        .where((x) => x.origin != null)
        .lastOrNull;
    final n = parts.length;
    final end = [...parts.last, ...after];
    final apart = b.para > a.para;
    _swap(
      a.para,
      b.para - a.para + 1,
      [
        head,
        for (var i = 1; i < n; i++)
          i == n - 1 && apart ? last : PageItem.after(above, made(i, parts[i])),
      ],
      [
        if (styles != null && before.isEmpty)
          styles.first
        else
          head.para.withRuns([...before, ...parts.first]),
        for (var i = 1; i < n - 1; i++) made(i, parts[i]),
        if (apart && after.isNotEmpty)
          last.para.withRuns(end)
        else
          // O que sobra de um título partido ao colar ainda é dele.
          styles != null && after.isNotEmpty
              ? head.para.withRuns(end)
              : made(n - 1, end),
      ],
      Pos(a.para + n - 1, parts.last.fold(0, (n, r) => n + r.text.length)),
    );
    return true;
  }

  /// Os [count] parágrafos em [at] passam a ser [now], com o texto [paras],
  /// num passo só do desfazer.
  void _swap(
    int at,
    int count,
    List<PageItem> now,
    List<Para> paras,
    Pos caret, {
    Pos? base,
  }) {
    commit();
    final before = [
      for (final x in items.getRange(at, at + count)) (x, x.para),
    ];
    final was = _caret;
    for (final (i, x) in now.indexed) {
      x
        ..para = paras[i]
        ..touched = true;
      x.turn.value++;
    }
    items.replaceRange(at, at + count, now);
    if (start > at) {
      start = start >= at + count ? start + now.length - count : at;
    }
    start = start.clamp(0, max(0, items.length - 1));
    _place(base ?? caret, caret);
    _push((
      at: at,
      before: before,
      after: [for (final x in now) (x, x.para)],
      from: was,
      to: _caret,
    ));
    _edited();
  }

  /// O que se digita num parágrafo: as letras seguidas são um passo só.
  void _type(PageItem x, Para now, Pos caret) {
    final was = x.para;
    // Um passo é uma frase, ou o que se fez até uma pausa; apagar não se
    // mistura com escrever.
    final shrinks = now.text.length < was.text.length;
    if (_typing != null && (shrinks != _shrinking || _typing!.$1 != x)) {
      commit();
    }
    _shrinking = shrinks;
    if (_typing == null) {
      _typing = (x, was);
      _typingFrom = _caret;
      _undone.clear();
    }
    x
      ..para = now
      ..touched = true;
    x.turn.value++;
    _place(caret, caret);
    _pause?.cancel();
    final o = caret.offset;
    if (!shrinks &&
        o - _typingFrom.extent.offset > 2 &&
        o <= now.text.length &&
        now.text[o - 1] == ' ' &&
        '.!?…'.contains(now.text[o - 2])) {
      commit();
    } else {
      _pause = Timer(const Duration(seconds: 1), commit);
    }
    _changed();
    _moved();
  }

  /// As marcas de quem escreve em [a]: as do trecho trocado ou as da letra de
  /// antes; no começo, as da primeira.
  int _lookAt(Pos a, Pos b) {
    final runs = items[a.para].para.runs;
    if (runs.isEmpty || items[a.para].para.locked) return 0;
    final want = a < b || a.offset == 0 ? a.offset : a.offset - 1;
    var at = 0;
    for (final r in runs) {
      at += r.text.length;
      if (want < at) return r.flags;
    }
    return runs.last.flags;
  }

  /// Texto puro entre [a] e [b], com as marcas de onde ele entra.
  bool write(Pos a, Pos b, String text) {
    final next = _next, flags = next ?? _lookAt(a, b);
    final tidy = tidyPaste(
      text,
      atStart: items[a.para].plain.substring(0, a.offset).trim().isEmpty,
      atEnd: items[b.para].plain.substring(b.offset).trim().isEmpty,
    );
    final ok = replace(a, b, [
      if (tidy.isNotEmpty)
        for (final l in tidy.split('\n')) [ParaRun.of(l, flags)],
    ], typing: true);
    // Apagar não esquece o negrito que se acabou de ligar.
    if (ok && text.isEmpty) _next = next;
    return ok;
  }

  /// Acabaram de escrever uma letra: a pontuação do livro. A troca é um passo
  /// só do desfazer, e o que a pessoa digitou volta com ele.
  void refine() {
    if (!_library.smartMarks) return;
    final p = extent, swap = smartSwap(items[p.para].plain, p.offset);
    if (swap == null) return;
    commit();
    write(Pos(p.para, p.offset - swap.$1), p, swap.$2);
    commit();
  }

  /// A tecla de apagar de um teclado de verdade, para trás ou para a frente.
  void deleteKey(int by) {
    final p = extent, q = collapsed ? step(p, by) : base;
    if (p == q) return;
    p < q
        ? replace(p, q, const [], typing: true)
        : replace(q, p, const [], typing: true);
  }

  void insert(String text) {
    commit();
    if (write(from, to, text)) commit();
  }

  /// O travessão no cursor; no começo do parágrafo, com o espaço da fala.
  void insertDash() => insert(from.offset == 0 ? '— ' : '—');

  /// Aspas em volta do trecho selecionado, ou um par com o cursor no meio.
  void insertQuotes() {
    final a = from, b = to;
    if (items[a.para].para.locked || items[b.para].para.locked) {
      return onRefused?.call();
    }
    ParaRun mark(String t, Pos p) => ParaRun.of(t, _lookAt(p, p));
    final one = a.para == b.para, runs = items[a.para].para.runs;
    final z = items[b.para].para.runs, end = items[b.para].para.text.length;
    final now = [
      items[a.para].para.withRuns([
        ...cutRuns(runs, 0, a.offset),
        mark('“', a),
        if (one) ...[
          ...cutRuns(runs, a.offset, b.offset),
          mark('”', b),
          ...cutRuns(runs, b.offset, end),
        ] else
          ...cutRuns(runs, a.offset, items[a.para].para.text.length),
      ]),
      for (var i = a.para + 1; i < b.para; i++) items[i].para,
      if (!one)
        items[b.para].para.withRuns([
          ...cutRuns(z, 0, b.offset),
          mark('”', b),
          ...cutRuns(z, b.offset, end),
        ]),
    ];
    _swap(
      a.para,
      now.length,
      items.sublist(a.para, b.para + 1),
      now,
      a == b
          ? Pos(a.para, a.offset + 1)
          : Pos(b.para, b.offset + (one ? 2 : 1)),
    );
  }

  // ------------------------------------------------------------- a cara --

  /// Os pedaços do trecho que se podem mudar: o parágrafo, de onde a onde.
  Iterable<(int, int, int)> get _pieces sync* {
    final a = from, b = to;
    for (var i = a.para; i <= b.para && i < items.length; i++) {
      if (items[i].para.locked) continue;
      yield (
        i,
        i == a.para ? a.offset : 0,
        i == b.para ? b.offset : items[i].para.text.length,
      );
    }
  }

  /// Os parágrafos do trecho que se podem mudar.
  Iterable<Para> get picked => _pieces.map((p) => items[p.$1].para);

  /// [flag] é uma das marcas do [ParaRun]: se vale para o trecho todo.
  bool isOn(int flag) {
    if (items.isEmpty) return false;
    if (collapsed) return (_next ?? _lookAt(extent, extent)) & flag != 0;
    var any = false;
    for (final (i, a, z) in _pieces) {
      for (final r in cutRuns(items[i].para.runs, a, z)) {
        if (r.flags & flag == 0) return false;
        any = true;
      }
    }
    return any;
  }

  /// Liga ou desliga no trecho; sem trecho, para o que vier.
  void toggle(int flag) {
    final on = !isOn(flag);
    int turn(int f) => on ? f | flag : f & ~flag;
    if (collapsed) {
      _next = turn(_next ?? _lookAt(extent, extent));
      commit();
      return _tell();
    }
    _reshape(
      (x, a, z) => x.para.withRuns([
        ...cutRuns(x.para.runs, 0, a),
        for (final r in cutRuns(x.para.runs, a, z))
          ParaRun.of(r.text, turn(r.flags)),
        ...cutRuns(x.para.runs, z, x.para.text.length),
      ]),
    );
  }

  void setStyle(String style) => _reshape((x, _, _) => x.styled(style));
  void setAlign(ParaAlign align) =>
      _reshape((x, _, _) => Para(x.para.style, x.para.runs, align: align));

  /// Muda a cara do trecho num passo só; ele continua selecionado.
  void _reshape(Para Function(PageItem x, int from, int to) change) {
    final now = {for (final (i, a, z) in _pieces) i: change(items[i], a, z)};
    if (now.entries.every((e) {
      final p = items[e.key].para;
      return p == e.value && p.align == e.value.align;
    })) {
      return;
    }
    final a = from.para, was = _caret, silent = !writing;
    if (silent) _enter();
    _swap(
      a,
      to.para - a + 1,
      items.sublist(a, to.para + 1),
      [for (var i = a; i <= to.para; i++) now[i] ?? items[i].para],
      was.extent,
      base: was.base,
    );
    if (silent) {
      _leave();
      notifyListeners();
    }
  }

  // ------------------------------------------------------ copiar e colar --

  /// O texto do trecho, um parágrafo por linha; os vazios não se veem, e não
  /// vão.
  String copy() {
    final a = from, b = to, paras = <Para>[];
    for (var i = a.para; i <= b.para && i < items.length; i++) {
      final x = items[i], t = x.plain;
      final f = i == a.para ? a.offset : 0,
          z = i == b.para ? b.offset : t.length;
      if (t.isEmpty) continue;
      paras.add(
        x.para.locked
            ? Para(body, [ParaRun(t.substring(f, z))])
            : x.para.withRuns(cutRuns(x.para.runs, f, z)),
      );
    }
    final text = paras.map((p) => p.text).join('\n');
    _copied = (text: text, doc: '$_folder/$_id', paras: paras);
    return text;
  }

  /// Cola [text] no lugar do trecho; o que se copiou daqui volta com as marcas
  /// e, no mesmo documento, com os estilos.
  void paste(String text) {
    final c = _copied;
    if (c == null || c.text != text || c.paras.isEmpty) return insert(text);
    commit();
    replace(
      from,
      to,
      [for (final p in c.paras) p.runs],
      styles: c.doc == '$_folder/$_id'
          ? c.paras
          : [
              for (final p in c.paras)
                Para(body, p.runs, align: ParaAlign.style),
            ],
    );
  }

  /// Tira o trecho do texto. Lendo, os parágrafos inteiros somem sem deixar um
  /// vazio no lugar.
  bool removeSelected() {
    final wrote = writing;
    return _within(() {
      final a = from, b = to;
      final count = b.para - a.para + 1;
      if (wrote ||
          a.offset > 0 ||
          b.offset < items[b.para].plain.length ||
          count == 1 ||
          count == items.length) {
        return replace(a, b, const []);
      }
      for (final x in items.getRange(a.para, b.para + 1)) {
        if (x.para.locked || x.hasBox) return _refuse();
      }
      _swap(a.para, count, const [], const [], Pos(a.para, 0));
      return true;
    });
  }

  /// Uma cena nova, como no computador (D-079): um parágrafo vazio vira o
  /// separador; com texto, o separador vem depois dele. Embaixo, um vazio.
  void insertScene() {
    final i = active;
    if (i == null) return;
    final x = items[i], was = x.para;
    if (was.locked) return onRefused?.call();
    final scene = Para(sceneStyleName, const [
      ParaRun(sceneSeparator),
    ], align: ParaAlign.style);
    final above = items.take(i + 1).where((x) => x.origin != null).lastOrNull;
    final below = Para(
      body,
      const [],
      align: above != null && above.para.style == body
          ? above.para.align
          : ParaAlign.style,
    );
    final now = [if (was.text.trim().isNotEmpty) was, scene, below];
    showKeyboard();
    _swap(
      i,
      1,
      [x, for (final p in now.skip(1)) PageItem.after(above, p)],
      now,
      Pos(i + now.length - 1, 0),
    );
  }

  /// O que há do ponto [offset] de [x] em diante, para outro capítulo; null se
  /// não sobra texto de um dos lados. Um separador no começo não vai.
  List<Para>? tailFrom(PageItem x, int offset) {
    final i = items.indexOf(x);
    if (i < 0) return null;
    final p = x.para, at = offset.clamp(0, p.text.length);
    bool some(Iterable<Para> all) =>
        all.any((p) => p.locked || p.text.trim().isNotEmpty);
    final tail = [
      if (at < p.text.length)
        at == 0 ? p : p.withRuns(cutRuns(p.runs, at, p.text.length)),
      for (final x in items.skip(i + 1)) x.para,
    ];
    final skip = tail.indexWhere(
      (p) => p.locked || p.style != sceneStyleName && p.text.trim().isNotEmpty,
    );
    final head = [
      for (final x in items.take(i)) x.para,
      p.withRuns(cutRuns(p.runs, 0, at)),
    ];
    return skip < 0 || !some(head) ? null : tail.sublist(skip);
  }

  /// Tira o que [tailFrom] deu. Não se desfaz: já está no outro capítulo.
  void cutFrom(PageItem x, int offset) {
    _enter();
    commit();
    final i = items.indexOf(x), at = offset.clamp(0, x.para.text.length);
    if (at > 0) {
      x
        ..para = x.para.withRuns(cutRuns(x.para.runs, 0, at))
        ..touched = true;
      x.turn.value++;
    }
    items.removeRange(at > 0 ? i + 1 : i, items.length);
    if (start >= items.length) start = max(0, items.length - 1);
    base = extent = _end;
    _done.clear();
    _undone.clear();
    _changed();
    _leave();
    notifyListeners();
  }

  /// Desfaz sem abrir o teclado: o "Desfazer" do aviso.
  void undoClosed() {
    _enter();
    undo();
    close();
  }

  /// Um parágrafo novo no fim.
  void append() {
    _enter();
    final above = items.where((x) => x.origin != null).lastOrNull;
    final now = Para(
      body,
      const [],
      align: above != null && above.para.style == body
          ? above.para.align
          : ParaAlign.style,
    );
    final at = items.length;
    _swap(at, 0, [PageItem.after(above, now)], [now], Pos(at, 0));
    showKeyboard();
  }
}
