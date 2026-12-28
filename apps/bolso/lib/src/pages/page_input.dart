// O teclado e o texto do capítulo (D-150). O teclado vê uma janela: os
// parágrafos da seleção e um de cada lado, unidos por "\n". Apagar no começo de
// um parágrafo, para ele, é apagar o "\n".
import 'package:flutter/services.dart';

import 'page_editor.dart';
import 'typing.dart';

class PageInput with TextInputClient {
  PageInput(this._editor);
  final PageEditor _editor;

  /// A tela em que se escreve.
  int? viewId;
  Brightness brightness = Brightness.light;

  TextInputConnection? _line;

  /// O primeiro parágrafo da janela, e quantos ficam depois dela: uma mudança
  /// dentro dela não mexe em nenhum dos dois.
  int _first = 0, _after = 0;
  TextEditingValue _last = TextEditingValue.empty;
  bool _own = false;

  bool get attached => _line?.attached ?? false;

  /// Com o dedo arrastando, o teclado só sabe no fim.
  set hold(bool v) {
    _hold = v;
    if (!v) sync();
  }

  bool _hold = false;

  void open() {
    if (!attached) {
      _line = TextInput.attach(
        this,
        TextInputConfiguration(
          viewId: viewId,
          inputType: TextInputType.multiline,
          inputAction: TextInputAction.newline,
          textCapitalization: TextCapitalization.sentences,
          keyboardAppearance: brightness,
        ),
      );
      _frame();
      _last = _value;
      _line!.setEditingState(_last);
    }
    _line!.show();
  }

  void close() {
    final line = _line;
    _line = null;
    line?.close();
  }

  /// O texto ou a seleção mudaram por fora do teclado.
  void sync() {
    if (_own || _hold || !attached) return;
    _frame();
    _send();
  }

  void _send() {
    final v = _value;
    if (v == _last) return;
    _last = v;
    _line!.setEditingState(v);
  }

  void _frame() {
    final n = _editor.items.length;
    _first = (_editor.from.para - 1).clamp(0, n);
    _after = (n - _editor.to.para - 2).clamp(0, n);
  }

  int get _end => _editor.items.length - _after;

  /// Uma quebra dentro do parágrafo não é o fim dele.
  String _text(int i) => _editor.items[i].plain.replaceAll('\n', '\u2028');

  int _offsetOf(Pos p) {
    var at = p.offset;
    for (var i = _first; i < p.para; i++) {
      at += _editor.items[i].plain.length + 1;
    }
    return at;
  }

  Pos _posOf(int offset) {
    var left = offset;
    for (var i = _first; i < _end; i++) {
      final length = _editor.items[i].plain.length;
      if (left <= length) return Pos(i, left);
      left -= length + 1;
    }
    return Pos(_end - 1, _editor.items[_end - 1].plain.length);
  }

  TextEditingValue get _value {
    final c = _editor.composing;
    return TextEditingValue(
      text: [for (var i = _first; i < _end; i++) _text(i)].join('\n'),
      selection: TextSelection(
        baseOffset: _offsetOf(_editor.base),
        extentOffset: _offsetOf(_editor.extent),
      ),
      composing: c == null
          ? TextRange.empty
          : TextRange(start: _offsetOf(c.$1), end: _offsetOf(c.$2)),
    );
  }

  @override
  void updateEditingValue(TextEditingValue value) {
    if (!attached || value == _last) return;
    final old = _last.text, s = value.selection;
    _last = value;
    _own = true;
    // O que o teclado tem é o que ficou no texto: vale o cursor dele.
    var agreed = true, typed = false;
    if (value.text != old) {
      final (a, z) = sameEnds(old, value);
      final fresh = value.text.substring(a, value.text.length - z);
      typed = fresh.length == 1 && fresh != '\n' && old.length - z == a;
      agreed =
          _editor.write(_posOf(a), _posOf(old.length - z), fresh) &&
          _value.text == value.text;
    } else if (s.isValid &&
        s.start == 0 &&
        s.end == value.text.length &&
        s.end > 0 &&
        (_first > 0 || _after > 0)) {
      // O "selecionar tudo" do teclado só conhece a janela.
      _editor.selectAll();
      agreed = false;
    }
    if (agreed && s.isValid) {
      _editor.typedAt(
        _posOf(s.baseOffset),
        _posOf(s.extentOffset),
        value.isComposingRangeValid && !value.composing.isCollapsed
            ? (_posOf(value.composing.start), _posOf(value.composing.end))
            : null,
      );
      if (typed && s.isCollapsed) _editor.refine();
    }
    // A janela anda quando o cursor chega à borda, e nunca no meio de uma
    // palavra: trocar o texto do teclado encerra a composição dele.
    if (_editor.composing == null &&
        (_editor.from.para <= _first && _first > 0 ||
            _editor.to.para >= _end - 1 && _after > 0 ||
            _end - _first > _editor.to.para - _editor.from.para + 8)) {
      _frame();
    }
    _send();
    _own = false;
  }

  @override
  TextEditingValue get currentTextEditingValue => _last;
  @override
  AutofillScope? get currentAutofillScope => null;
  @override
  void performAction(TextInputAction action) {}
  @override
  void performPrivateCommand(String action, Map<String, dynamic> data) {}
  @override
  void updateFloatingCursor(RawFloatingCursorPoint point) {}
  @override
  void showAutocorrectionPromptRect(int start, int end) {}

  /// Outro campo do app pegou o teclado.
  @override
  void connectionClosed() {
    _line = null;
    _editor.close();
  }
}
