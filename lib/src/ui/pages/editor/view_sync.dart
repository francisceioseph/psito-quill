import 'package:flutter/widgets.dart';

import '../../../document/document_controller.dart';
import '../../../settings/settings.dart';
import '../../organisms/document_view.dart';
import '../../organisms/ruler.dart' show pageGapTwips;
import '../../templates/ui_zoom.dart';
import 'flow_scope.dart';

/// O que o documento recebe das preferências e da vista, fora do `build`: a
/// disposição das páginas, o zoom ao abrir, o leitor de tela e os sons da
/// máquina de escrever. Guarda só o que já guardava (o que foi aplicado).
class ViewSync {
  ViewSync({
    required this.doc,
    required this.settings,
    required this.viewport,
    required this.scope,
  });

  final DocumentController doc;
  final Settings settings;
  final ValueNotifier<DocViewport?> viewport;
  final FlowScope scope;

  /// Aplica a disposição das páginas (D-047). Em "Várias", as colunas saem
  /// do zoom e da largura da área; o motor só recebe quando o número muda.
  void applyLayout() {
    if (!doc.isOpen) return;
    _applyOpenZoom();
    switch (settings.pageLayout) {
      case 'livro':
        doc.setViewLayout(columns: 2, book: true);
      case 'varias':
        final v = viewport.value;
        if (v == null) return;
        // A largura de uma página: a da régua do motor, ou a A4.
        final pageTwips = (doc.ruler?.pageWidth ?? 21000) * 1440 / 2540;
        final per = (pageTwips + pageGapTwips) * v.pxPerTwip;
        final columns = per <= 0
            ? 1
            : ((v.viewSize.width - 48) / per).floor().clamp(1, 12);
        doc.setViewLayout(columns: columns);
      default:
        doc.setViewLayout(columns: 1);
    }
  }

  /// O documento no leitor de tela (D-067): com a preferência, ou com um
  /// leitor de tela ativo (o `accessibleNavigation` do sistema).
  void syncAccessibility() {
    final on =
        settings.screenReaderDoc ||
        (scope.mounted() && MediaQuery.accessibleNavigationOf(scope.context()));
    if (on == doc.accessibility) return;
    // Fora do build: o controlador avisa os ouvintes.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scope.mounted()) doc.setAccessibility(on);
    });
  }

  /// O zoom ao abrir (Acessibilidade, D-067): uma vez por aba, quando a área
  /// do documento já tem tamanho.
  final _zoomed = Expando<bool>('zoom ao abrir');
  void _applyOpenZoom() {
    final tab = doc.currentTab;
    if (!doc.isOpen ||
        tab == null ||
        _zoomed[tab] == true ||
        viewport.value == null) {
      return;
    }
    _zoomed[tab] = true;
    switch (settings.zoomOnOpen) {
      case 'largura':
        zoomToFit(page: false);
      case 'pagina':
        zoomToFit(page: true);
    }
  }

  void zoomToFit({required bool page}) {
    final v = viewport.value;
    if (v == null || doc.documentSize.isEmpty) return;
    final h = switch (doc.pageSizeMm100) {
      (_, final h) => h * 1440 / 2540 + pageGapTwips,
      null => 0.0,
    };
    // O ajuste é medido nos pixels da vista; o zoom da página é na tela (D-070).
    final fit = fitZoom(
      v.viewSize,
      rowTwips: doc.documentSize.width,
      pageHeightTwips: h,
      whole: page,
    );
    doc.setZoom(fit * UiZoom.of(scope.context()));
  }

  /// O que o motor tem dos sons da máquina de escrever (D-095): ligado e o
  /// volume. null: nunca ligado (nada a desligar).
  (bool, double)? _soundApplied;

  /// Os sons só ficam ligados no plugin (com os sons na memória) no zen com
  /// a máquina de escrever e a preferência; fora disso, desliga e solta.
  void syncTypewriterSound() {
    final s = settings;
    final on = s.zen && s.zenTypewriter && s.typewriterSound;
    final want = (on, s.typewriterVolume);
    if (want == _soundApplied || (_soundApplied == null && !on)) return;
    _soundApplied = want;
    doc.kit.setTypewriterSound(enabled: on, volume: s.typewriterVolume);
  }

  /// Ao sair: solta os sons, se estavam ligados.
  void releaseSound() {
    if (_soundApplied?.$1 ?? false) {
      doc.kit.setTypewriterSound(enabled: false, volume: 0);
    }
  }
}
