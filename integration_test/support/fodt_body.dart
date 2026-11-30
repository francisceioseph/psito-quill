// Os parágrafos do corpo de um FODT gravado pelo motor, para conferir o que
// o colar trouxe (os parágrafos, os títulos e o negrito) sem abrir o arquivo
// no motor (D-099). Só o que os testes do colar precisam: sem spans
// aninhados.

class FodtParagraph {
  const FodtParagraph(this.heading, this.style, this.text, this.bold);

  /// Um `text:h` (um título).
  final bool heading;
  final String style;
  final String text;

  /// Os trechos em negrito (o parágrafo inteiro, se o estilo dele é negrito).
  final List<String> bold;

  @override
  String toString() =>
      '${heading ? 'h' : 'p'}[$style] ${text.replaceAll('\r', r'\r')} '
      '${bold.isEmpty ? '' : 'negrito: $bold'}';
}

final _style = RegExp(
  r'<style:style style:name="([^"]+)"[^>]*>([\s\S]*?)</style:style>',
);
final _paragraph = RegExp(r'<text:(p|h)\b([^>]*?)(?:/>|>([\s\S]*?)</text:\1>)');
final _span = RegExp(
  r'<text:span text:style-name="([^"]+)">([\s\S]*?)</text:span>',
);
final _styleName = RegExp(r'text:style-name="([^"]+)"');

List<FodtParagraph> fodtParagraphs(String xml) {
  final boldStyles = {
    for (final m in _style.allMatches(xml))
      if (m[2]!.contains('fo:font-weight="bold"')) m[1]!,
  };
  final start = xml.indexOf('<office:text');
  final body = start < 0 ? '' : xml.substring(start);
  return [
    for (final m in _paragraph.allMatches(body))
      () {
        final style = _styleName.firstMatch(m[2]!)?[1] ?? '';
        final inner = m[3] ?? '';
        final text = _text(inner);
        return FodtParagraph(m[1] == 'h', style, text, [
          if (boldStyles.contains(style) && text.isNotEmpty) text,
          for (final s in _span.allMatches(inner))
            if (boldStyles.contains(s[1])) _text(s[2]!),
        ]);
      }(),
  ];
}

String _text(String xml) => xml
    .replaceAll(RegExp(r'<text:s\b[^>]*/>'), ' ')
    .replaceAll(RegExp(r'<text:tab\b[^>]*/>'), '\t')
    .replaceAll(RegExp(r'<text:line-break\b[^>]*/>'), '\n')
    .replaceAll(RegExp(r'<[^>]+>'), '')
    .replaceAllMapped(
      RegExp(r'&#(x?)([0-9a-fA-F]+);'),
      (m) =>
          String.fromCharCode(int.parse(m[2]!, radix: m[1]!.isEmpty ? 10 : 16)),
    )
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&amp;', '&');
