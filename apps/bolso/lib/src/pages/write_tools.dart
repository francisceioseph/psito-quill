// A barra de escrever, em cima do teclado: desfazer, o travessão, as marcas e o
// estilo do parágrafo.
import 'package:flutter/material.dart';
import 'package:psito_quill_book/chapter_text.dart';
import 'package:psito_quill_book/odf_text.dart' show sceneStyleName;
import 'package:psito_quill_book/overlay.dart';

import '../../l10n/gen/app_localizations.dart';
import '../theme.dart';
import '../typeset.dart';
import 'page_editor.dart';

class WriteTools extends StatelessWidget {
  const WriteTools({
    super.key,
    required this.editor,
    required this.styles,
    required this.offered,
    required this.typeset,
  });
  final PageEditor editor;

  /// Os estilos do documento, e os que se oferecem.
  final Map<String, TextLook> styles;
  final List<String> offered;
  final Typeset? typeset;

  String _styleName(AppLocalizations l10n, String style) =>
      switch (headingLevel(style)) {
        final int n => l10n.writeHeading(n),
        null when style == sceneStyleName => l10n.writeScene,
        null when style == editor.body => l10n.writeBody,
        null => switch (style) {
          'Text body' => l10n.styleTextBody,
          'Title' => l10n.styleTitle,
          'Subtitle' => l10n.styleSubtitle,
          'Quote' || 'Quotations' => l10n.styleQuote,
          'Intense Quote' => l10n.styleStrongQuote,
          'Standard' => l10n.styleStandard,
          'No Spacing' => l10n.styleNoSpacing,
          _ => style,
        },
      };

  /// Os estilos do menu: o texto, os títulos, a cena e os outros do livro.
  List<String> _offered(AppLocalizations l10n, String now) {
    final first = [
      editor.body,
      'Heading 1',
      'Heading 2',
      'Heading 3',
      if (offered.contains(sceneStyleName)) sceneStyleName,
    ];
    final rest = {...offered, now}.where((s) => !first.contains(s)).toList()
      ..sort(
        (a, b) => _styleName(
          l10n,
          a,
        ).toLowerCase().compareTo(_styleName(l10n, b).toLowerCase()),
      );
    return [...first, ...rest];
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([editor, editor.tools]),
    builder: (context, _) => _bar(context, AppLocalizations.of(context)),
  );

  Widget _bar(BuildContext context, AppLocalizations l10n) {
    final f = editor.field, at = editor.active;
    final now = at == null ? editor.body : editor.items[at].para.style;
    final page = typeset, colors = Theme.of(context).colorScheme;
    final plain = Theme.of(context).textTheme.bodyLarge!;

    /// O nome do estilo com a letra dele, num tamanho que cabe no menu.
    TextStyle look(String s) {
      final l = styles[s];
      if (page == null || l == null) return plain;
      final t = page.styleOf(l);
      return t.copyWith(fontSize: t.fontSize!.clamp(14, 22), height: 1.2);
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      child: Material(
        color: floatingColor(colors),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 52,
            child: Row(
              children: [
                const SizedBox(width: 4),
                IconButton(
                  tooltip: l10n.writeUndo,
                  onPressed: editor.canUndo ? editor.undo : null,
                  icon: const Icon(Icons.undo),
                ),
                // Só depois de desfazer: a barra é estreita.
                if (editor.canRedo)
                  IconButton(
                    tooltip: l10n.writeRedo,
                    onPressed: editor.redo,
                    icon: const Icon(Icons.redo),
                  ),
                IconButton(
                  tooltip: l10n.writeDash,
                  onPressed: f == null ? null : editor.insertDash,
                  icon: const Icon(Icons.horizontal_rule),
                ),
                IconButton(
                  tooltip: l10n.writeBold,
                  isSelected: f?.isOn(bold: true) ?? false,
                  onPressed: f == null ? null : () => editor.toggle(bold: true),
                  icon: const Icon(Icons.format_bold),
                ),
                IconButton(
                  tooltip: l10n.writeItalic,
                  isSelected: f?.isOn(bold: false) ?? false,
                  onPressed: f == null
                      ? null
                      : () => editor.toggle(bold: false),
                  icon: const Icon(Icons.format_italic),
                ),
                Expanded(
                  child: PopupMenuButton<String>(
                    enabled: f != null,
                    tooltip: l10n.writeStyle,
                    onSelected: editor.setStyle,
                    itemBuilder: (_) => [
                      for (final s in _offered(l10n, now))
                        CheckedPopupMenuItem(
                          value: s,
                          checked: s == now,
                          child: Text(_styleName(l10n, s), style: look(s)),
                        ),
                    ],
                    child: SizedBox(
                      height: 48,
                      child: Center(
                        child: Text(
                          _styleName(l10n, now),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.writeHideKeyboard,
                  onPressed: editor.close,
                  icon: const Icon(Icons.keyboard_arrow_down),
                ),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
