// Onde cada letra está na página, e o que se desenha em volta do texto (D-150):
// o fundo da seleção, por baixo; o cursor, as alças e o traço do que o teclado
// compõe, por cima. São duas camadas do tamanho da página, que leem os lugares
// na hora de pintar: acompanham a rolagem sem atraso, e o texto não se desenha
// de novo quando o cursor pisca.
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'page_editor.dart';
import 'page_item.dart';
import 'typing.dart';

/// Um parágrafo na página, que diz ao [PageItem] onde está desenhado.
class ItemBox extends SingleChildRenderObjectWidget {
  const ItemBox({super.key, required this.item, required super.child});
  final PageItem item;

  @override
  RenderItemBox createRenderObject(BuildContext context) => RenderItemBox(item);
  @override
  void updateRenderObject(BuildContext context, RenderItemBox renderObject) =>
      renderObject.item = item;
}

class RenderItemBox extends RenderProxyBox {
  RenderItemBox(this._item);
  PageItem _item;
  set item(PageItem v) {
    if (identical(v, _item)) return;
    _leave();
    _item = v;
    if (attached) v.box = this;
  }

  void _leave() {
    if (identical(_item.box, this)) _item.box = null;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _item.box = this;
  }

  @override
  void detach() {
    _leave();
    super.detach();
  }
}

/// Marca o texto de um bloco entre os desenhos da página.
class TextSpot extends SingleChildRenderObjectWidget {
  const TextSpot({
    super.key,
    required this.lead,
    required this.length,
    required super.child,
  });

  /// As letras do desenho antes das do texto (o recuo), e quantas são as dele.
  final int lead, length;

  @override
  RenderTextSpot createRenderObject(BuildContext context) =>
      RenderTextSpot(lead, length);
  @override
  void updateRenderObject(BuildContext context, RenderTextSpot renderObject) =>
      renderObject
        ..lead = lead
        ..length = length;
}

class RenderTextSpot extends RenderProxyBox {
  RenderTextSpot(this.lead, this.length);
  int lead, length;
  RenderParagraph get text => child! as RenderParagraph;

  /// Num vazio, a única letra do desenho é a que dá altura à linha.
  int _in(int offset) => offset.clamp(0, length) + lead;

  /// O cursor em [offset]: da altura da letra, e não da linha.
  Rect caret(int offset, TextAffinity affinity) {
    final p = TextPosition(offset: _in(offset), affinity: affinity);
    final at = text.getOffsetForCaret(p, Rect.zero);
    final line = text.getFullHeightForCaret(p);
    final size = text.textScaler.scale(text.text.style?.fontSize ?? 14);
    final h = (size * 1.3).clamp(0.0, line);
    return Rect.fromLTWH(at.dx, at.dy + (line - h) / 2, 0, h);
  }

  TextPosition at(Offset local) {
    if (length == 0) return const TextPosition(offset: 0);
    final p = text.getPositionForOffset(
      Offset(local.dx, local.dy.clamp(0, size.height - 1)),
    );
    return TextPosition(
      offset: (p.offset - lead).clamp(0, length),
      affinity: p.affinity,
    );
  }

  Iterable<Rect> boxes(int from, int to, {bool tight = false}) => text
      .getBoxesForSelection(
        TextSelection(baseOffset: _in(from), extentOffset: _in(to)),
        boxHeightStyle: tight ? ui.BoxHeightStyle.tight : ui.BoxHeightStyle.max,
      )
      .map((b) => b.toRect());
}

/// Os textos de um parágrafo na tela, em ordem: um, ou os de uma tabela.
List<RenderTextSpot> spotsOf(PageItem x) {
  final out = <RenderTextSpot>[];
  void look(RenderObject o) =>
      o is RenderTextSpot ? out.add(o) : o.visitChildren(look);
  if (x.box case final box?) look(box);
  return out;
}

/// O lugar do cursor em [p], na medida de [to]; null se não está montado.
Rect? caretOn(RenderBox to, PageEditor editor, Pos p, TextAffinity affinity) {
  if (p.para >= editor.items.length) return null;
  final spots = spotsOf(editor.items[p.para]);
  var left = p.offset;
  for (final s in spots) {
    if (left > s.length && s != spots.last) {
      left -= s.length;
      continue;
    }
    final r = s.caret(left, affinity);
    return to.globalToLocal(s.localToGlobal(r.topLeft)) & r.size;
  }
  return null;
}

/// O que se vê do cursor e das alças agora.
class MarksState extends ChangeNotifier {
  bool _blink = true, _grips = false, _dragging = false;

  /// Aceso, no piscar.
  bool get blink => _blink;
  bool get grips => _grips;

  /// Uma alça na mão: ela não tapa a letra na lupa.
  bool get dragging => _dragging;

  void set({bool? blink, bool? grips, bool? dragging}) {
    final was = (_blink, _grips, _dragging);
    _blink = blink ?? _blink;
    _grips = grips ?? _grips;
    _dragging = dragging ?? _dragging;
    if (was == (_blink, _grips, _dragging)) return;
    notifyListeners();
  }
}

enum Grip { start, end, caret }

/// Uma camada da página: a de baixo ([wash]) ou a de cima.
class PageMarks extends LeafRenderObjectWidget {
  const PageMarks({
    super.key,
    required this.editor,
    required this.state,
    required this.repaint,
    required this.color,
    this.wash = false,
  });
  final PageEditor editor;
  final MarksState state;
  final Listenable repaint;
  final Color color;
  final bool wash;

  @override
  RenderPageMarks createRenderObject(BuildContext context) =>
      RenderPageMarks(this);
  @override
  void updateRenderObject(BuildContext context, RenderPageMarks renderObject) =>
      renderObject.widget = this;
}

class RenderPageMarks extends RenderBox {
  RenderPageMarks(this._w);

  /// A alça, e a que distância dela o dedo a pega.
  static const radius = 11.0, _reach = 24.0;

  PageMarks _w;
  set widget(PageMarks w) {
    if (attached && !identical(w.repaint, _w.repaint)) {
      _w.repaint.removeListener(markNeedsPaint);
      w.repaint.addListener(markNeedsPaint);
    }
    _w = w;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _w.repaint.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _w.repaint.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get isRepaintBoundary => true;
  @override
  bool get sizedByParent => true;
  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  Rect? caretAt(Pos p, TextAffinity affinity) =>
      caretOn(this, _w.editor, p, affinity);

  /// As alças à vista, e o cursor de cada uma.
  Iterable<(Grip, Rect)> get grips sync* {
    final e = _w.editor;
    if (_w.wash || !_w.state.grips || e.collapsed && !e.writing) return;
    bool seen(Rect r) => r.bottom >= 0 && r.bottom <= size.height;
    if (e.collapsed) {
      final r = caretAt(e.extent, e.affinity);
      if (r != null && seen(r)) yield (Grip.caret, r);
      return;
    }
    final a = caretAt(e.from, TextAffinity.downstream);
    final z = caretAt(e.to, TextAffinity.upstream);
    if (a != null && seen(a)) yield (Grip.start, a);
    if (z != null && seen(z)) yield (Grip.end, z);
  }

  static Offset centerOf(Grip g, Rect r) => switch (g) {
    Grip.start => r.bottomLeft + const Offset(-radius, radius),
    Grip.end => r.bottomLeft + const Offset(radius, radius),
    Grip.caret => r.bottomLeft + const Offset(0, radius * 1.4),
  };

  /// A alça debaixo do dedo, a mais perto.
  (Grip, Rect)? gripAt(Offset p) {
    (Grip, Rect)? best;
    var near = double.infinity;
    for (final (g, r) in grips) {
      final d = p - centerOf(g, r);
      if (d.dx.abs() > _reach || d.dy.abs() > _reach) continue;
      if (d.distance < near) {
        near = d.distance;
        best = (g, r);
      }
    }
    return best;
  }

  @override
  bool hitTestSelf(Offset position) => gripAt(position) != null;

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas
      ..save()
      ..clipRect(offset & size)
      ..translate(offset.dx, offset.dy);
    _w.wash ? _paintWash(canvas) : _paintMarks(canvas);
    canvas.restore();
  }

  void _paintWash(Canvas canvas) {
    final e = _w.editor;
    if (e.collapsed) return;
    final paint = Paint()
      ..color = _w.color
      // Sem um risco entre as linhas.
      ..isAntiAlias = false;
    final a = e.from, z = e.to;
    for (var i = a.para; i <= z.para && i < e.items.length; i++) {
      final spots = spotsOf(e.items[i]);
      var at = 0;
      for (final s in spots) {
        final from = i == a.para ? a.offset - at : 0;
        final to = i == z.para ? z.offset - at : s.length;
        at += s.length;
        final here = globalToLocal(s.localToGlobal(Offset.zero));
        if (here.dy > size.height) return;
        if (here.dy + s.size.height < 0) continue;
        void wash(Rect r) {
          final box = r.shift(here);
          canvas.drawRect(
            Rect.fromLTRB(box.left, box.top, box.right, box.bottom + .5),
            paint,
          );
        }

        if (from < s.length && to > 0) s.boxes(from, to).forEach(wash);
        // O fim do parágrafo também está no trecho.
        if (i < z.para && s == spots.last) {
          final c = s.caret(s.length, TextAffinity.upstream);
          wash(Rect.fromLTWH(c.left, c.top, 6, c.height));
        }
      }
    }
  }

  void _paintMarks(Canvas canvas) {
    final e = _w.editor, state = _w.state;
    final paint = Paint()..color = _w.color;
    void bar(Rect r) =>
        canvas.drawRect(Rect.fromLTWH(r.left - 1, r.top, 2, r.height), paint);

    if (e.writing && e.composing != null) {
      final (a, z) = e.composing!;
      for (final s in spotsOf(e.items[a.para]).take(1)) {
        final here = globalToLocal(s.localToGlobal(Offset.zero));
        for (final b in s.boxes(a.offset, z.offset, tight: true)) {
          final r = b.shift(here);
          canvas.drawRect(
            Rect.fromLTWH(r.left, r.bottom - 1, r.width, 1),
            paint,
          );
        }
      }
    }
    if (e.writing && e.collapsed && (state.blink || state.dragging)) {
      final r = caretAt(e.extent, e.affinity);
      if (r != null) bar(r);
    }
    for (final (g, r) in grips) {
      final moving =
          state.dragging &&
          (e.collapsed || (g == Grip.start) == (e.extent < e.base));
      if (g != Grip.caret) bar(r);
      if (moving) continue;
      final c = centerOf(g, r);
      if (g == Grip.caret) {
        canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy - radius * 1.4)
            ..lineTo(c.dx + radius * .72, c.dy - radius * .7)
            ..lineTo(c.dx - radius * .72, c.dy - radius * .7)
            ..close(),
          paint,
        );
      } else {
        canvas.drawRect(
          Rect.fromLTWH(
            g == Grip.start ? c.dx : c.dx - radius,
            c.dy - radius,
            radius,
            radius,
          ),
          paint,
        );
      }
      canvas.drawCircle(c, radius, paint);
    }
  }
}

/// O parágrafo em que se escreve, para o leitor de tela: um campo de texto, com
/// o cursor dele. Os outros continuam a ser o texto que são.
class FieldSemantics extends SingleChildRenderObjectWidget {
  const FieldSemantics({
    super.key,
    required this.editor,
    required this.item,
    required this.active,
    required this.onCopy,
    required this.onPaste,
    required super.child,
  });
  final PageEditor editor;
  final PageItem item;
  final bool active;
  final void Function({bool cut}) onCopy;
  final VoidCallback onPaste;

  @override
  RenderFieldSemantics createRenderObject(BuildContext context) =>
      RenderFieldSemantics(this);
  @override
  void updateRenderObject(
    BuildContext context,
    RenderFieldSemantics renderObject,
  ) => renderObject.widget = this;
}

class RenderFieldSemantics extends RenderProxyBox {
  RenderFieldSemantics(this._w);
  FieldSemantics _w;
  set widget(FieldSemantics w) {
    _w = w;
    markNeedsSemanticsUpdate();
  }

  void _listen() {
    if (_w.active) markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _w.editor.tools.addListener(_listen);
  }

  @override
  void detach() {
    _w.editor.tools.removeListener(_listen);
    super.detach();
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (!_w.active) super.visitChildrenForSemantics(visitor);
  }

  int get _para => _w.editor.items.indexOf(_w.item);

  void _go(Pos to, {required bool extend}) =>
      extend ? _w.editor.select(_w.editor.base, to) : _w.editor.moveTo(to);

  /// Uma palavra para o lado [by], ou o parágrafo seguinte.
  Pos _word(int by) {
    final e = _w.editor, p = e.step(e.extent, by);
    if (p.para != e.extent.para) return p;
    final (a, z) = wordIn(_w.item.plain, p.offset);
    final to = by < 0 ? a : z;
    return Pos(p.para, by < 0 == to < e.offset ? to : p.offset);
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (!_w.active) return;
    final e = _w.editor, text = _w.item.plain;
    int within(Pos p) => p.para < e.extent.para
        ? 0
        : p.para > e.extent.para
        ? text.length
        : p.offset.clamp(0, text.length);
    config
      ..isSemanticBoundary = true
      ..isTextField = true
      ..isMultiline = true
      ..isFocused = true
      ..textDirection = TextDirection.ltr
      ..value = text
      ..textSelection = TextSelection(
        baseOffset: within(e.base),
        extentOffset: within(e.extent),
      )
      ..onTap = e.showKeyboard
      ..onSetSelection = ((s) {
        final i = _para;
        if (i >= 0) e.select(Pos(i, s.baseOffset), Pos(i, s.extentOffset));
      })
      ..onSetText = ((t) {
        final i = _para;
        if (i >= 0) e.write(Pos(i, 0), Pos(i, _w.item.plain.length), t);
      })
      ..onMoveCursorForwardByCharacter = ((extend) =>
          _go(e.step(e.extent, 1), extend: extend))
      ..onMoveCursorBackwardByCharacter = ((extend) =>
          _go(e.step(e.extent, -1), extend: extend))
      ..onMoveCursorForwardByWord = ((extend) => _go(_word(1), extend: extend))
      ..onMoveCursorBackwardByWord = ((extend) =>
          _go(_word(-1), extend: extend))
      ..onPaste = _w.onPaste;
    if (!e.collapsed) {
      config
        ..onCopy = _w.onCopy
        ..onCut = () => _w.onCopy(cut: true);
    }
  }
}
