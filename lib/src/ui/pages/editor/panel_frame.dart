import 'package:flutter/widgets.dart';

import '../../../../l10n/gen/app_localizations.dart';
import '../../molecules/resizable_side.dart';
import '../../organisms/nav_rail.dart';
import '../../../book/book.dart';
import '../../panel_widths.dart';
import '../../tokens/tokens.dart';
import 'slots_env.dart';

/// A moldura dos painéis (D-104): quem está aberto, os trilhos e as larguras.
///
/// Não entra nas chaves do memo: o painel é o mesmo widget, e quem muda é a
/// moldura. Uma instância vale por quadro.
class PanelFrame {
  PanelFrame._({
    required this.classic,
    required this.hasRail,
    required this.hasRightRail,
    required this.leftId,
    required this.rightId,
    required this.leftWidth,
    required this.rightWidth,
    required this.window,
    required this.rails,
  });

  factory PanelFrame.of(BuildContext context, SlotsEnv env) {
    final style = QuillTokens.of(context).component;
    final doc = env.doc;
    final fileOpen = env.panels.fileOpen;
    final hasRail = !(fileOpen || !(doc.isOpen || env.books.isOpen));
    // Na cortiça e no Roteiro não há texto para formatar (D-119).
    final overview = env.actions.corkboardOpen || env.plan.roteiroOpen;
    final hasRightRail = !(fileOpen || overview || !doc.isOpen);
    // No Clássico, os trilhos são as docas de ícones (D-160).
    final rail = NavRail.widthOf(style);
    final rails = (hasRail ? rail : 0.0) + (hasRightRail ? rail : 0.0);
    final window = MediaQuery.sizeOf(context).width;
    final leftId = fileOpen
        ? null
        : env.panels.leftPanelId(docOpen: doc.isOpen);
    // A Ficha (D-114) com uma nota na tela; as Batidas (D-112) no lugar do
    // Formatar enquanto abertas.
    final note = env.books.docAt(doc.path)?.kind == BookDocKind.note;
    final rightId = !doc.isOpen || fileOpen
        ? null
        : note && !env.panels.sheetHidden && !overview
        ? PanelId.ficha
        : env.panels.beats
        ? PanelId.batidas
        : env.settings.inspector && !overview
        ? PanelId.formatar
        : null;
    // O da esquerda primeiro, guardando o mínimo para o da direita; o da
    // direita fica com o que sobrar.
    final leftWidth = leftId == null
        ? 0.0
        : fitPanelWidth(
            env.settings.panelWidth(leftId),
            window: window,
            others: rails + (rightId == null ? 0 : panelMin),
          );
    final rightWidth = rightId == null
        ? 0.0
        : fitPanelWidth(
            env.settings.panelWidth(rightId),
            window: window,
            others: rails + leftWidth,
          );
    return PanelFrame._(
      classic: style == ComponentStyle.bevel,
      hasRail: hasRail,
      hasRightRail: hasRightRail,
      leftId: leftId,
      rightId: rightId,
      leftWidth: leftWidth,
      rightWidth: rightWidth,
      window: window,
      rails: rails,
    );
  }

  final bool classic;
  final bool hasRail;
  final bool hasRightRail;
  final PanelId? leftId;
  final PanelId? rightId;
  final double leftWidth;
  final double rightWidth;
  final double window;
  final double rails;

  /// O painel dentro da alça que o redimensiona; sem painel ou sem id, ele
  /// mesmo.
  Widget? sized(
    SlotsEnv env,
    AppLocalizations l10n,
    PanelId? id,
    Widget? panel,
  ) {
    if (id == null || panel == null) return panel;
    final onRight = id == rightId;
    return ResizableSide(
      key: ValueKey(id),
      panel: id,
      name: _panelName(l10n, id),
      width: onRight ? rightWidth : leftWidth,
      window: window,
      others: rails + (onRight ? leftWidth : rightWidth),
      onRight: onRight,
      onCommit: (w) => env.settings.setPanelWidth(id, w),
      child: panel,
    );
  }
}

String _panelName(AppLocalizations l10n, PanelId id) => switch (id) {
  PanelId.fichario => l10n.railBinder,
  PanelId.notas => l10n.railNotes,
  PanelId.estrutura => l10n.outlineTitle,
  PanelId.localizar => l10n.railFind,
  PanelId.estilos => l10n.ribbonStyles,
  PanelId.comentarios => l10n.railComments,
  PanelId.alteracoes => l10n.railChanges,
  PanelId.formatar => l10n.inspectorTitle,
  PanelId.batidas => l10n.beatsTitle,
  PanelId.ficha => l10n.noteSheetTitle,
};
