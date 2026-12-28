// O painel Formatar (D-147): as marcas do texto, o alinhamento e os estilos do
// livro. Serve ao parágrafo que se escreve, no lugar do teclado, e a um trecho
// selecionado, numa folha.
import 'package:flutter/material.dart';
import 'package:psito_quill_book/chapter_text.dart';
import 'package:psito_quill_book/odf_text.dart' show sceneStyleName;
import 'package:psito_quill_book/overlay.dart';
import 'package:psito_quill_book/paragraphs.dart';

import '../../l10n/gen/app_localizations.dart';
import '../typeset.dart';
import 'page_editor.dart';

/// Os estilos de um documento, e como se mostram.
class StyleBook {
  const StyleBook({
    required this.styles,
    required this.offered,
    required this.body,
    required this.typeset,
    required this.justifies,
  });
  final Map<String, TextLook> styles;
  final List<String> offered;

  /// O estilo do texto corrido.
  final String body;
  final Typeset? typeset;

  /// A leitura mostra o justificado.
  final bool justifies;

  String nameOf(AppLocalizations l10n, String style) =>
      switch (headingLevel(style)) {
        final int n => l10n.writeHeading(n),
        null when style == sceneStyleName => l10n.writeScene,
        null when style == body => l10n.writeBody,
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

  /// O texto, os títulos, a cena e os outros do livro.
  List<String> offer(AppLocalizations l10n, String? now) {
    final first = [
      body,
      'Heading 1',
      'Heading 2',
      'Heading 3',
      if (offered.contains(sceneStyleName)) sceneStyleName,
    ];
    final rest = {...offered, ?now}.where((s) => !first.contains(s)).toList()
      ..sort(
        (a, b) => nameOf(
          l10n,
          a,
        ).toLowerCase().compareTo(nameOf(l10n, b).toLowerCase()),
      );
    return [...first, ...rest];
  }

  /// A letra do estilo, num tamanho que cabe na lista.
  TextStyle lookOf(String style, TextStyle plain) {
    final l = styles[style], page = typeset;
    if (page == null || l == null) return plain;
    final t = page.styleOf(l);
    return t.copyWith(fontSize: t.fontSize!.clamp(15, 24), height: 1.2);
  }
}

class FormatPanel extends StatelessWidget {
  const FormatPanel({super.key, required this.editor, required this.book});

  /// O painel muda o trecho selecionado ou, sem um, o parágrafo do cursor.
  final PageEditor editor;
  final StyleBook book;

  /// O que os parágrafos do trecho têm em comum; null se são diferentes.
  T? _same<T>(T? Function(Para p) of) {
    final all = editor.picked.map(of).toSet();
    return all.length == 1 ? all.single : null;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([editor, editor.tools]),
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      final theme = Theme.of(context), plain = theme.textTheme.bodyLarge!;
      final style = _same((p) => p.style);
      // Sem um alinhamento posto, aceso fica o do estilo.
      final shown = switch (_same((p) => p.align)) {
        ParaAlign.style ||
        null when style != null => switch (book.styles[style]?.align) {
          BlockAlign.center => ParaAlign.center,
          BlockAlign.end => ParaAlign.end,
          BlockAlign.justify => ParaAlign.justify,
          _ => ParaAlign.start,
        },
        final a => a,
      };
      Widget toggle(IconData icon, String label, bool on, VoidCallback run) =>
          Expanded(
            child: Center(
              child: IconButton(
                tooltip: label,
                isSelected: on,
                onPressed: run,
                style: IconButton.styleFrom(
                  backgroundColor: on
                      ? theme.colorScheme.secondaryContainer
                      : null,
                ),
                icon: Icon(icon),
              ),
            ),
          );
      Widget mark(IconData icon, String label, int flag) =>
          toggle(icon, label, editor.isOn(flag), () => editor.toggle(flag));
      Widget align(IconData icon, String label, ParaAlign a) =>
          toggle(icon, label, shown == a, () => editor.setAlign(a));
      return ListView(
        key: const Key('formatar'),
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                mark(Icons.format_bold, l10n.writeBold, ParaRun.boldFlag),
                mark(Icons.format_italic, l10n.writeItalic, ParaRun.italicFlag),
                mark(
                  Icons.format_underlined,
                  l10n.formatUnderline,
                  ParaRun.underlineFlag,
                ),
                mark(
                  Icons.format_strikethrough,
                  l10n.formatStrike,
                  ParaRun.strikeFlag,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                align(
                  Icons.format_align_left,
                  l10n.formatLeft,
                  ParaAlign.start,
                ),
                align(
                  Icons.format_align_center,
                  l10n.formatCenter,
                  ParaAlign.center,
                ),
                align(
                  Icons.format_align_right,
                  l10n.formatRight,
                  ParaAlign.end,
                ),
                align(
                  Icons.format_align_justify,
                  l10n.formatJustify,
                  ParaAlign.justify,
                ),
              ],
            ),
          ),
          if (shown == ParaAlign.justify && !book.justifies)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
              child: Text(
                l10n.formatJustifyNote,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          const Divider(),
          for (final s in book.offer(l10n, style))
            ListTile(
              selected: s == style,
              title: Text(
                book.nameOf(l10n, s),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: book.lookOf(s, plain),
              ),
              trailing: s == style ? const Icon(Icons.check) : null,
              onTap: () => editor.setStyle(s),
            ),
        ],
      );
    },
  );
}
