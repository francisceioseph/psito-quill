// O campo de um parágrafo com negrito e itálico. O TextField só conhece texto
// puro: aqui cada unidade do texto tem as marcas dela, que acompanham o que a
// pessoa (ou o teclado) muda.
//
// O começo guarda um caractere invisível: os teclados de tela não avisam o
// apagar num campo vazio ou no começo, e é a falta dele que diz.
import 'package:flutter/material.dart';
import 'package:psito_quill_book/paragraphs.dart';

const _mark = '\u200b';

class RunsController extends TextEditingController {
  RunsController(List<ParaRun> runs, {int offset = 0}) {
    final text = runs.map((r) => r.text).join();
    _flags = [0, for (final r in runs) ...List.filled(r.text.length, r.flags)];
    _known = '$_mark$text';
    super.value = TextEditingValue(
      text: _known,
      selection: TextSelection.collapsed(offset: offset + 1),
    );
  }

  /// O texto quebrou: os pedaços, em ordem, e quantas letras do último já
  /// estavam depois do cursor.
  void Function(List<List<ParaRun>> parts, int tail)? onNewLine;

  /// Um texto de vários parágrafos vindo de fora (D-146): os fins de linha de
  /// outros sistemas, as linhas em branco entre os parágrafos e os espaços das
  /// pontas não são do livro. Um Enter sozinho não é um colar, e fica.
  static String tidyPaste(
    String text, {
    required bool atStart,
    required bool atEnd,
  }) {
    var t = text.replaceAll(RegExp('\r\n?|[\u2028\u2029\v\f]'), '\n');
    if (t.trim().isEmpty || !t.trim().contains('\n') && !t.contains('\n\n')) {
      return t;
    }
    t = t
        .replaceAll(RegExp('[\u200b\ufeff]'), '')
        .replaceAll(RegExp(r'[^\S\n]*\n\s*'), '\n');
    if (atStart) t = t.trimLeft();
    if (atEnd) t = t.trimRight();
    return t;
  }

  /// O que se desenha no lugar do caractere invisível: o recuo da primeira
  /// linha. Tem de valer um caractere.
  InlineSpan? lead;

  /// Trocar as aspas retas, os hífens e os três pontos pelos do livro.
  bool smart = false;

  /// Antes e depois de uma troca dessas: ela é um passo só do desfazer, e o
  /// que a pessoa digitou volta com ele.
  void Function()? onSmart;

  /// Apagaram o começo; false se não há com o que juntar.
  bool Function()? onStartDeleted;

  /// As marcas de cada unidade de [text], a do caractere invisível junto.
  late List<int> _flags;
  late String _known;

  /// As marcas para o que se escrever a seguir, se a pessoa as escolheu.
  int? _next;
  int _changes = 0;

  /// Muda quando o texto ou as marcas mudam (e não com o cursor).
  String get version => '$_changes';

  List<ParaRun> get runs => _runs(1, _known.length);

  List<ParaRun> _runs(int from, int to) => normalRuns([
    for (var i = from; i < to; i++) ParaRun.of(_known[i], _flags[i]),
  ]);

  @override
  set value(TextEditingValue v) {
    if (v.text == _known) {
      // O cursor não fica antes do caractere invisível.
      final s = v.selection;
      if (s.isValid && s.start < 1) {
        v = v.copyWith(
          selection: s.copyWith(
            baseOffset: s.baseOffset < 1 ? 1 : s.baseOffset,
            extentOffset: s.extentOffset < 1 ? 1 : s.extentOffset,
          ),
        );
      }
      if (v.selection != value.selection) _next = null;
      super.value = v;
      return;
    }
    final old = _known;
    var now = v.text;
    // O trecho trocado: o que há entre o começo e o fim iguais. O cursor
    // desempata as letras repetidas.
    var a = 0;
    final most = v.selection.isValid && v.selection.isCollapsed
        ? v.selection.baseOffset
        : now.length;
    while (a < old.length && a < now.length && a < most && old[a] == now[a]) {
      a++;
    }
    var z = 0;
    while (z < old.length - a &&
        z < now.length - a &&
        old[old.length - 1 - z] == now[now.length - 1 - z]) {
      z++;
    }
    if (onNewLine != null && a > 0) {
      final fresh = now.substring(a, now.length - z);
      final tidy = tidyPaste(
        fresh,
        atStart: old.substring(1, a).trim().isEmpty,
        atEnd: old.substring(old.length - z).trim().isEmpty,
      );
      if (tidy != fresh) {
        now = now.replaceRange(a, now.length - z, tidy);
        v = TextEditingValue(
          text: now,
          selection: TextSelection.collapsed(offset: a + tidy.length),
        );
      }
    }
    final added = now.length - z - a;
    final look = _next ?? _lookAt(a, old.length - z);
    _flags = [
      ..._flags.take(a),
      ...List.filled(added, look),
      ..._flags.skip(old.length - z),
    ];
    _known = now;
    _changes++;
    if (!now.startsWith(_mark)) {
      // Some o começo: juntar com o de cima, ou pô-lo de volta.
      final only = now == old.substring(1);
      _known = '$_mark$now';
      _flags.insert(0, 0);
      if (only && (onStartDeleted?.call() ?? false)) return;
      final s = v.selection;
      v = TextEditingValue(
        text: _known,
        selection: s.isValid
            ? TextSelection(
                baseOffset: s.baseOffset + 1,
                extentOffset: s.extentOffset + 1,
              )
            : TextSelection.collapsed(offset: _known.length),
      );
    }
    final fresh = now.substring(a, a + added);
    if (fresh.contains('\n') && onNewLine != null) {
      final shift = _known.length - now.length;
      final cuts = [
        for (var i = a; i < a + added; i++)
          if (now[i] == '\n') i + shift,
      ];
      var from = 1;
      final parts = <List<ParaRun>>[];
      for (final c in cuts) {
        parts.add(_runs(from, c));
        from = c + 1;
      }
      parts.add(_runs(from, _known.length));
      onNewLine!(parts, z);
      return;
    }
    super.value = v;
    if (smart &&
        added == 1 &&
        now.startsWith(_mark) &&
        v.selection.isCollapsed &&
        v.selection.baseOffset == a + 1) {
      _refine(a);
    }
  }

  static final _opens = RegExp(r'[\s(\[{—–«“‘/\u200b]');

  /// Acabaram de escrever o caractere em [i].
  void _refine(int i) {
    final before = _known[i - 1];
    String back(int n) => i - n < 0 ? '' : _known[i - n];
    switch (_known[i]) {
      case '"':
        _swap(i, i + 1, _opens.hasMatch(before) ? '“' : '”');
      case "'":
        _swap(i, i + 1, _opens.hasMatch(before) ? '‘' : '’');
      case '-' when before == '-' && back(2) != '-':
        _swap(i - 1, i + 1, '—');
      // O hífen e o espaço no começo do parágrafo: uma fala.
      case ' ' when i == 2 && before == '-':
        _swap(1, 2, '—');
      case '.' when before == '.' && back(2) == '.' && back(3) != '.':
        _swap(i - 2, i + 1, '…');
    }
  }

  void _swap(int from, int to, String text) {
    onSmart?.call();
    final cursor = selection.baseOffset - (to - from) + text.length;
    value = TextEditingValue(
      text: _known.replaceRange(from, to, text),
      selection: TextSelection.collapsed(offset: cursor),
    );
    onSmart?.call();
  }

  /// O travessão no cursor; no começo do parágrafo, com o espaço da fala.
  void insertDash() {
    final s = selection;
    if (!s.isValid) return;
    final from = s.start < 1 ? 1 : s.start, to = s.end < 1 ? 1 : s.end;
    final text = from == 1 ? '— ' : '—';
    value = TextEditingValue(
      text: _known.replaceRange(from, to, text),
      selection: TextSelection.collapsed(offset: from + text.length),
    );
  }

  /// Aspas em volta do trecho selecionado, ou um par com o cursor no meio.
  void insertQuotes() {
    final s = selection;
    if (!s.isValid) return;
    final from = s.start < 1 ? 1 : s.start, to = s.end < 1 ? 1 : s.end;
    // Uma de cada vez, a do fim antes: o trecho guarda o negrito e o itálico.
    value = TextEditingValue(
      text: _known.replaceRange(to, to, '”'),
      selection: TextSelection.collapsed(offset: from),
    );
    value = TextEditingValue(
      text: _known.replaceRange(from, from, '“'),
      selection: TextSelection.collapsed(
        offset: from == to ? from + 1 : to + 2,
      ),
    );
  }

  /// As marcas de quem escreve em [at]: as do trecho trocado ou as da letra
  /// de antes; no começo, as da primeira.
  int _lookAt(int at, int end) => at < end && at > 0
      ? _flags[at]
      : at > 1
      ? _flags[at - 1]
      : _flags.length > 1
      ? _flags[1]
      : 0;

  int get _bitsNow {
    final s = selection;
    if (!s.isValid) return 0;
    if (s.isCollapsed) return _next ?? _lookAt(s.start, s.start);
    var all = ParaRun.allFlags;
    for (var i = s.start < 1 ? 1 : s.start; i < s.end; i++) {
      all &= _flags[i];
    }
    return all;
  }

  /// [flag] é uma das marcas do [ParaRun].
  bool isOn(int flag) => _bitsNow & flag != 0;

  /// Liga ou desliga na seleção; sem seleção, para o que vier.
  void toggle(int bit) {
    final s = selection;
    if (!s.isValid) return;
    final on = !isOn(bit);
    if (s.isCollapsed) {
      _next = on ? _bitsNow | bit : _bitsNow & ~bit;
    } else {
      for (var i = s.start < 1 ? 1 : s.start; i < s.end; i++) {
        _flags[i] = on ? _flags[i] | bit : _flags[i] & ~bit;
      }
      _changes++;
    }
    notifyListeners();
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final c = withComposing && value.isComposingRangeValid
        ? value.composing
        : TextRange.empty;
    const composing = ParaRun.allFlags + 1;
    int kind(int i) => _flags[i] | (i >= c.start && i < c.end ? composing : 0);
    final out = <InlineSpan>[];
    final lead = this.lead;
    if (lead != null) {
      out.add(switch (lead) {
        // Só um espaço não dá altura à linha: num campo vazio, o recuo é o
        // espaço depois do caractere invisível.
        WidgetSpan(child: SizedBox(:final width?)) when _known.length == 1 =>
          TextSpan(
            text: _mark,
            style: TextStyle(letterSpacing: width),
          ),
        _ => lead,
      });
    }
    for (var i = lead == null ? 0 : 1; i < _known.length;) {
      final k = kind(i);
      var to = i + 1;
      while (to < _known.length && kind(to) == k) {
        to++;
      }
      out.add(
        TextSpan(
          text: _known.substring(i, to),
          style: TextStyle(
            fontWeight: k & 1 != 0 ? FontWeight.bold : null,
            fontStyle: k & 2 != 0 ? FontStyle.italic : null,
            decoration: k & ~3 == 0
                ? null
                : TextDecoration.combine([
                    if (k & (ParaRun.underlineFlag | composing) != 0)
                      TextDecoration.underline,
                    if (k & ParaRun.strikeFlag != 0) TextDecoration.lineThrough,
                  ]),
          ),
        ),
      );
      i = to;
    }
    return TextSpan(style: style, children: out);
  }
}
