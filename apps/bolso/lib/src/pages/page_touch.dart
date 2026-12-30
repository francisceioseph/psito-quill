// Os dedos na página (D-150): tocar põe o cursor, dois toques pegam a palavra,
// três o parágrafo, segurar e arrastar seleciona palavras, e as alças andam
// letra por letra, com a lupa. Lendo ou escrevendo, é a mesma seleção; o
// teclado só sobe para escrever.
import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:psito_quill_book/paragraphs.dart' show ParaRun;

import '../../l10n/gen/app_localizations.dart';
import '../theme.dart';
import 'page_bars.dart' show topBarHeight;
import 'page_editor.dart';
import 'page_marks.dart';
import 'typing.dart';

class PageTouch extends StatefulWidget {
  const PageTouch({
    super.key,
    required this.editor,
    required this.scroll,
    required this.canWrite,
    required this.onTap,
    required this.onMargin,
    required this.onSelection,
    required this.onRemove,
    required this.onFormat,
    required this.onScrolled,
    this.onComment,
    required this.child,
  });
  final PageEditor editor;
  final ScrollController scroll;
  final bool canWrite;

  /// Um toque no texto, sem nada selecionado; quem recebe começa a escrever, ou
  /// não.
  final void Function(Pos at, TextAffinity affinity) onTap;

  /// Um toque fora do texto.
  final VoidCallback onMargin;

  /// Lendo: há um trecho selecionado, ou deixou de haver.
  final void Function(bool some) onSelection;

  /// Lendo: tirar o trecho, com o aviso; false se não se pode.
  final bool Function() onRemove;
  final VoidCallback onFormat;

  /// Comentar o trecho; null se não se pode.
  final VoidCallback? onComment;

  /// A página andou com o dedo na borda, e parou.
  final VoidCallback onScrolled;
  final Widget child;

  @override
  State<PageTouch> createState() => PageTouchState();
}

class PageTouchState extends State<PageTouch>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  PageEditor get _editor => widget.editor;
  final _focus = FocusNode(debugLabel: 'página');
  final _marks = MarksState();
  final _layer = GlobalKey();
  late Listenable _repaint;
  late final Ticker _edge = createTicker(_edgeTick);

  RenderPageMarks get _m =>
      _layer.currentContext!.findRenderObject()! as RenderPageMarks;

  Timer? _blink, _gripsOut, _menuBack;
  bool _menu = false;

  /// Já se escrevia, e já havia um trecho lendo.
  bool _wrote = false, _had = false;

  /// Quem muda o cursor agora é o dedo: a página não corre atrás dele.
  bool _placing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _editor.tools.addListener(_changed);
    _editor.addListener(_changed);
    _join();
  }

  void _join() => _repaint = Listenable.merge([
    _editor,
    _editor.tools,
    widget.scroll,
    _marks,
  ]);

  @override
  void didUpdateWidget(PageTouch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scroll != widget.scroll) _join();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _editor.input
      ..viewId = View.of(context).viewId
      ..brightness = Theme.brightnessOf(context);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _editor.tools.removeListener(_changed);
    _editor.removeListener(_changed);
    for (final t in [_blink, _gripsOut, _menuBack]) {
      t?.cancel();
    }
    _edge.dispose();
    _focus.dispose();
    _marks.dispose();
    super.dispose();
  }

  void _by(VoidCallback act) {
    _placing = true;
    act();
    _placing = false;
  }

  /// O texto, o cursor ou a vez mudaram.
  void _changed() {
    _wake();
    if (_editor.writing != _wrote) {
      _wrote = _editor.writing;
      _wrote ? _focus.requestFocus() : _focus.unfocus();
      if (!_wrote) _hideMenu();
    }
    final some = !_editor.writing && !_editor.collapsed;
    if (some != _had) {
      _had = some;
      widget.onSelection(some);
    }
    if (_placing || _dragging) return;
    _hideMenu();
    _marks.set(grips: !_editor.collapsed);
    if (_editor.writing) _follow();
  }

  /// O cursor recomeça aceso.
  void _wake() {
    _blink?.cancel();
    _marks.set(blink: true);
    _blink = !_editor.writing
        ? null
        : Timer.periodic(
            const Duration(milliseconds: 530),
            (_) => _marks.set(blink: !_marks.blink),
          );
  }

  double _keyboard = 0;

  @override
  void didChangeMetrics() {
    final v = View.of(context).viewInsets.bottom;
    final settled = v > _keyboard || v == 0 && _editor.panel != null;
    if (settled && _editor.writing && !_dragging) _follow(jump: true);
    _keyboard = v;
  }

  /// Traz o cursor para entre a barra de cima e o teclado.
  void _follow({bool jump = false, bool again = false}) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted || !_editor.writing || !widget.scroll.hasClients) return;
        // O painel já subiu e o teclado ainda desce: a altura é de passagem.
        if (_editor.panel != null && View.of(context).viewInsets.bottom > 0) {
          return;
        }
        final p = widget.scroll.position;
        final r = _m.caretAt(_editor.extent, _editor.affinity);
        if (r == null) {
          // Longe do que está montado: a lista recomeça nele.
          if (again) return;
          _editor.goTo(_editor.extent.para);
          return _follow(jump: true, again: true);
        }
        final h = _m.size.height;
        final by = r.top < topBarHeight + 12
            ? r.top - topBarHeight - 32
            : r.bottom > h - 24
            ? r.bottom - h + 48
            : 0.0;
        final to = (p.pixels + by).clamp(p.minScrollExtent, p.maxScrollExtent);
        if (by == 0 || to == p.pixels) return;
        jump
            ? p.jumpTo(to)
            : unawaited(
                p.animateTo(
                  to,
                  duration: const Duration(milliseconds: 120),
                  curve: Curves.easeOut,
                ),
              );
      })
      ..ensureVisualUpdate();
  }

  // --------------------------------------------- um teclado de verdade --

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (!_editor.writing || e is KeyUpEvent) {
      return KeyEventResult.skipRemainingHandlers;
    }
    final keys = HardwareKeyboard.instance, key = e.logicalKey;
    if (keys.isControlPressed) {
      final VoidCallback? act = switch (key) {
        LogicalKeyboardKey.keyA => _editor.selectAll,
        LogicalKeyboardKey.keyC => copy,
        LogicalKeyboardKey.keyX => () => copy(cut: true),
        LogicalKeyboardKey.keyV => () => unawaited(paste()),
        LogicalKeyboardKey.keyZ when keys.isShiftPressed => _editor.redo,
        LogicalKeyboardKey.keyZ => _editor.undo,
        LogicalKeyboardKey.keyY => _editor.redo,
        LogicalKeyboardKey.keyB => () => _editor.toggle(ParaRun.boldFlag),
        LogicalKeyboardKey.keyI => () => _editor.toggle(ParaRun.italicFlag),
        _ => null,
      };
      if (act != null) {
        act();
        return KeyEventResult.handled;
      }
    }
    final p = _editor.extent;
    Pos to;
    var side = TextAffinity.downstream;
    switch (key) {
      case LogicalKeyboardKey.backspace || LogicalKeyboardKey.delete:
        _editor.deleteKey(key == LogicalKeyboardKey.delete ? 1 : -1);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowLeft:
        to = _editor.step(p, -1);
      case LogicalKeyboardKey.arrowRight:
        to = _editor.step(p, 1);
      case LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.arrowDown:
        (to, side) = _nextLine(p, key == LogicalKeyboardKey.arrowUp);
      default:
        return KeyEventResult.skipRemainingHandlers;
    }
    keys.isShiftPressed
        ? _editor.select(_editor.base, to, affinity: side)
        : _editor.moveTo(to, affinity: side);
    return KeyEventResult.handled;
  }

  (Pos, TextAffinity) _nextLine(Pos p, bool up) {
    final r = _m.caretAt(p, _editor.affinity);
    if (r == null) return (p, _editor.affinity);
    // O vão entre dois parágrafos cai no mais perto: anda até trocar.
    for (var d = r.height * .8; d < r.height * 4; d += 8) {
      final hit = _at(Offset(r.left, up ? r.top - d : r.bottom + d));
      if (hit != null && hit.$1 != p) return hit;
    }
    return (p, _editor.affinity);
  }

  // ------------------------------------------------------------ os dedos --

  /// O lugar do texto debaixo de [local]; com [inside], null fora dele.
  (Pos, TextAffinity)? _at(Offset local, {bool inside = false}) {
    final g = _m.localToGlobal(local + Offset(0, _ahead));
    int? best;
    var near = double.infinity;
    double away(RenderBox b) {
      final top = b.localToGlobal(Offset.zero).dy;
      return g.dy < top
          ? top - g.dy
          : g.dy > top + b.size.height
          ? g.dy - top - b.size.height
          : 0;
    }

    for (final (i, x) in _editor.items.indexed) {
      final b = x.box;
      if (b == null || !b.hasSize) continue;
      if (b.size.height == 0) continue;
      if (inside && b.globalToLocal(g).dx < 0) return null;
      final d = away(b);
      if (d < near) (near, best) = (d, i);
    }
    if (best == null || inside && near > 0) return null;
    RenderTextSpot? spot;
    var before = 0, sum = 0;
    near = double.infinity;
    for (final s in spotsOf(_editor.items[best])) {
      final d = away(s);
      if (d < near) (near, spot, before) = (d, s, sum);
      sum += s.length;
    }
    if (spot == null) return (Pos(best, 0), TextAffinity.downstream);
    final p = spot.at(spot.globalToLocal(g));
    return (Pos(best, before + p.offset), p.affinity);
  }

  Offset _lastTap = Offset.infinite;
  DateTime _lastTapAt = DateTime(0);
  int _taps = 0;

  void _tap(TapUpDetails d) {
    final now = DateTime.now(), at = d.localPosition;
    final again =
        now.difference(_lastTapAt) < const Duration(milliseconds: 350) &&
        (at - _lastTap).distance < 32;
    _taps = again ? _taps + 1 : 1;
    _lastTap = at;
    _lastTapAt = now;
    final wrote = _editor.writing;
    // Lendo, com um trecho selecionado, o toque só o solta.
    if (!wrote && !_editor.collapsed) return clear();
    final hit = _at(at, inside: !wrote);
    if (hit == null) return widget.onMargin();
    final (p, side) = hit;
    if (wrote && _taps > 1) {
      final (a, z) = _taps == 2 ? _editor.wordAt(p) : _editor.paraAt(p);
      _by(() => _editor.select(a, z));
      _marks.set(grips: true);
      return _showMenu();
    }
    final same = wrote && _editor.collapsed && _editor.extent == p && !_menu;
    _by(() => widget.onTap(p, side));
    if (!_editor.writing) return;
    _marks.set(grips: true);
    _gripsLater();
    same ? _showMenu() : _hideMenu();
  }

  /// Solta o trecho selecionado.
  void clear() {
    _editor.moveTo(_editor.extent);
    _hideMenu();
  }

  /// A alça do cursor some sozinha.
  void _gripsLater() {
    _gripsOut?.cancel();
    _gripsOut = Timer(const Duration(seconds: 4), () {
      if (_editor.collapsed && !_dragging && !_menu) _marks.set(grips: false);
    });
  }

  /// O dedo no arrasto, a distância dele ao texto e o que fazer com o lugar.
  bool get dragging => _dragging;
  bool _dragging = false;
  Offset _finger = Offset.zero, _shift = Offset.zero, _began = Offset.zero;
  void Function(Pos at, TextAffinity affinity)? _onDrag;

  void _startDrag(
    Offset finger,
    Offset shift,
    void Function(Pos at, TextAffinity affinity) onDrag,
  ) {
    final p = widget.scroll.position;
    p.jumpTo(p.pixels);
    _finger = _began = finger;
    _shift = shift;
    _onDrag = onDrag;
    _editor.input.hold = true;
    _menuBack?.cancel();
    _marks.set(dragging: true);
    setState(() {
      _dragging = true;
      _menu = false;
    });
    _lastTick = Duration.zero;
    unawaited(_edge.start());
  }

  void _drag(Offset finger) {
    if (!_dragging) return;
    _finger = finger;
    _dragged();
  }

  void _dragged() {
    final hit = _at(_finger + _shift);
    if (hit == null) return;
    final before = (_editor.base, _editor.extent);
    _onDrag?.call(hit.$1, hit.$2);
    if (before != (_editor.base, _editor.extent)) {
      unawaited(HapticFeedback.selectionClick());
    }
    setState(() {});
  }

  void _endDrag() {
    if (!_dragging) return;
    _edge.stop();
    _onDrag = null;
    _marks.set(dragging: false);
    setState(() => _dragging = false);
    _editor.input.hold = false;
    _editor.collapsed ? _gripsLater() : _showMenu();
    widget.onScrolled();
  }

  Duration _lastTick = Duration.zero;

  /// Quanto a página já andou neste quadro e a lista ainda não: até ela se
  /// arrumar, os lugares medidos são os de antes.
  double _ahead = 0;

  /// Com o dedo perto da borda, a página anda: quanto mais perto, mais
  /// depressa. Só se ele foi para lá: segurar uma palavra no pé da tela não
  /// rola.
  void _edgeTick(Duration t) {
    final dt = (t - _lastTick).inMicroseconds / 1e6;
    _lastTick = t;
    if (dt <= 0 || dt > .1) return;
    const zone = 64.0;
    final y = _finger.dy + _shift.dy, went = _finger.dy - _began.dy;
    final up = topBarHeight + zone - y, down = y - (_m.size.height - zone);
    final push = up > 0 && went < -12
        ? -up / zone
        : down > 0 && went > 12
        ? down / zone
        : 0.0;
    if (push == 0) return;
    final p = widget.scroll.position;
    final to = (p.pixels + push.clamp(-1.6, 1.6) * 640 * dt).clamp(
      p.minScrollExtent,
      p.maxScrollExtent,
    );
    if (to == p.pixels) return;
    _ahead = to - p.pixels;
    p.jumpTo(to);
    WidgetsBinding.instance.addPostFrameCallback((_) => _ahead = 0);
    _dragged();
  }

  void _press(LongPressStartDetails d) {
    final hit = _at(d.localPosition, inside: !_editor.writing);
    if (hit == null) return;
    unawaited(HapticFeedback.mediumImpact());
    final (a, z) = _editor.wordAt(hit.$1);
    _by(() => _editor.select(a, z));
    _marks.set(grips: true);
    // Palavra por palavra, para os dois lados da primeira. Depois da última, o
    // dedo leva também o ponto que a fecha.
    _startDrag(d.localPosition, Offset.zero, (p, _) {
      final (from, to) = _editor.wordAt(p);
      p < a
          ? _editor.select(z, p < from ? p : from)
          : _editor.select(a, [z, to, p].reduce((x, y) => x < y ? y : x));
    });
  }

  int? _pointer;

  void _gripDown(PointerDownEvent e) {
    if (_pointer != null) return;
    final hit = _m.gripAt(e.localPosition);
    if (hit == null) return;
    _pointer = e.pointer;
    final (grip, r) = hit;
    // A outra ponta fica parada, e esta pode passar para o outro lado dela.
    final fixed = grip == Grip.start ? _editor.to : _editor.from;
    _startDrag(
      e.localPosition,
      r.center - e.localPosition,
      grip == Grip.caret
          ? (p, side) => _editor.moveTo(p, affinity: side)
          : (p, side) {
              if (p != fixed) _editor.select(fixed, p, affinity: side);
            },
    );
  }

  void _gripUp(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    _endDrag();
  }

  // -------------------------------------------------------------- o menu --

  void _showMenu() => setState(() => _menu = true);
  void _hideMenu() {
    _menuBack?.cancel();
    if (_menu) setState(() => _menu = false);
  }

  /// Some enquanto o dedo leva a página, e volta quando ela para. A página que
  /// se acerta sozinha não tira nada do lugar.
  bool _onScroll(ScrollNotification n) {
    if (_dragging || n is! ScrollUpdateNotification) return false;
    final gone = _menuBack?.isActive ?? false;
    if (!gone && !(_menu && n.dragDetails != null)) return false;
    _hideMenu();
    _menuBack = Timer(const Duration(milliseconds: 250), _showMenu);
    return false;
  }

  /// Copia o trecho; com [cut], também o tira.
  void copy({bool cut = false}) {
    if (_editor.collapsed) return;
    final text = _editor.copy(), reading = !_editor.writing;
    _hideMenu();
    if (cut && !(reading ? widget.onRemove() : _editor.removeSelected())) {
      return;
    }
    unawaited(Clipboard.setData(ClipboardData(text: text)));
    if (reading) clear();
  }

  Future<void> paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (!mounted || !_editor.writing || text == null || text.isEmpty) return;
    _editor.paste(text);
  }

  void _pick(VoidCallback select) {
    _by(select);
    _marks.set(grips: true);
    _showMenu();
  }

  Widget _toolbar(Size size) {
    final l10n = AppLocalizations.of(context);
    final a = _m.caretAt(_editor.from, TextAffinity.downstream);
    final z = _m.caretAt(_editor.to, TextAffinity.upstream);
    // Debaixo da barra de cima. Uma ponta fora da tela: o menu fica na borda
    // desse lado; as duas, no meio.
    final h = size.height - topBarHeight;
    var top = ((a?.top ?? 0) - topBarHeight).clamp(0.0, h);
    var bottom = ((z?.bottom ?? size.height) - topBarHeight).clamp(0.0, h);
    if (top < 60 && bottom > h - 90) top = bottom = h / 2;
    final one = a != null && z != null && (a.top - z.top).abs() < 2;
    final x = one ? (a.left + z.left) / 2 : size.width / 2;
    ContextMenuButtonItem item(
      VoidCallback onPressed, {
      ContextMenuButtonType type = ContextMenuButtonType.custom,
      String? label,
    }) => ContextMenuButtonItem(type: type, onPressed: onPressed, label: label);
    final some = !_editor.collapsed, writing = _editor.writing;
    final theme = Theme.of(context), colors = theme.colorScheme;
    return Theme(
      // A cor das barras que flutuam: a do Flutter é a da página, e no escuro o
      // menu some.
      data: theme.copyWith(
        colorScheme: colors.copyWith(surface: floatingColor(colors)),
      ),
      child: AdaptiveTextSelectionToolbar.buttonItems(
        anchors: TextSelectionToolbarAnchors(
          primaryAnchor: Offset(x, top - 6),
          secondaryAnchor: Offset(x, bottom + RenderPageMarks.radius * 2 + 6),
        ),
        buttonItems: [
          if (some) ...[
            if (widget.canWrite)
              item(
                () => copy(cut: true),
                type: ContextMenuButtonType.cut,
                label: l10n.selectionCut,
              ),
            item(
              copy,
              type: ContextMenuButtonType.copy,
              label: l10n.selectionCopy,
            ),
          ],
          if (some && !writing && widget.onComment != null)
            item(() {
              _hideMenu();
              widget.onComment!();
            }, label: l10n.commentDo),
          if (writing) item(paste, type: ContextMenuButtonType.paste),
          if (some && widget.canWrite && !writing) ...[
            item(() {
              _hideMenu();
              widget.onFormat();
            }, label: l10n.writeFormat),
            item(
              () {
                _hideMenu();
                if (widget.onRemove()) clear();
              },
              type: ContextMenuButtonType.delete,
              label: l10n.selectionDelete,
            ),
          ],
          if (!some)
            item(
              () => _pick(() {
                final (a, z) = _editor.wordAt(_editor.extent);
                _editor.select(a, z);
              }),
              label: l10n.selectWord,
            ),
          if (!_editor.allSelected)
            item(
              () => _pick(_editor.selectAll),
              type: ContextMenuButtonType.selectAll,
            ),
        ],
      ),
    );
  }

  Widget _lens(Size size) {
    const lens = Size(148, 52);
    final r = _m
        .caretAt(_editor.extent, _editor.affinity)
        ?.shift(Offset(0, -_ahead));
    if (r == null) return const SizedBox.shrink();
    // Perto do dedo e da letra: é ela que se quer ver.
    final x = (_finger.dx + _shift.dx).clamp(r.left - 36, r.left + 36);
    final left = (x - lens.width / 2).clamp(4.0, size.width - lens.width - 4);
    final top = (r.top - lens.height - 14).clamp(
      topBarHeight + 2,
      size.height - lens.height,
    );
    final center = Offset(left + lens.width / 2, top + lens.height / 2);
    return IgnorePointer(
      child: Padding(
        padding: EdgeInsets.only(left: left, top: top),
        child: Align(
          alignment: Alignment.topLeft,
          child: RawMagnifier(
            size: lens,
            magnificationScale: 1.3,
            focalPointOffset: Offset(x, r.center.dy) - center,
            decoration: MagnifierDecoration(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(26),
                side: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ),
            clipBehavior: Clip.hardEdge,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    PageMarks marks({Key? key, required bool wash}) => PageMarks(
      key: key,
      editor: _editor,
      state: _marks,
      repaint: _repaint,
      wash: wash,
      color: wash
          ? Color.alphaBlend(
              colors.primary.withValues(alpha: .26),
              colors.surface,
            )
          : colors.primary,
    );
    return LayoutBuilder(
      builder: (context, box) => Stack(
        fit: StackFit.expand,
        children: [
          marks(wash: true),
          Focus(
            focusNode: _focus,
            onKeyEvent: _key,
            child: RawGestureDetector(
              behavior: HitTestBehavior.translucent,
              excludeFromSemantics: true,
              gestures: {
                TapGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                      TapGestureRecognizer.new,
                      (r) => r.onTapUp = _tap,
                    ),
                LongPressGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      LongPressGestureRecognizer
                    >(
                      () => LongPressGestureRecognizer(
                        duration: const Duration(milliseconds: 400),
                      ),
                      (r) => r
                        ..onLongPressStart = _press
                        ..onLongPressMoveUpdate = ((d) =>
                            _drag(d.localPosition))
                        ..onLongPressEnd = ((_) => _endDrag())
                        ..onLongPressCancel = _endDrag,
                    ),
              },
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: widget.child,
              ),
            ),
          ),
          RawGestureDetector(
            behavior: HitTestBehavior.deferToChild,
            excludeFromSemantics: true,
            gestures: {
              // A alça é do dedo desde o primeiro toque: a lista não a disputa.
              EagerGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                    EagerGestureRecognizer.new,
                    (_) {},
                  ),
            },
            child: Listener(
              onPointerDown: _gripDown,
              onPointerMove: (e) {
                if (e.pointer == _pointer) _drag(e.localPosition);
              },
              onPointerUp: _gripUp,
              onPointerCancel: _gripUp,
              child: marks(key: _layer, wash: false),
            ),
          ),
          if (_dragging && _layer.currentContext != null)
            _lens(box.biggest)
          else if (_menu && _layer.currentContext != null)
            Positioned.fill(top: topBarHeight, child: _toolbar(box.biggest)),
        ],
      ),
    );
  }
}
