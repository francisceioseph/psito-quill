// O estilo do parágrafo numa lista, com cada nome desenhado no próprio
// estilo, como no Word 97 (C9.6, D-106). A faixa usa a galeria de cartões; a
// barra do Clássico, este campo. Os dois tiram a amostra e a ordem daqui.
import 'package:flutter/material.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../document/document_controller.dart';
import '../../document/fodt.dart';
import '../atoms/w_dropdown.dart';
import '../style_labels.dart';
import '../tokens/tokens.dart';
import 'style_card.dart';

/// Os estilos que se oferecem primeiro: os de um livro que o documento tem, e
/// os do autor.
List<String> galleryStyles(DocumentController doc) => [
  for (final s in bookStyles)
    if (doc.paragraphStyles.isEmpty || doc.paragraphStyles.contains(s)) s,
  ...doc.customParagraphStyles,
];

/// A amostra de um estilo: as propriedades da cópia temporária (D-044), se já
/// chegaram; senão, uma genérica pelo tipo.
StyleSample styleSample(AppLocalizations l10n, String id, [StyleProps? props]) {
  final heading = id == 'Title' || id == 'Subtitle' || id.startsWith('Heading');
  final text = heading
      ? l10n.styleSampleHeading
      : id == 'Quotations'
      ? l10n.styleSampleQuote
      : l10n.styleSampleBody;
  if (props != null) {
    return StyleSample(
      text: text,
      scale: ((props.sizePt ?? 12) / 12).clamp(0.75, 1.5),
      bold: props.bold ?? false,
      italic: props.italic ?? false,
      center: props.align == 'center',
      fontFamily: props.fontName,
      rgb: props.color,
    );
  }
  return switch (id) {
    'Title' => StyleSample(text: text, scale: 1.3, bold: true, center: true),
    'Subtitle' => StyleSample(text: text, scale: 1.1, center: true),
    'Heading 1' => StyleSample(text: text, scale: 1.25, bold: true),
    'Heading 2' => StyleSample(text: text, scale: 1.1, bold: true),
    'Heading 3' => StyleSample(text: text, bold: true),
    'Quotations' => StyleSample(text: text, italic: true),
    _ => StyleSample(text: text),
  };
}

class ParagraphStyleField extends StatelessWidget {
  const ParagraphStyleField({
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
    final current = doc.paragraphStyleId;
    return WDropdown<String>(
      label: l10n.fieldStyle,
      text: current == null ? '' : styleLabel(l10n, current),
      width: width,
      items: [
        for (final s in galleryStyles(doc))
          WDropdownItem(
            s,
            styleLabel(l10n, s),
            preview: (highlighted) => _StylePreview(
              name: styleLabel(l10n, s),
              sample: styleSample(l10n, s, doc.snapshot.styles[s]),
              width: width,
              highlighted: highlighted,
            ),
          ),
      ],
      onSelected: doc.canEdit ? doc.applyParagraphStyle : null,
      onClosed: onRan,
    );
  }
}

/// O nome do estilo escrito no estilo, sobre o papel: a cor é a do documento,
/// e só no papel ela se lê.
class _StylePreview extends StatelessWidget {
  const _StylePreview({
    required this.name,
    required this.sample,
    required this.width,
    required this.highlighted,
  });

  final String name;
  final StyleSample sample;
  final double width;

  /// No bloco azul do 97 a cor do documento não se lê: a letra vira a do bloco.
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    return Container(
      width: width,
      // No 97 a lista é um menu comum: sem o cartão de papel.
      color: t.component == ComponentStyle.bevel ? null : t.colors.paper,
      padding: EdgeInsets.symmetric(horizontal: t.space.sm),
      alignment: sample.center ? Alignment.center : Alignment.centerLeft,
      child: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: highlighted
            ? sampleTextStyle(
                t,
                sample,
              ).copyWith(color: t.colors.onPrimaryContainer)
            : sampleTextStyle(t, sample),
      ),
    );
  }
}
