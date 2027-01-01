import 'package:flutter/material.dart';

import '../organisms/busy_scope.dart';
import '../tokens/tokens.dart';

/// A moldura do editor (Fase 2B): em cima, a faixa (ou os menus e as barras
/// do tema 97); um aviso, opcional; no meio, o
/// trilho e o painel da esquerda, a página (com a régua, na Etapa 4) e o
/// painel Formatar à direita, com o trilho das seções dele na ponta (Etapa
/// 7, D-062); embaixo, a barra de status.
class EditorTemplate extends StatelessWidget {
  const EditorTemplate({
    super.key,
    required this.top,
    required this.body,
    this.overlay = _bare,
    this.statusBar,
    this.banner,
    this.rail,
    this.leftPanel,
    this.ruler,
    this.sidePanel,
    this.rightRail,
    this.busy = false,
    this.quiet = false,
  });

  /// O motor abre ou salva: a área de edição fica sob o véu (D-066).
  final bool busy;

  /// Um trabalho que a pessoa não pediu: sem o véu (D-145).
  final bool quiet;

  final Widget top, body;

  /// Põe os avisos por cima do meio, sem mudar o lugar de nada (D-168).
  final Widget Function(Widget middle) overlay;
  static Widget _bare(Widget middle) => middle;

  /// null: escondida (Exibir › Barra de status).
  final Widget? statusBar;
  final Widget? banner, rail, leftPanel, ruler, sidePanel, rightRail;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final c = t.colors;
    final modern = t.component == ComponentStyle.modern;
    // A página fica sobre o tom de trás, num cartão de cantos redondos no
    // desenho moderno; os painéis, sobre a superfície da janela.
    final page = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?ruler,
        Expanded(child: body),
      ],
    );
    return ColoredBox(
      color: c.surface,
      child: Column(
        children: [
          Expanded(
            child: BusyScope(
              busy: busy,
              quiet: quiet,
              child: Column(
                children: [
                  top,
                  ?banner,
                  Expanded(
                    child: overlay(
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ?rail,
                          ?leftPanel,
                          Expanded(
                            child: modern
                                ? Padding(
                                    padding: EdgeInsets.only(
                                      top: t.space.sm,
                                      left: rail == null && leftPanel == null
                                          ? t.space.sm
                                          : 0,
                                      right:
                                          sidePanel == null && rightRail == null
                                          ? t.space.sm
                                          : 0,
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.vertical(
                                        top: Radius.circular(t.radius.panel),
                                      ),
                                      child: ColoredBox(
                                        color: c.backdrop,
                                        child: page,
                                      ),
                                    ),
                                  )
                                : page,
                          ),
                          ?sidePanel,
                          ?rightRail,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          ?statusBar,
        ],
      ),
    );
  }
}
