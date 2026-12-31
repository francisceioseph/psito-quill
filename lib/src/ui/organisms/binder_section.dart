// A sanfona do fichário (D-116): o Manuscrito, os Rascunhos, a Referência,
// as Notas e as Versões antigas são seções iguais, como as do painel do
// VS Code. Cada uma tem um cabeçalho que abre e fecha, com as ações dela
// encostadas na direita (só com o mouse ou o foco).
//
// A grade é uma só, nos dois temas: a coluna da seta ([binderGutter]), o
// ícone e o texto. O ícone de um item fica embaixo do nome da seção.
import 'dart:math' as math;

import 'package:flutter/material.dart' show Tooltip;
import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../atoms/w_label.dart';
import '../molecules/w_list_row.dart';
import '../tokens/tokens.dart';

/// A coluna da seta (de uma seção, de um capítulo com cenas).
const double binderGutter = 18;

/// O recuo à esquerda de um item de primeiro nível: a margem. A coluna da
/// seta (a da seção) fica vazia, e o ícone cai embaixo do nome da seção.
double binderItemInset(QuillTokens t) => t.space.sm;

/// A altura de cada linha, a da árvore dos capítulos: o controle e o
/// respiro embaixo. As linhas das seções têm essa altura fixa, para a
/// sanfona saber quanto cada uma pede sem medir.
double binderRowExtent(QuillTokens t) => t.density.control + t.space.xs;

/// A altura de um cabeçalho: uma linha de controle.
double binderHeaderExtent(QuillTokens t) => t.density.control;

/// A altura de cada seção aberta de baixo, com o manuscrito aberto: cada uma
/// pede [needs] e o total não passa de [budget]. As que pedem pouco levam
/// tudo; o que sobra se divide igual entre as outras (o enchimento por
/// níveis). Nenhuma fica com menos de [least] (se pedir tanto): uma seção
/// aberta mostra ao menos umas linhas, e o que não couber rola (D-119).
/// Pura, para o teste.
List<double> binderSectionHeights(
  List<double> needs,
  double budget, {
  double least = 0,
}) {
  final out = List<double>.filled(needs.length, 0);
  final left = [for (var i = 0; i < needs.length; i++) i]
    ..sort((a, b) => needs[a].compareTo(needs[b]));
  var rest = budget < 0 ? 0.0 : budget;
  for (var k = 0; k < left.length; k++) {
    final share = rest / (left.length - k);
    final i = left[k];
    out[i] = needs[i] < share ? needs[i] : share;
    rest -= out[i];
  }
  return [
    for (var i = 0; i < out.length; i++)
      math.max(out[i], math.min(needs[i], least)),
  ];
}

/// Os ids das seções, gravados no `Settings.binderClosed`.
abstract final class BinderSectionIds {
  static const manuscript = 'manuscrito';
  static const drafts = 'rascunhos';
  static const reference = 'referencia';
  static const notes = 'notas';
  static const oldVersions = 'versoes';

  /// O status, o rótulo e a sinopse do escolhido, no pé do painel (D-167).
  static const details = 'detalhes';

  /// Fechadas de saída, como a Estrutura e a Linha do tempo do VS Code: numa
  /// tela de 768 px, o espaço é dos capítulos (D-119).
  static const closedAtFirst = {drafts, reference, notes, oldVersions};
}

/// Uma seção da sanfona: o que o cabeçalho diz e o que vem embaixo.
class BinderSection {
  const BinderSection({
    required this.id,
    required this.title,
    required this.body,
    required this.rows,
    this.hint,
    this.count = 0,
    this.actions = const [],
  });

  final String id, title;

  /// Quantos documentos ela tem, ao lado do nome: fechada, ela ainda diz.
  final int count;

  /// O apoio ao lado do nome ("fora do livro").
  final String? hint;

  /// Os botões da seção, fora do clique que abre e fecha.
  final List<Widget> actions;

  /// O conteúdo, que cabe numa altura pequena e rola dentro dela.
  final Widget body;

  /// Quantas linhas ([binderRowExtent]) o [body] tem.
  final int rows;
}

/// O cabeçalho de uma seção, como o do VS Code: a seta, o nome em negrito
/// e uma linha fina em cima. As ações só aparecem com o mouse em cima ou o
/// foco dentro (elas seguem na árvore, e o teclado as alcança).
class BinderSectionHeader extends StatefulWidget {
  const BinderSectionHeader({
    super.key,
    required this.title,
    required this.open,
    required this.onToggle,
    this.hint,
    this.count = 0,
    this.actions = const [],
    this.first = false,
  });

  final String title;
  final int count;

  /// O apoio ("fora do livro"): a dica do nome e parte do nome para o
  /// leitor de tela.
  final String? hint;
  final bool open;
  final VoidCallback onToggle;
  final List<Widget> actions;

  /// A primeira seção não leva a linha em cima.
  final bool first;

  @override
  State<BinderSectionHeader> createState() => _BinderSectionHeaderState();
}

class _BinderSectionHeaderState extends State<BinderSectionHeader> {
  bool _hover = false, _focusIn = false;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final c = t.colors;
    final bevel = t.component == ComponentStyle.bevel;
    final hint = widget.hint;
    Widget name = WLabel(
      bevel ? widget.title : widget.title.toUpperCase(),
      role: WLabelRole.group,
      maxLines: 1,
    );
    if (hint != null) name = Tooltip(message: hint, child: name);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (v) => setState(() => _focusIn = v),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: Container(
          height: binderHeaderExtent(t),
          decoration: BoxDecoration(
            border: widget.first
                ? null
                : Border(top: BorderSide(color: c.outlineVariant)),
          ),
          child: Row(
            children: [
              Expanded(
                child: WListRow(
                  semanticLabel: [
                    widget.title,
                    if (widget.count > 0) '${widget.count}',
                    ?hint,
                  ].join(', '),
                  expanded: widget.open,
                  header: true,
                  onPressed: widget.onToggle,
                  padding: EdgeInsets.symmetric(horizontal: t.space.sm),
                  child: Row(
                    children: [
                      SizedBox(
                        width: binderGutter,
                        child: Icon(
                          widget.open
                              ? Symbols.expand_more_rounded
                              : Symbols.chevron_right_rounded,
                          size: 18,
                          color: c.onSurfaceVariant,
                        ),
                      ),
                      Flexible(child: name),
                      if (widget.count > 0) ...[
                        SizedBox(width: t.space.sm),
                        WLabel('${widget.count}', role: WLabelRole.meta),
                      ],
                    ],
                  ),
                ),
              ),
              // Escondidas, as ações seguem na árvore: o teclado e o leitor
              // de tela as alcançam (o Opacity em 0 as tiraria da semântica).
              Visibility(
                key: const ValueKey('binder-actions'),
                visible: _hover || _focusIn,
                maintainState: true,
                maintainAnimation: true,
                maintainSize: true,
                maintainSemantics: true,
                maintainInteractivity: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: widget.actions,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
