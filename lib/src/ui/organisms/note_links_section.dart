// As ligações de uma nota na Ficha (Etapa 13, D-114): "Aparece em" (os
// capítulos que citam o nome ou um apelido) e "Citada por" (as notas e as
// referências que ligam a ela por um link `quill:`).
//
// O dono do estado é esta seção: as duas listas são pedidas uma vez, quando
// ela nasce (ao abrir a ficha), num isolate (o `content.xml` de cada
// documento), e soltas quando ela sai. Nada fica guardado no livro.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../book/book.dart';
import '../atoms/w_label.dart';
import '../molecules/w_list_row.dart';
import '../tokens/tokens.dart';

/// O que a seção pede e o que ela abre.
class NoteLinks {
  const NoteLinks({
    required this.appearances,
    required this.citations,
    required this.onOpenChapter,
    required this.onOpenCitation,
  });

  /// Os capítulos que citam a nota.
  final Future<List<BookNode>> Function() appearances;

  /// As notas e as referências que ligam a ela: o id e o nome de cada uma.
  final Future<List<({String id, String title})>> Function() citations;
  final ValueChanged<BookNode> onOpenChapter;
  final ValueChanged<String> onOpenCitation;
}

class NoteLinksSection extends StatefulWidget {
  const NoteLinksSection({super.key, required this.links});

  final NoteLinks links;

  @override
  State<NoteLinksSection> createState() => _NoteLinksSectionState();
}

class _NoteLinksSectionState extends State<NoteLinksSection> {
  List<BookNode>? _appears;
  List<({String id, String title})>? _cited;

  @override
  void initState() {
    super.initState();
    widget.links.appearances().then((r) {
      if (mounted) setState(() => _appears = r);
    });
    widget.links.citations().then((r) {
      if (mounted) setState(() => _cited = r);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _group(
          context,
          l10n.noteAppearsIn,
          _appears == null
              ? null
              : [
                  for (final c in _appears!)
                    (
                      icon: Symbols.description_rounded,
                      text: c.title,
                      open: () => widget.links.onOpenChapter(c),
                    ),
                ],
          l10n.noteAppearsInNone,
        ),
        _group(
          context,
          l10n.noteCitedBy,
          _cited == null
              ? null
              : [
                  for (final c in _cited!)
                    (
                      icon: Symbols.link_rounded,
                      text: c.title,
                      open: () => widget.links.onOpenCitation(c.id),
                    ),
                ],
          l10n.noteCitedByNone,
        ),
      ],
    );
  }

  Widget _group(
    BuildContext context,
    String title,
    List<({IconData icon, String text, VoidCallback open})>? rows,
    String none,
  ) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    return Padding(
      padding: EdgeInsets.only(top: t.space.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: WLabel(title, role: WLabelRole.group)),
          SizedBox(height: t.space.xs),
          if (rows == null)
            WLabel(l10n.beatsInThisChapterWait, role: WLabelRole.meta)
          else if (rows.isEmpty)
            WLabel(none, role: WLabelRole.meta, maxLines: 2)
          else
            for (final r in rows)
              WListRow(
                semanticLabel: r.text,
                onPressed: r.open,
                padding: EdgeInsets.symmetric(
                  horizontal: t.space.sm,
                  vertical: t.space.xs,
                ),
                child: Row(
                  children: [
                    Icon(r.icon, size: 18, color: t.colors.primary),
                    SizedBox(width: t.space.sm),
                    Expanded(child: WLabel(r.text, maxLines: 1)),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
