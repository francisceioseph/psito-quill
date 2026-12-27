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
import 'page_selection.dart' show PageRange;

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

/// O que o painel muda.
abstract interface class FormatTarget {
  Listenable get changes;
  bool isOn(int flag);
  void toggle(int flag);

  /// null: os parágrafos têm estilos diferentes.
  String? get style;
  void setStyle(String style);

  /// O alinhamento posto; null se são diferentes.
  ParaAlign? get align;
  void setAlign(ParaAlign align);
}

/// O parágrafo em que se escreve.
class FieldFormat implements FormatTarget {
  FieldFormat(this._editor);
  final PageEditor _editor;

  Para? get _para =>
      _editor.active == null ? null : _editor.items[_editor.active!].para;

  @override
  late final changes = Listenable.merge([_editor, _editor.tools]);
  @override
  bool isOn(int flag) => _editor.field?.isOn(flag) ?? false;
  @override
  void toggle(int flag) => _editor.toggle(flag);
  @override
  String? get style => _para?.style;
  @override
  void setStyle(String style) => _editor.setStyle(style);
  @override
  ParaAlign? get align => _para?.align;
  @override
  void setAlign(ParaAlign align) => _editor.setAlign(align);
}

/// Um trecho selecionado, de vários parágrafos ou de parte de um.
class RangeFormat implements FormatTarget {
  RangeFormat(this._editor, this._range)
    : _items = _editor.items.sublist(_range.first, _range.last + 1);
  final PageEditor _editor;
  final PageRange _range;

  /// O texto pode mudar por baixo da folha: os parágrafos são estes, onde
  /// quer que estejam.
  final List<PageItem> _items;

  Iterable<Para> get _paras =>
      _items.map((x) => x.para).where((p) => !p.locked);

  (int, int) _cutOf(int i) {
    final length = _items[i].para.text.length;
    return (
      i == 0 ? _range.from.clamp(0, length) : 0,
      i == _items.length - 1 ? _range.to.clamp(0, length) : length,
    );
  }

  @override
  Listenable get changes => _editor;

  @override
  bool isOn(int flag) {
    var any = false;
    for (final (i, x) in _items.indexed) {
      if (x.para.locked) continue;
      final (from, to) = _cutOf(i);
      for (final r in cutRuns(x.para.runs, from, to)) {
        if (r.flags & flag == 0) return false;
        any = true;
      }
    }
    return any;
  }

  @override
  void toggle(int flag) {
    final on = !isOn(flag);
    _editor.formatItems(_items, (i, p) {
      final (from, to) = _cutOf(i);
      return p.withRuns([
        ...cutRuns(p.runs, 0, from),
        for (final r in cutRuns(p.runs, from, to))
          ParaRun.of(r.text, on ? r.flags | flag : r.flags & ~flag),
        ...cutRuns(p.runs, to, p.text.length),
      ]);
    });
  }

  T? _same<T>(Iterable<T?> all) {
    final set = all.toSet();
    return set.length == 1 ? set.single : null;
  }

  @override
  String? get style => _same(_paras.map((p) => p.style));
  @override
  void setStyle(String style) =>
      _editor.formatItems(_items, (i, p) => _items[i].styled(style));
  @override
  ParaAlign? get align => _same(_paras.map((p) => p.align));
  @override
  void setAlign(ParaAlign align) => _editor.formatItems(
    _items,
    (_, p) => Para(p.style, p.runs, align: align),
  );
}

class FormatPanel extends StatelessWidget {
  const FormatPanel({super.key, required this.target, required this.book});
  final FormatTarget target;
  final StyleBook book;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: target.changes,
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      final theme = Theme.of(context), plain = theme.textTheme.bodyLarge!;
      final style = target.style;
      // Sem um alinhamento posto, aceso fica o do estilo.
      final shown = switch (target.align) {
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
          toggle(icon, label, target.isOn(flag), () => target.toggle(flag));
      Widget align(IconData icon, String label, ParaAlign a) =>
          toggle(icon, label, shown == a, () => target.setAlign(a));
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
              onTap: () => target.setStyle(s),
            ),
        ],
      );
    },
  );
}
