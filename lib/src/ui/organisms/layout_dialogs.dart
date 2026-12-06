// As janelas da página e da imagem do Clássico (C9.1, D-106): o que a faixa
// escolhe numa lista do próprio grupo, os menus do Clássico escolhem aqui.
import 'package:flutter/material.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../document/document_controller.dart';
import '../atoms/w_chip.dart';
import '../color_labels.dart';
import '../molecules/image_size_fields.dart';
import '../molecules/swatch_row.dart';
import '../molecules/w_dialog.dart';
import '../tokens/tokens.dart';
import 'inspector.dart' show marginPresets, pageSizeLabel;

const _width = 360.0;

Future<PageSize?> showPageSizeDialog(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return _showChoiceDialog(context, l10n.fieldPageSize, [
    for (final s in pageSizes) (pageSizeLabel(l10n, s), s),
  ]);
}

Future<PageMargins?> showMarginsDialog(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return _showChoiceDialog(context, l10n.fieldMargins, marginPresets(l10n));
}

/// Uma lista curta de escolhas prontas: o clique escolhe e fecha.
Future<T?> _showChoiceDialog<T>(
  BuildContext context,
  String title,
  List<(String, T)> choices,
) => showWDialog<T>(
  context,
  builder: (context) {
    final t = QuillTokens.of(context);
    return WDialog(
      title: title,
      width: _width,
      content: Wrap(
        spacing: t.space.sm,
        runSpacing: t.space.sm,
        children: [
          for (final (label, value) in choices)
            WChip(label: label, onPressed: () => Navigator.pop(context, value)),
        ],
      ),
      actions: [
        WDialogAction(
          AppLocalizations.of(context).dialogCancel,
          () => Navigator.pop(context),
        ),
      ],
    );
  },
);

/// A cor escolhida (`rgb` null: sem cor); o resultado null é a desistência.
typedef PageColorChoice = ({int? rgb});

Future<PageColorChoice?> showPageColorDialog(
  BuildContext context, {
  required int? current,
}) => showWDialog<PageColorChoice>(
  context,
  builder: (context) {
    final l10n = AppLocalizations.of(context);
    return WDialog(
      title: l10n.pageColor,
      width: _width,
      content: SwatchRow(
        swatches: [
          for (final (label, rgb) in <(String, int?)>[
            (l10n.pageColorNone, null),
            ...pageColorChoices(l10n),
          ])
            (
              rgb: rgb,
              label: label,
              selected: rgb == current,
              onPressed: () => Navigator.pop(context, (rgb: rgb)),
            ),
        ],
      ),
      actions: [WDialogAction(l10n.dialogCancel, () => Navigator.pop(context))],
    );
  },
);

/// A largura e a altura da imagem escolhida. Cada campo vale ao confirmar,
/// como na aba Imagem da faixa: a janela só se fecha.
Future<void> showImageSizeDialog(
  BuildContext context, {
  required DocumentController doc,
}) => showWDialog<void>(context, builder: (_) => _ImageSizeDialog(doc: doc));

class _ImageSizeDialog extends StatefulWidget {
  const _ImageSizeDialog({required this.doc});
  final DocumentController doc;

  @override
  State<_ImageSizeDialog> createState() => _ImageSizeDialogState();
}

class _ImageSizeDialogState extends State<_ImageSizeDialog> {
  bool _keepRatio = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    return WDialog(
      title: l10n.imageSizeTitle,
      width: _width,
      content: ListenableBuilder(
        listenable: widget.doc,
        builder: (context, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KeepRatioToggle(
              value: _keepRatio,
              onChanged: (v) => setState(() => _keepRatio = v),
            ),
            SizedBox(height: t.space.sm),
            ImageSizeField.width(doc: widget.doc, keepRatio: _keepRatio),
            SizedBox(height: t.space.sm),
            ImageSizeField.height(doc: widget.doc, keepRatio: _keepRatio),
          ],
        ),
      ),
      actions: [
        WDialogAction(
          l10n.dialogClose,
          () => Navigator.pop(context),
          kind: WDialogActionKind.primary,
        ),
      ],
    );
  }
}
