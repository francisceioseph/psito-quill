// O plano do capítulo, por cima da leitura: a sinopse e as batidas.
import 'package:flutter/material.dart';
import 'package:psito_quill_book/book.dart';

import '../../l10n/gen/app_localizations.dart';

Future<void> showPlanSheet(BuildContext context, BookNode node) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _PlanSheet(node: node),
    );

/// `[[Ana Ruiz]]` → "Ana Ruiz".
String withoutBrackets(String text) =>
    text.replaceAllMapped(RegExp(r'\[\[([^\]]+)\]\]'), (m) => m[1]!);

class _PlanSheet extends StatelessWidget {
  const _PlanSheet({required this.node});
  final BookNode node;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final nothing = node.synopsis.isEmpty && node.beats.isEmpty;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            if (nothing) Text(l10n.noPlan),
            if (node.synopsis.isNotEmpty) ...[
              Text(l10n.synopsis, style: text.titleSmall),
              const SizedBox(height: 4),
              Text(node.synopsis, style: text.bodyLarge),
              const SizedBox(height: 20),
            ],
            if (node.beats.isNotEmpty) ...[
              Text(l10n.beats, style: text.titleSmall),
              const SizedBox(height: 4),
              for (final b in node.beats)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        b.done
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        size: 22,
                        color: b.done ? colors.primary : colors.outline,
                        semanticLabel: b.done
                            ? l10n.beatDone
                            : l10n.beatPending,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          withoutBrackets(b.text),
                          style: text.bodyLarge,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
