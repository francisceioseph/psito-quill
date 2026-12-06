// A largura, a altura e o cadeado da imagem escolhida (D-043): os mesmos na
// aba Imagem da faixa e no diálogo "Tamanho da imagem" (C9.1).
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../document/document_controller.dart';
import '../atoms/w_button.dart';
import 'measure_field.dart';

/// O cadeado: mudar um lado muda o outro junto.
class KeepRatioToggle extends StatelessWidget {
  const KeepRatioToggle({
    super.key,
    required this.value,
    required this.onChanged,
  });
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => WToggle(
    icon: value ? Symbols.lock_rounded : Symbols.lock_open_rounded,
    label: AppLocalizations.of(context).keepRatio,
    value: value,
    onPressed: () => onChanged(!value),
  );
}

class ImageSizeField extends StatelessWidget {
  const ImageSizeField.width({
    super.key,
    required this.doc,
    required this.keepRatio,
    this.onDone,
  }) : isWidth = true;

  const ImageSizeField.height({
    super.key,
    required this.doc,
    required this.keepRatio,
    this.onDone,
  }) : isWidth = false;

  final DocumentController doc;
  final bool isWidth, keepRatio;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final size = doc.graphicSizeCm;
    return MeasureField(
      label: isWidth ? l10n.fieldWidth : l10n.fieldHeight,
      value: isWidth ? size?.width : size?.height,
      unit: l10n.unitCm,
      onDone: onDone,
      onChanged: doc.canEdit && size != null
          ? (v) => doc.setGraphicSizeCm(
              width: isWidth ? v : null,
              height: isWidth ? null : v,
              keepRatio: keepRatio,
            )
          : null,
    );
  }
}
