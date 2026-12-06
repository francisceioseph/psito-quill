// Os três botões de cor do texto: a fonte, o realce e o fundo do parágrafo
// (C9.6, D-106). A faixa e a barra do Clássico usam os mesmos.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../document/doc_colors.dart';
import '../../document/document_controller.dart';
import '../color_labels.dart';
import 'color_menu_button.dart';

/// O nome de uma cor para o leitor de tela; fora da lista, o hexadecimal.
String _currentName(
  AppLocalizations l10n,
  List<(DocColorName, int)> list,
  int? rgb,
  String none,
) => rgb == null
    ? none
    : list
              .where((c) => c.$2 == rgb)
              .map((c) => colorName(l10n, c.$1))
              .firstOrNull ??
          '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';

List<(String, int)> _named(
  AppLocalizations l10n,
  List<(DocColorName, int)> list,
) => [for (final (n, rgb) in list) (colorName(l10n, n), rgb)];

class FontColorButton extends StatelessWidget {
  const FontColorButton({super.key, required this.doc, required this.onRan});
  final DocumentController doc;
  final VoidCallback onRan;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final current = doc.fontColor;
    return ColorMenuButton(
      icon: Symbols.format_color_text_rounded,
      label: l10n.fieldFontColor,
      current: current,
      currentName: _currentName(
        l10n,
        fontColorChoices,
        current,
        l10n.colorAutomatic,
      ),
      noneLabel: l10n.colorAutomatic,
      choices: _named(l10n, fontColorChoices),
      onSelected: doc.canEdit ? doc.setFontColor : null,
      onClosed: onRan,
    );
  }
}

class HighlightButton extends StatelessWidget {
  const HighlightButton({super.key, required this.doc, required this.onRan});
  final DocumentController doc;
  final VoidCallback onRan;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final current = doc.highlightColor;
    return ColorMenuButton(
      icon: Symbols.ink_highlighter_rounded,
      label: l10n.fieldHighlight,
      current: current,
      currentName: _currentName(
        l10n,
        highlightChoices,
        current,
        l10n.highlightNone,
      ),
      noneLabel: l10n.highlightNone,
      choices: _named(l10n, highlightChoices),
      onSelected: doc.canEdit ? doc.setHighlight : null,
      onClosed: onRan,
    );
  }
}

/// O fundo do parágrafo (D-091): o motor não diz a cor atual.
class ParagraphBackgroundButton extends StatelessWidget {
  const ParagraphBackgroundButton({
    super.key,
    required this.doc,
    required this.onRan,
  });
  final DocumentController doc;
  final VoidCallback onRan;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ColorMenuButton(
      icon: Symbols.format_color_fill_rounded,
      label: l10n.paragraphBackground,
      current: null,
      currentName: '',
      knowsCurrent: false,
      noneLabel: l10n.paragraphBackgroundNone,
      choices: _named(l10n, highlightChoices),
      onSelected: doc.canEdit ? doc.setParagraphBackground : null,
      onClosed: onRan,
    );
  }
}
