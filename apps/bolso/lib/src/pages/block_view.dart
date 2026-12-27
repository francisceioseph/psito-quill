// Um bloco do capítulo na tela: o parágrafo, o título, a cena, o item.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:psito_quill_book/chapter_text.dart';

import '../../l10n/gen/app_localizations.dart';
import '../typeset.dart';

class BlockView extends StatefulWidget {
  const BlockView({
    super.key,
    required this.block,
    required this.style,
    this.typeset,
    this.onLink,
    this.onNote,
    this.marks = const [],
  });

  /// Os trechos comentados: de onde até onde, no texto do bloco.
  final List<(int, int)> marks;
  final TextBlock block;
  final TextStyle style;

  /// A página do livro; null é a letra de leitura do app.
  final Typeset? typeset;
  final void Function(String href)? onLink;
  final void Function(int index, String label)? onNote;

  /// A letra do bloco [b], a partir da leitura.
  static TextStyle styleOf(TextBlock b, TextStyle style, [Typeset? typeset]) =>
      typeset != null
      ? typeset.styleOf(b.look)
      : b.kind != BlockKind.heading
      ? style
      : style.copyWith(
          fontSize:
              style.fontSize! *
              switch (b.level) {
                1 => 1.5,
                2 => 1.25,
                _ => 1.1,
              },
          fontWeight: FontWeight.w600,
          height: 1.3,
        );

  /// A letra de um campo no lugar do bloco vazio [b]: a de um trecho sem
  /// marcas próprias, que na leitura herda o que o estilo já é.
  static TextStyle fieldStyle(TextBlock b, TextStyle style, Typeset? page) {
    final l = b.look;
    final underline = l.underline ?? false, strike = l.strike ?? false;
    return styleOf(b, style, page).copyWith(
      fontWeight: l.bold ?? false ? FontWeight.bold : null,
      fontStyle: l.italic ?? false ? FontStyle.italic : null,
      decoration: underline || strike
          ? TextDecoration.combine([
              if (underline) TextDecoration.underline,
              if (strike) TextDecoration.lineThrough,
            ])
          : null,
    );
  }

  static TextAlign alignOf(TextBlock b, Typeset? page) =>
      b.kind == BlockKind.scene
      ? TextAlign.center
      : page != null
      ? page.alignOf(b.look)
      : switch (b.align) {
          BlockAlign.start || BlockAlign.justify => TextAlign.start,
          BlockAlign.center => TextAlign.center,
          BlockAlign.end => TextAlign.end,
        };

  /// O recuo da primeira linha, como na página; null sem recuo. Vale por um
  /// caractere: na escrita, fica no lugar do invisível do começo.
  static InlineSpan? indentOf(TextBlock b, Typeset? page) =>
      !b.firstLineIndent || b.kind != BlockKind.paragraph
      ? null
      : page == null
      ? const TextSpan(text: '\u2003', semanticsLabel: '')
      : WidgetSpan(child: SizedBox(width: page.indentOf(b.look)));

  /// O lugar do bloco na página: os espaços e o papel dele. O campo da escrita
  /// usa o mesmo, e por isso o texto não anda (D-139).
  static Widget place(TextBlock b, double size, Typeset? page, Widget body) {
    if (page != null && b.kind != BlockKind.listItem) {
      return Semantics(
        header: b.kind == BlockKind.heading,
        child: Padding(
          padding: page.spaceOf(b.look),
          // Um centralizado ou justificado precisa da largura toda.
          child: SizedBox(width: double.infinity, child: body),
        ),
      );
    }
    return switch (b.kind) {
      BlockKind.heading => Semantics(
        header: true,
        child: Padding(
          padding: EdgeInsets.only(top: size * 1.2, bottom: size * 0.8),
          child: SizedBox(width: double.infinity, child: body),
        ),
      ),
      BlockKind.scene => Padding(
        padding: EdgeInsets.symmetric(vertical: size * 1.2),
        child: SizedBox(width: double.infinity, child: body),
      ),
      // Com a primeira linha recuada, os parágrafos se encostam (o romance);
      // sem ela, um espaço os separa.
      _ => Padding(
        padding: EdgeInsets.only(
          left: b.inset ? size * 1.4 : 0,
          bottom: b.firstLineIndent ? size * 0.15 : size * 0.7,
        ),
        child: SizedBox(width: double.infinity, child: body),
      ),
    };
  }

  @override
  State<BlockView> createState() => _BlockViewState();
}

class _BlockViewState extends State<BlockView> {
  /// Os toques dos links e das notas; vazio na maioria dos parágrafos.
  final _taps = <TapGestureRecognizer>[];

  void _dropTaps() {
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _dropTaps();
    super.dispose();
  }

  TapGestureRecognizer _tap(VoidCallback run) {
    final t = TapGestureRecognizer()..onTap = run;
    _taps.add(t);
    return t;
  }

  InlineSpan _span(TextRun r, ColorScheme colors, {bool marked = false}) {
    final note = r.note;
    if (note != null) {
      final onNote = widget.onNote;
      return TextSpan(
        text: r.text,
        semanticsLabel: AppLocalizations.of(context).footnote(r.text),
        style: TextStyle(
          color: colors.primary,
          fontFeatures: const [FontFeature.superscripts()],
        ),
        recognizer: onNote == null ? null : _tap(() => onNote(note, r.text)),
      );
    }
    final page = widget.typeset;
    final href = r.href, onLink = widget.onLink;
    // Só os links do livro levam a algum lugar; os outros são texto.
    final live = href != null && href.startsWith('quill:') && onLink != null;
    return TextSpan(
      text: r.text,
      style: TextStyle(
        fontFamily: switch ((page, r.font)) {
          (final Typeset p, final String f) => p.fontOf(f),
          _ => null,
        },
        fontSize: r.size == null ? null : page?.sizeOf(r.size),
        fontWeight: r.bold
            ? FontWeight.bold
            : page == null
            ? null
            : FontWeight.normal,
        fontStyle: r.italic
            ? FontStyle.italic
            : page == null
            ? null
            : FontStyle.normal,
        color: live ? colors.primary : page?.colorOf(r.color),
        backgroundColor: marked
            ? colors.tertiary.withValues(alpha: 0.16)
            : null,
        decoration: r.underline || r.strike || live
            ? TextDecoration.combine([
                if (r.underline || live) TextDecoration.underline,
                if (r.strike) TextDecoration.lineThrough,
              ])
            : null,
      ),
      recognizer: live ? _tap(() => onLink(href)) : null,
    );
  }

  /// Os trechos do bloco, cortados nas marcas.
  Iterable<InlineSpan> _spans(TextBlock b, ColorScheme colors) sync* {
    var at = 0;
    for (final r in b.runs) {
      final end = at + r.text.length;
      final cuts = {
        at,
        end,
        if (r.note == null)
          for (final (from, to) in widget.marks) ...[
            if (from > at && from < end) from,
            if (to > at && to < end) to,
          ],
      }.toList()..sort();
      for (var i = 0; i + 1 < cuts.length; i++) {
        final from = cuts[i], to = cuts[i + 1];
        yield _span(
          cuts.length == 2 ? r : r.cut(from - at, to - at),
          colors,
          marked: widget.marks.any((m) => from >= m.$1 && to <= m.$2),
        );
      }
      at = end;
    }
  }

  @override
  Widget build(BuildContext context) {
    _dropTaps();
    final b = widget.block;
    final colors = Theme.of(context).colorScheme;
    final size = widget.style.fontSize!;
    final page = widget.typeset;
    final style = BlockView.styleOf(b, widget.style, page);
    if (b.kind == BlockKind.image) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: size),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.image_outlined, color: colors.onSurfaceVariant),
            const SizedBox(width: 8),
            SelectionContainer.disabled(
              child: Text(AppLocalizations.of(context).image),
            ),
          ],
        ),
      );
    }
    final body = Text.rich(
      TextSpan(children: [?BlockView.indentOf(b, page), ..._spans(b, colors)]),
      style: style,
      textAlign: BlockView.alignOf(b, page),
    );
    if (b.kind != BlockKind.listItem) {
      return BlockView.place(b, size, page, body);
    }
    return Padding(
      padding: EdgeInsets.only(
        left: size * 1.4 * (b.level - 1),
        bottom: size * 0.3,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: size * 1.6,
            child: SelectionContainer.disabled(
              child: Text(b.marker, style: style),
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}
