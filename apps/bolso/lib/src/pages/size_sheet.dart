// A folha "Letra e escrita": o tamanho, a letra do livro ou a de leitura, e a
// pontuação.
import 'package:flutter/material.dart';

import '../fonts.dart';

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';
import '../theme.dart';

class SizeSheet extends StatelessWidget {
  const SizeSheet({
    super.key,
    required this.library,
    required this.folder,
    required this.fonts,
  });
  final Library library;
  final String folder;

  /// As fontes do texto aberto.
  final Set<String> fonts;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: ListenableBuilder(
          listenable: library,
          builder: (context, _) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _size(l10n),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(value: true, label: Text(l10n.lookBook)),
                    ButtonSegment(value: false, label: Text(l10n.lookReading)),
                  ],
                  selected: {library.bookLook},
                  onSelectionChanged: (v) => library.setBookLook(v.first),
                ),
                if (library.bookLook)
                  for (final MapEntry(key: name, value: gap)
                      in library.fonts.missing(folder, fonts).entries)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
                      child: Text(switch (gap) {
                        FontGap.absent => l10n.fontAbsent(name),
                        FontGap.forbidden => l10n.fontForbidden(name),
                        null => l10n.fontNotYet(name),
                      }),
                    ),
                const SizedBox(height: 8),
                if (library.bookLook)
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    title: Text(l10n.alignBook),
                    subtitle: Text(l10n.alignBookNote),
                    value: library.bookAlign,
                    onChanged: library.setBookAlign,
                  ),
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  title: Text(l10n.smartMarks),
                  subtitle: Text(l10n.smartMarksNote),
                  value: library.smartMarks,
                  onChanged: library.setSmartMarks,
                ),
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  title: Text(l10n.focusMode),
                  subtitle: Text(l10n.focusModeNote),
                  value: library.focusMode,
                  onChanged: library.setFocusMode,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _size(AppLocalizations l10n) => Row(
    children: [
      IconButton(
        tooltip: l10n.smaller,
        onPressed: library.textStep == 0
            ? null
            : () => library.setTextStep(library.textStep - 1),
        icon: const Icon(Icons.text_decrease),
      ),
      Expanded(
        child: Slider(
          value: library.textStep.toDouble(),
          max: Library.maxTextStep.toDouble(),
          divisions: Library.maxTextStep,
          label: '${readingSizes[library.textStep].round()}',
          onChanged: (v) => library.setTextStep(v.round()),
        ),
      ),
      IconButton(
        tooltip: l10n.larger,
        onPressed: library.textStep == Library.maxTextStep
            ? null
            : () => library.setTextStep(library.textStep + 1),
        icon: const Icon(Icons.text_increase),
      ),
    ],
  );
}
