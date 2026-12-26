// Um bloco do capítulo na tela: o parágrafo, o título, a cena, o item.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:psito_quill_book/chapter_text.dart';

import '../../l10n/gen/app_localizations.dart';

class BlockView extends StatefulWidget {
  const BlockView({
    super.key,
    required this.block,
    required this.style,
    this.onLink,
    this.onNote,
  });
  final TextBlock block;
  final TextStyle style;
  final void Function(String href)? onLink;
  final void Function(int index, String label)? onNote;

  /// A letra do bloco [b], a partir da leitura.
  static TextStyle styleOf(TextBlock b, TextStyle style) =>
      b.kind != BlockKind.heading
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

  InlineSpan _span(TextRun r, ColorScheme colors) {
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
    final href = r.href, onLink = widget.onLink;
    // Só os links do livro levam a algum lugar; os outros são texto.
    final live = href != null && href.startsWith('quill:') && onLink != null;
    return TextSpan(
      text: r.text,
      style: TextStyle(
        fontWeight: r.bold ? FontWeight.bold : null,
        fontStyle: r.italic ? FontStyle.italic : null,
        color: live ? colors.primary : null,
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

  @override
  Widget build(BuildContext context) {
    _dropTaps();
    final b = widget.block;
    final colors = Theme.of(context).colorScheme;
    final size = widget.style.fontSize!;
    final style = BlockView.styleOf(b, widget.style);
    if (b.kind == BlockKind.image) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: size),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.image_outlined, color: colors.onSurfaceVariant),
            const SizedBox(width: 8),
            Text(AppLocalizations.of(context).image),
          ],
        ),
      );
    }
    final body = Text.rich(
      TextSpan(
        children: [
          // O recuo da primeira linha, como na página.
          if (b.firstLineIndent && b.kind == BlockKind.paragraph)
            const TextSpan(text: '\u2003', semanticsLabel: ''),
          for (final r in b.runs) _span(r, colors),
        ],
      ),
      style: style,
      textAlign: b.kind == BlockKind.scene
          ? TextAlign.center
          : switch (b.align) {
              BlockAlign.start => TextAlign.start,
              BlockAlign.center => TextAlign.center,
              BlockAlign.end => TextAlign.end,
            },
    );
    return switch (b.kind) {
      BlockKind.heading => Semantics(
        header: true,
        child: Padding(
          padding: EdgeInsets.only(top: size * 1.2, bottom: size * 0.8),
          child: body,
        ),
      ),
      BlockKind.scene => Padding(
        padding: EdgeInsets.symmetric(vertical: size * 1.2),
        child: body,
      ),
      BlockKind.listItem => Padding(
        padding: EdgeInsets.only(
          left: size * 1.4 * (b.level - 1),
          bottom: size * 0.3,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: size * 1.6,
              child: Text(b.marker, style: style),
            ),
            Expanded(child: body),
          ],
        ),
      ),
      // Com a primeira linha recuada, os parágrafos se encostam (o romance);
      // sem ela, um espaço os separa.
      _ => Padding(
        padding: EdgeInsets.only(
          left: b.inset ? size * 1.4 : 0,
          bottom: b.firstLineIndent ? size * 0.15 : size * 0.7,
        ),
        child: body,
      ),
    };
  }
}
