// A fonte e o tamanho do texto do cursor (C9.6, D-106). Moram aqui porque a
// faixa e a barra do Clássico mostram os mesmos campos: o que um faz, o outro
// também faz. A altura vem dos tokens; a largura, de quem monta.
import 'package:flutter/material.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../document/document_controller.dart';
import '../atoms/w_dropdown.dart';
import 'font_picker.dart';

/// Os tamanhos de fonte da lista, como no Word.
const fontSizes = [
  8.0,
  9,
  10,
  10.5,
  11,
  12,
  14,
  16,
  18,
  20,
  22,
  24,
  28,
  32,
  36,
  48,
  72,
];

String formatPoints(double v, String locale) {
  final s = v == v.roundToDouble() ? v.toInt().toString() : v.toString();
  return locale.startsWith('pt') ? s.replaceAll('.', ',') : s;
}

/// A fonte, com a lista que mostra cada nome na própria fonte (D-045).
class FontNameField extends StatelessWidget {
  const FontNameField({
    super.key,
    required this.doc,
    required this.onRan,
    required this.width,
    this.recent = const [],
    this.onFontUsed,
  });

  final DocumentController doc;
  final VoidCallback onRan;
  final double width;

  /// As fontes usadas há pouco, e quem guarda a próxima.
  final List<String> recent;
  final ValueChanged<String>? onFontUsed;

  @override
  Widget build(BuildContext context) => FontPicker(
    width: width,
    current: doc.fontName,
    fonts: doc.fonts,
    inDocument: doc.snapshot.fonts,
    recent: recent,
    classes: doc.fontClasses,
    onSelected: doc.canEdit && doc.fonts.isNotEmpty
        ? (f) {
            doc.setFontName(f);
            onFontUsed?.call(f);
          }
        : null,
    onClosed: onRan,
  );
}

/// O tamanho da fonte, em pontos.
class FontSizeField extends StatelessWidget {
  const FontSizeField({
    super.key,
    required this.doc,
    required this.onRan,
    required this.width,
  });

  final DocumentController doc;
  final VoidCallback onRan;
  final double width;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final size = doc.fontSize;
    return WDropdown<double>(
      label: l10n.fieldFontSize,
      text: size == null ? '' : formatPoints(size, locale),
      width: width,
      items: [
        for (final s in fontSizes)
          WDropdownItem(s.toDouble(), formatPoints(s.toDouble(), locale)),
      ],
      onSelected: doc.canEdit ? doc.setFontSize : null,
      onClosed: onRan,
    );
  }
}
