// Selecionar vários parágrafos (D-144): segurar o dedo no texto e arrastar as
// alças, como em todo app. As alças, a lupa e a rolagem na borda são do
// Flutter; aqui a seleção vira parágrafos do modelo, para copiar com as
// quebras, recortar e apagar.
import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../l10n/gen/app_localizations.dart';
import '../theme.dart';
import 'page_bars.dart' show topBarHeight;
import 'page_editor.dart';

/// Do ponto [from] do parágrafo [first] ao ponto [to] do [last], no texto que
/// cada um mostra.
typedef PageRange = ({int first, int from, int last, int to});

/// O menu do texto, com a cor das barras que flutuam: a do Flutter é a da
/// página, e no escuro ele some.
Widget textMenu(
  BuildContext context,
  TextSelectionToolbarAnchors anchors,
  List<ContextMenuButtonItem> items,
) {
  final theme = Theme.of(context);
  return Theme(
    data: theme.copyWith(
      colorScheme: theme.colorScheme.copyWith(
        surface: floatingColor(theme.colorScheme),
      ),
    ),
    child: AdaptiveTextSelectionToolbar.buttonItems(
      anchors: anchors,
      buttonItems: items,
    ),
  );
}

class PageSelection extends StatelessWidget {
  const PageSelection({
    super.key,
    required this.controller,
    required this.canWrite,
    required this.onStart,
    required this.onEnd,
    required this.onRemove,
    required this.onFormat,
    required this.child,
  });
  final SelectionController controller;
  final bool canWrite;

  /// Algo se selecionou.
  final VoidCallback onStart;

  /// Nada mais está selecionado.
  final VoidCallback onEnd;

  /// Tirar o trecho do texto; false se não se pode.
  final bool Function(PageRange range) onRemove;

  /// Mudar o estilo e as marcas do trecho.
  final void Function(PageRange range) onFormat;
  final Widget child;

  @override
  Widget build(BuildContext context) => SelectionArea(
    key: controller._area,
    onSelectionChanged: (s) {
      s == null ? onEnd() : onStart();
    },
    contextMenuBuilder: (context, region) {
      void act({required bool copy, required bool remove}) {
        final range = controller.range, text = controller.text;
        region.hideToolbar();
        if (range == null) return;
        if (remove && !onRemove(range)) return;
        if (copy) Clipboard.setData(ClipboardData(text: text));
        region.clearSelection();
      }

      final l10n = AppLocalizations.of(context);
      return textMenu(context, controller._anchors(region), [
        if (canWrite)
          ContextMenuButtonItem(
            type: ContextMenuButtonType.cut,
            label: l10n.selectionCut,
            onPressed: () => act(copy: true, remove: true),
          ),
        ContextMenuButtonItem(
          type: ContextMenuButtonType.copy,
          label: l10n.selectionCopy,
          onPressed: () => act(copy: true, remove: false),
        ),
        if (canWrite)
          ContextMenuButtonItem(
            label: l10n.writeFormat,
            onPressed: () {
              final range = controller.range;
              region
                ..hideToolbar()
                ..clearSelection();
              if (range != null) onFormat(range);
            },
          ),
        if (canWrite)
          ContextMenuButtonItem(
            type: ContextMenuButtonType.delete,
            label: l10n.selectionDelete,
            onPressed: () => act(copy: false, remove: true),
          ),
      ]);
    },
    child: SelectionContainer(delegate: controller._delegate, child: child),
  );
}

/// O que está selecionado na página de [_editor]. [_leadOf] diz quantas letras
/// o recuo da primeira linha põe antes do texto.
class SelectionController {
  SelectionController(this._editor, this._leadOf) {
    _delegate = _Delegate(() => text, _onDrag);
  }
  final PageEditor _editor;
  final int Function(PageItem item) _leadOf;
  final _area = GlobalKey<SelectionAreaState>();
  late final _Delegate _delegate;

  /// A rolagem da página, e o que fazer quando a da borda para.
  ScrollController? scroll;
  VoidCallback? onScrolled;

  void dispose() {
    _endDrag();
    _delegate.dispose();
  }

  // ---------------------------------------------------- a rolagem na borda --

  // A do Flutter só começa com o dedo fora da página, e no telefone a página é
  // a tela toda.
  static const _edge = 72.0, _speed = 9.0;

  /// O último ponto do arrasto, e onde ele começou.
  SelectionEdgeUpdateEvent? _drag;
  double? _dragFrom;
  Timer? _rolling;
  bool _again = false;

  /// Rolando com o dedo na borda.
  bool get rolling => _rolling != null;

  void _onDrag(SelectionEdgeUpdateEvent e) {
    if (_again) return;
    if (_dragFrom == null) {
      _dragFrom = e.globalPosition.dy;
      // O menu de antes não fica no meio do novo arrasto.
      _area.currentState?.selectableRegion.hideToolbar(false);
      GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    }
    _drag = e;
    if (_step() != 0) {
      _rolling ??= Timer.periodic(const Duration(milliseconds: 16), (_) {
        _roll();
      });
    }
  }

  void _onPointer(PointerEvent e) {
    if (e is PointerUpEvent || e is PointerCancelEvent) _endDrag();
  }

  void _endDrag() {
    if (_dragFrom != null) {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    }
    _dragFrom = null;
    _drag = null;
    _stop();
  }

  void _stop() {
    if (_rolling == null) return;
    _rolling!.cancel();
    _rolling = null;
    onScrolled?.call();
  }

  /// Quanto rolar agora: mais perto da borda, mais depressa. Só se o dedo foi
  /// para lá: segurar uma palavra no pé da tela não rola.
  double _step() {
    final box = _area.currentContext?.findRenderObject(), at = _drag;
    final from = _dragFrom;
    if (box is! RenderBox || at == null || from == null) return 0;
    final y = box.globalToLocal(at.globalPosition).dy;
    final moved = at.globalPosition.dy - from;
    final up = topBarHeight + _edge - y, down = y - (box.size.height - _edge);
    if (down > 0 && moved > 16) return _speed * min(1.5, 0.3 + down / _edge);
    if (up > 0 && moved < -16) return -_speed * min(1.5, 0.3 + up / _edge);
    return 0;
  }

  void _roll() {
    final p = scroll?.position, step = _step(), at = _drag;
    if (p == null || at == null || step == 0) return _stop();
    final to = (p.pixels + step).clamp(p.minScrollExtent, p.maxScrollExtent);
    if (to == p.pixels) return _stop();
    p.jumpTo(to);
    // O dedo parado agora está sobre outro texto.
    _again = true;
    _delegate.dispatchSelectionEvent(at);
    _again = false;
  }

  bool get isActive => range != null;

  void clear() => _area.currentState?.selectableRegion.clearSelection();

  /// Só o primeiro e o último dizem onde a seleção para: os do meio vão
  /// inteiros, mesmo longe da tela.
  PageRange? get range {
    int? first, last;
    var from = 0, to = 0;
    for (final (i, x) in _editor.items.indexed) {
      if (!x.selection.registered) continue;
      final r = x.selection.selection.range;
      if (r == null || r.startOffset == r.endOffset) continue;
      final lead = _leadOf(x), length = x.plain.length;
      int at(int o) => (o - lead).clamp(0, length);
      if (first == null) {
        first = i;
        from = at(min(r.startOffset, r.endOffset));
      }
      last = i;
      to = at(max(r.startOffset, r.endOffset));
    }
    return first == null
        ? null
        : (first: first, from: from, last: last!, to: to);
  }

  /// O texto selecionado, um parágrafo por linha.
  String get text {
    final r = range;
    if (r == null) return '';
    return [
      for (var i = r.first; i <= r.last; i++)
        if (_editor.items[i].plain case final t when t.isNotEmpty)
          t.substring(i == r.first ? r.from : 0, i == r.last ? r.to : t.length),
    ].join('\n');
  }

  /// Onde o menu aparece. O começo ou o fim de um trecho longo pode estar fora
  /// da tela, e aí o Flutter não tem um ponto: fica no meio dela.
  TextSelectionToolbarAnchors _anchors(SelectableRegionState region) {
    final now = _delegate.value;
    if (now.startSelectionPoint != null && now.endSelectionPoint != null) {
      return region.contextMenuAnchors;
    }
    final box = region.context.findRenderObject()! as RenderBox;
    return TextSelectionToolbarAnchors(
      primaryAnchor: box.localToGlobal(box.size.center(Offset.zero)),
    );
  }

  /// Seleciona o parágrafo [item], que está em [at], com as alças: a escrita
  /// passa para a seleção da página. false se ele ainda não se registrou nela,
  /// o que leva uns quadros depois de o campo fechar.
  bool selectAt(PageItem item, Offset at) {
    final region = _area.currentState?.selectableRegion;
    if (region == null) return false;
    // O Flutter só mostra as alças de fora por "selecionar tudo": o nosso
    // delegado troca o tudo pelo parágrafo.
    _delegate.only = at;
    region.selectAll(SelectionChangedCause.toolbar);
    _delegate.only = null;
    final got = range;
    if (got != null && _editor.items[got.first] == item) return true;
    region
      ..hideToolbar()
      ..clearSelection();
    return false;
  }
}

class _Delegate extends StaticSelectionContainerDelegate {
  _Delegate(this._text, this._onDrag);
  final String Function() _text;
  final void Function(SelectionEdgeUpdateEvent e) _onDrag;
  Offset? only;

  /// O do Flutter cola os parágrafos sem a quebra.
  @override
  SelectedContent? getSelectedContent() {
    final text = _text();
    return text.isEmpty ? null : SelectedContent(plainText: text);
  }

  @override
  SelectionResult handleSelectionEdgeUpdate(SelectionEdgeUpdateEvent event) {
    final result = super.handleSelectionEdgeUpdate(event);
    _onDrag(event);
    return result;
  }

  /// Tudo seria só o que está montado perto da tela: não se oferece.
  @override
  SelectionResult handleSelectAll(SelectAllSelectionEvent event) {
    final at = only;
    return at == null
        ? SelectionResult.none
        : handleSelectParagraph(
            SelectParagraphSelectionEvent(globalPosition: at),
          );
  }
}
