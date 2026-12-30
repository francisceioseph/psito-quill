// O trilho de navegação, à esquerda (Fase 2B, Etapa 2): os painéis que se
// abrem ao lado da página (o fichário e as Notas do livro, Estrutura,
// Localizar, Estilos). O Assistente entra quando existir.
//
// Cada item é um bloco de 76 px com o ícone e o nome embaixo (até duas
// linhas, sem cortar "Comentários"). O aberto fica com o bloco inteiro tonal
// e o ícone preenchido; o realce do mouse e do foco também vão no bloco
// todo. Clicar no aberto fecha o painel.
//
// No Clássico 97 ele é a doca (D-160): uma tira estreita só de ícones, como
// uma barra de ferramentas do 97 em pé. O nome fica na dica.
import 'package:flutter/material.dart';

import '../atoms/w_button.dart';
import '../tokens/tokens.dart';

class NavRailItem<T> {
  const NavRailItem(
    this.value,
    this.icon,
    this.label, {
    this.tooltip,
    this.startsGroup = false,
  });
  final T value;
  final IconData icon;
  final String label;

  /// A dica com o atalho ("Estrutura (Ctrl+F2)"); null: o nome.
  final String? tooltip;

  /// Começa um grupo: a doca do Clássico põe um risco antes. O trilho do
  /// moderno, com o respiro dos blocos, não separa.
  final bool startsGroup;
}

class NavRail<T> extends StatelessWidget {
  const NavRail({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
    required this.label,
    this.onRight = false,
  });

  final List<NavRailItem<T>> items;

  /// O painel aberto; null: nenhum.
  final T? selected;

  /// Escolher o aberto manda null (fecha).
  final ValueChanged<T?> onSelected;

  /// O nome do trilho para o leitor de tela ("Painéis").
  final String label;

  /// A largura do trilho; o bloco de cada item tem 4 px de folga de cada lado.
  /// O nome tem 72 px: "Comentários", o maior, mede uns 68 na Noto Sans de
  /// 11 px.
  static const width = 84.0;

  /// A largura da doca do Clássico: o botão de 28 px, a folga e o risco.
  static const dockWidth = 35.0;

  static double widthOf(ComponentStyle style) =>
      style == ComponentStyle.bevel ? dockWidth : width;

  /// À direita da página: a doca põe o risco do lado de dentro.
  final bool onRight;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    if (t.component == ComponentStyle.bevel) return _dock(t);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: label,
      child: SizedBox(
        width: width,
        // Numa janela baixa (ou com a interface ampliada), o trilho rola.
        child: SingleChildScrollView(
          child: Column(
            children: [
              SizedBox(height: t.space.sm),
              for (final item in items) ...[
                _RailButton<T>(
                  item: item,
                  selected: item.value == selected,
                  onPressed: () =>
                      onSelected(item.value == selected ? null : item.value),
                ),
                SizedBox(height: t.space.xs),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _dock(QuillTokens t) {
    final line = BorderSide(color: t.colors.bevelDark);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: label,
      child: Container(
        width: dockWidth,
        decoration: BoxDecoration(
          border: onRight ? Border(left: line) : Border(right: line),
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(vertical: t.space.sm),
          child: Column(
            spacing: t.space.xs,
            children: [
              for (final (i, item) in items.indexed) ...[
                if (item.startsGroup && i > 0)
                  Container(
                    width: t.density.icon,
                    height: 1,
                    margin: EdgeInsets.symmetric(vertical: t.space.xs),
                    color: t.colors.bevelDark,
                  ),
                WToggle(
                  icon: item.icon,
                  label: item.label,
                  tooltip: item.tooltip,
                  value: item.value == selected,
                  onPressed: () =>
                      onSelected(item.value == selected ? null : item.value),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RailButton<T> extends StatefulWidget {
  const _RailButton({
    required this.item,
    required this.selected,
    required this.onPressed,
  });
  final NavRailItem<T> item;
  final bool selected;
  final VoidCallback onPressed;

  @override
  State<_RailButton<T>> createState() => _RailButtonState<T>();
}

class _RailButtonState<T> extends State<_RailButton<T>> {
  bool _hover = false, _focused = false;

  double get size => NavRail.width - 8;

  bool get _single => !widget.item.label.trim().contains(' ');
  Widget _oneWord(Text label) =>
      _single ? FittedBox(fit: BoxFit.scaleDown, child: label) : label;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final c = t.colors;
    final isSelected = widget.selected;
    final foregroundColor = isSelected
        ? c.onSecondaryContainer
        : c.onSurfaceVariant;
    final icon = Icon(
      widget.item.icon,
      size: t.density.icon,
      color: foregroundColor,
      fill: isSelected ? 1 : 0,
      weight: isSelected ? 500 : 400,
    );

    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      label: widget.item.label,
      child: Tooltip(
        message: widget.item.tooltip ?? widget.item.label,
        waitDuration: const Duration(milliseconds: 600),
        child: FocusableActionDetector(
          mouseCursor: SystemMouseCursors.click,
          onShowHoverHighlight: (v) => setState(() => _hover = v),
          onShowFocusHighlight: (v) => setState(() => _focused = v),
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onPressed();
                return null;
              },
            ),
          },
          child: GestureDetector(
            onTap: widget.onPressed,
            child: ExcludeSemantics(
              child: AnimatedContainer(
                duration: t.motion.fast,
                width: size,
                height: size,
                padding: EdgeInsets.symmetric(
                  horizontal: 2,
                  vertical: t.space.sm,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? c.secondaryContainer
                      : _hover
                      ? c.surfaceHigh
                      : null,
                  borderRadius: BorderRadius.circular(t.radius.control),
                  border: _focused
                      ? Border.all(color: c.focusRing, width: 2)
                      : null,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    icon,
                    SizedBox(height: t.space.sm),
                    // Uma palavra só nunca quebra ("Comentário/s"): se a
                    // fonte for larga, ela encolhe um pouco.
                    _oneWord(
                      Text(
                        widget.item.label,
                        maxLines: _single ? 1 : 2,
                        softWrap: !_single,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: t.font.bodySmall.copyWith(
                          color: foregroundColor,
                          height: 1.15,
                          fontWeight: FontWeight.w500,
                          fontFamily: t.font.family,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
