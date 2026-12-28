// As perguntas do salvar: "Salvar as alterações?", o aviso de formato (C2) e
// "Salvar e renomear o arquivo?" (C5, D-100). Todas são a mesma moldura (_showChoices): o título, o corpo e os botões,
// com o último como o principal, que recebe o foco. Esc cancela.
import 'package:flutter/material.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../document/outside_change.dart';
import '../../document/workspace.dart';
import '../atoms/w_button.dart';
import '../atoms/w_label.dart';
import '../tokens/tokens.dart';

/// "Salvar as alterações?" — Salvar, Não salvar, Cancelar. Esc cancela.
Future<UnsavedChoice> showUnsavedDialog(BuildContext context, String name) {
  final l10n = AppLocalizations.of(context);
  return _showChoices(
    context,
    title: l10n.unsavedTitle,
    body: l10n.unsavedBody(name),
    cancel: UnsavedChoice.cancel,
    choices: [
      (l10n.unsavedCancel, UnsavedChoice.cancel),
      (l10n.unsavedDiscard, UnsavedChoice.discard),
      (l10n.unsavedSave, UnsavedChoice.save),
    ],
  );
}

/// O aviso de formato (C2): salvar "[name]" em [format] (DOCX, RTF...) perde
/// o que só o ODT guarda. Manter, Salvar em ODT…, Cancelar. Esc cancela.
Future<ForeignFormatChoice> showForeignFormatDialog(
  BuildContext context, {
  required String name,
  required String format,
}) {
  final l10n = AppLocalizations.of(context);
  return _showChoices(
    context,
    title: l10n.foreignFormatTitle(format),
    body: l10n.foreignFormatBody(name, format),
    cancel: ForeignFormatChoice.cancel,
    choices: [
      (l10n.dialogCancel, ForeignFormatChoice.cancel),
      (l10n.foreignFormatUseOdt, ForeignFormatChoice.useOdt),
      (l10n.foreignFormatKeep(format), ForeignFormatChoice.keep),
    ],
  );
}

/// "Salvar e renomear o arquivo?" (C5, D-100): o capítulo [title] foi
/// renomeado com alterações na aba. Salvar e renomear, ou Agora não (o
/// arquivo segue o título quando a aba fechar). Esc é "agora não": o título
/// já mudou, e nada se perde.
Future<RenameUnsavedChoice> showRenameUnsavedDialog(
  BuildContext context,
  String title,
) {
  final l10n = AppLocalizations.of(context);
  return _showChoices(
    context,
    title: l10n.renameUnsavedTitle,
    body: l10n.renameUnsavedBody(title),
    cancel: RenameUnsavedChoice.later,
    choices: [
      (l10n.renameUnsavedLater, RenameUnsavedChoice.later),
      (l10n.renameUnsavedSave, RenameUnsavedChoice.save),
    ],
  );
}

/// O arquivo de [name] mudou fora do Quill, e a tela tem texto por salvar
/// (D-152). Esc é decidir depois: nada muda, e o salvar pergunta de novo.
Future<OutsideChoice> showOutsideChangeDialog(
  BuildContext context, {
  required String name,
  required bool inBook,
}) {
  final l10n = AppLocalizations.of(context);
  return _showChoices(
    context,
    title: l10n.outsideTitle(name),
    body: inBook ? l10n.outsideBodyBook : l10n.outsideBodyFile,
    cancel: OutsideChoice.later,
    choices: [
      (l10n.outsideLater, OutsideChoice.later),
      (l10n.outsideUseTheirs, OutsideChoice.theirs),
      (l10n.outsideKeepMine, OutsideChoice.mine),
    ],
  );
}

/// A moldura das perguntas: o último de [choices] é o principal. Fechar sem
/// escolher (Esc, clicar fora) é [cancel].
Future<T> _showChoices<T>(
  BuildContext context, {
  required String title,
  required String body,
  required T cancel,
  required List<(String label, T value)> choices,
}) async {
  final choice = await showDialog<T>(
    context: context,
    builder: (context) {
      final t = QuillTokens.of(context);
      return Dialog(
        backgroundColor: t.colors.surfaceContainerLow,
        surfaceTintColor: t.colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            t.component == ComponentStyle.modern ? t.radius.panel : 0,
          ),
          side: BorderSide(color: t.colors.outlineVariant),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: EdgeInsets.all(t.space.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(header: true, child: WLabel(title, heading: true)),
                SizedBox(height: t.space.md),
                WLabel(body, maxLines: 4),
                SizedBox(height: t.space.xl),
                // Quebra a linha se os botões não couberem (textos longos,
                // letra grande).
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  spacing: t.space.sm,
                  overflowSpacing: t.space.sm,
                  overflowAlignment: OverflowBarAlignment.end,
                  children: [
                    for (final (i, (label, value)) in choices.indexed)
                      WTextButton(
                        label: label,
                        selected: i == choices.length - 1,
                        autofocus: i == choices.length - 1,
                        onPressed: () => Navigator.pop(context, value),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
  return choice ?? cancel;
}
