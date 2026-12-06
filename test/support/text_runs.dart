// Os trechos de texto que a tela desenha, com o tamanho e a fonte de cada um,
// para os inventários dos tamanhos (C9.2).
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/ui/molecules/style_card.dart';
import 'package:psito_quill/src/ui/tokens/tokens.dart';

import 'widget_origin.dart';

typedef TextRun = ({
  double? size,
  String? family,
  String origin,
  String text,
  // A amostra de um cartão de estilo é o documento, e não a interface.
  bool preview,
});

/// Os tamanhos que um tema declara.
Set<double?> fontSizesOf(QuillFont f) => {
  for (final style in [
    f.title,
    f.subtitle,
    f.body,
    f.bodySmall,
    f.caption,
    f.tabular,
    f.mono,
    f.group,
    f.ruler,
    f.badge,
    f.sample,
    f.glyph,
    f.stylePreview,
  ])
    style.fontSize,
};

/// Cada trecho de texto na tela (parágrafos e campos), fora os ícones.
List<TextRun> textRunsOn(WidgetTester tester) {
  final runs = <TextRun>[];
  final previews = _styleSamples();
  void walk(InlineSpan span, TextStyle inherited, RenderObject render) {
    if (span is! TextSpan) return;
    final style = inherited.merge(span.style);
    final text = span.text?.replaceAll('\n', ' ').trim() ?? '';
    if (text.isNotEmpty && !_isIcon(style.fontFamily ?? '')) {
      runs.add((
        size: style.fontSize,
        family: style.fontFamily,
        origin: originOfRender(render),
        text: text.length > 32 ? '${text.substring(0, 32)}…' : text,
        preview: previews.contains(render),
      ));
    }
    for (final child in span.children ?? const <InlineSpan>[]) {
      walk(child, style, render);
    }
  }

  for (final element in find.byType(RichText).evaluate()) {
    final render = element.renderObject! as RenderParagraph;
    walk(render.text, const TextStyle(), render);
  }
  for (final element in find.byType(EditableText).evaluate()) {
    final field = element.widget as EditableText;
    walk(
      TextSpan(text: field.controller.text, style: field.style),
      const TextStyle(),
      element.renderObject!,
    );
  }
  return runs;
}

bool _isIcon(String family) =>
    family.contains('Symbols') || family.contains('MaterialIcons');

/// Os parágrafos que são a amostra de um [StyleCard].
Set<RenderObject> _styleSamples() => {
  for (final card in find.byType(StyleCard).evaluate())
    for (final text
        in find
            .descendant(
              of: find.byElementPredicate((e) => e == card),
              matching: find.text((card.widget as StyleCard).sample.text),
            )
            .evaluate())
      for (final rich
          in find
              .descendant(
                of: find.byElementPredicate((e) => e == text),
                matching: find.byType(RichText),
              )
              .evaluate())
        rich.renderObject!,
};
