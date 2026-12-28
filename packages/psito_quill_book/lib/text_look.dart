// A cara de um texto fora do motor (D-136): a fonte, o tamanho, a cor e as
// medidas de cada estilo, como o documento as diz, com o que vem dos pais. É
// o que o telefone usa para mostrar o livro com a letra dele.
import 'odf_text.dart';

enum BlockAlign { start, center, end, justify }

/// O que um estilo diz; null é "não diz" (vale o do pai).
class TextLook {
  const TextLook({
    this.bold,
    this.italic,
    this.underline,
    this.strike,
    this.font,
    this.size,
    this.color,
    this.align,
    this.indent,
    this.left,
    this.top,
    this.bottom,
    this.line,
  });
  final bool? bold, italic, underline, strike;

  /// O nome da família ("Verdana").
  final String? font;

  /// Em pontos.
  final double? size;

  /// 0xRRGGBB.
  final int? color;
  final BlockAlign? align;

  /// O recuo da primeira linha, a margem esquerda e os espaços de antes e de
  /// depois, em centímetros.
  final double? indent, left, top, bottom;

  /// A entrelinha: quantas vezes a altura natural da fonte.
  final double? line;

  /// O mesmo, com este alinhamento.
  TextLook aligned(BlockAlign? align) => TextLook(
    bold: bold,
    italic: italic,
    underline: underline,
    strike: strike,
    font: font,
    size: size,
    color: color,
    align: align,
    indent: indent,
    left: left,
    top: top,
    bottom: bottom,
    line: line,
  );

  /// O mesmo, com o negrito, o itálico, o sublinhado e o riscado do [style]: os
  /// postos à mão no parágrafo inteiro são do texto dele.
  TextLook markedAs(TextLook? style) => TextLook(
    bold: style?.bold,
    italic: style?.italic,
    underline: style?.underline,
    strike: style?.strike,
    font: font,
    size: size,
    color: color,
    align: align,
    indent: indent,
    left: left,
    top: top,
    bottom: bottom,
    line: line,
  );

  TextLook over(TextLook base) => TextLook(
    bold: bold ?? base.bold,
    italic: italic ?? base.italic,
    underline: underline ?? base.underline,
    strike: strike ?? base.strike,
    font: font ?? base.font,
    size: size ?? base.size,
    color: color ?? base.color,
    align: align ?? base.align,
    indent: indent ?? base.indent,
    left: left ?? base.left,
    top: top ?? base.top,
    bottom: bottom ?? base.bottom,
    line: line ?? base.line,
  );

  @override
  bool operator ==(Object other) =>
      other is TextLook &&
      other.bold == bold &&
      other.italic == italic &&
      other.underline == underline &&
      other.strike == strike &&
      other.font == font &&
      other.size == size &&
      other.color == color &&
      other.align == align &&
      other.indent == indent &&
      other.left == left &&
      other.top == top &&
      other.bottom == bottom &&
      other.line == line;
  @override
  int get hashCode => Object.hash(
    bold,
    italic,
    underline,
    strike,
    font,
    size,
    color,
    align,
    indent,
    left,
    top,
    bottom,
    line,
  );
}

/// Um estilo de parágrafo com nome: [name] é como o motor o conhece.
typedef NamedStyle = ({String name, TextLook look});

final _styleDecl = RegExp(
  r'<style:(default-)?style\s([^>]*?)(?:/>|>([\s\S]*?)</style:(?:default-)?style>)',
);
final _textProps = RegExp(r'<style:text-properties\s([^>]*?)/?>');
final _paraProps = RegExp(r'<style:paragraph-properties\s([^>]*?)/?>');
final _face = RegExp(r'<style:font-face\s([^>]*?)/?>');
final _listDecl = RegExp(
  r'<text:list-style\s([^>]*?)>([\s\S]*?)</text:list-style>',
);
final _listLevel = RegExp(r'<text:list-level-style-(\w+)\s([^>]*?)/?>');
final _length = RegExp(r'^(-?[\d.]+)(cm|mm|in|pt)$');
final _percent = RegExp(r'^([\d.]+)%$');
final _hex = RegExp(r'^#([0-9a-fA-F]{6})$');

double? _cm(String? v) {
  final m = _length.firstMatch(v ?? '');
  final n = double.tryParse(m?[1] ?? '');
  if (m == null || n == null) return null;
  return switch (m[2]) {
    'mm' => n / 10,
    'in' => n * 2.54,
    'pt' => n * 2.54 / 72,
    _ => n,
  };
}

double? _pt(String? v) => switch (_cm(v)) {
  final double cm when cm > 0 => cm * 72 / 2.54,
  _ => null,
};

double? _percentOf(String? v) {
  final n = double.tryParse(_percent.firstMatch(v ?? '')?[1] ?? '');
  return n == null || n <= 0 ? null : n / 100;
}

/// Os parágrafos que não são do texto: o que o motor monta ou repete.
final _notText = RegExp(
  r'^(Heading|Header|Footer|Footnote|Endnote|Index|Contents|Caption|List|'
  r'Figure Index|Table Contents|Table Heading|Frame contents|Addressee|Sender|'
  r'Horizontal Line|Drawing)\b',
);

/// Se [name] é um estilo que se oferece a quem escreve.
bool isWritingStyle(String name) =>
    RegExp(r'^Heading [1-3]$').hasMatch(name) || !_notText.hasMatch(name);

/// Os estilos de um documento.
class OdfStyles {
  OdfStyles(String stylesXml, String contentXml) {
    for (final xml in [stylesXml, contentXml]) {
      for (final m in _face.allMatches(xml)) {
        final a = odfAttrs(m[1]!);
        if (a case {
          'style:name': final String name,
          'svg:font-family': final String family,
        }) {
          _faces[name] = _family(family);
        }
      }
    }
    // Os com nome: os que estão no `office:styles`, e não os automáticos.
    final namedEnd = stylesXml.indexOf('</office:styles>');
    for (final (xml, first) in [(stylesXml, true), (contentXml, false)]) {
      final automatic = (
        xml.indexOf('<office:automatic-styles'),
        xml.indexOf('</office:automatic-styles>'),
      );
      for (final m in _styleDecl.allMatches(xml)) {
        final a = odfAttrs(m[2]!);
        final family = a['style:family'], name = a['style:name'];
        if (family != 'text' && family != 'paragraph') continue;
        if (m[1] != null) {
          if (family == 'paragraph') _base = _lookOf(m[3] ?? '');
          continue;
        }
        if (name == null) continue;
        _raw['$family $name'] = (
          parent: a['style:parent-style-name'],
          automatic: m.start > automatic.$1 && m.start < automatic.$2,
          look: _lookOf(m[3] ?? ''),
        );
        if (first && family == 'paragraph' && m.start < namedEnd) {
          _named.add(name);
        }
      }
      for (final m in _listDecl.allMatches(xml)) {
        final name = odfAttrs(m[1]!)['style:name'];
        if (name == null) continue;
        _numbered[name] = {
          for (final l in _listLevel.allMatches(m[2]!))
            if (l[1] == 'number')
              if (odfAttrs(l[2]!) case final a
                  when (a['style:num-format'] ?? '').isNotEmpty)
                int.tryParse(a['text:level'] ?? '') ?? 1,
        };
      }
    }
  }

  static String _family(String raw) =>
      odfUnescape(raw).replaceAll(RegExp('^[\'"]|[\'"]\$'), '').trim();

  TextLook _lookOf(String body) {
    final t = odfAttrs(_textProps.firstMatch(body)?[1] ?? '');
    final p = odfAttrs(_paraProps.firstMatch(body)?[1] ?? '');
    bool? line(String? v) => v == null ? null : v != 'none';
    final size = _pt(t['fo:font-size']);
    return TextLook(
      bold: switch (t['fo:font-weight']) {
        null => null,
        'bold' => true,
        final w => (int.tryParse(w) ?? 400) >= 600,
      },
      italic: switch (t['fo:font-style']) {
        null => null,
        final s => s != 'normal',
      },
      underline: line(t['style:text-underline-style']),
      strike: line(t['style:text-line-through-style']),
      font: switch ((t['style:font-name'], t['fo:font-family'])) {
        (final String n, _) when _faces[n] != null => _faces[n],
        (_, final String f) => _family(f),
        (final String n, _) => n,
        _ => null,
      },
      size: size,
      color: int.tryParse(
        _hex.firstMatch(t['fo:color'] ?? '')?[1] ?? '',
        radix: 16,
      ),
      align: switch (p['fo:text-align']) {
        null => null,
        'center' => BlockAlign.center,
        'end' || 'right' => BlockAlign.end,
        'justify' => BlockAlign.justify,
        _ => BlockAlign.start,
      },
      indent: _cm(p['fo:text-indent']),
      left: _cm(p['fo:margin-left']),
      top: _cm(p['fo:margin-top']),
      bottom: _cm(p['fo:margin-bottom']),
      line: _percentOf(p['fo:line-height']),
    );
  }

  final _faces = <String, String>{};
  final _raw = <String, ({String? parent, bool automatic, TextLook look})>{};
  final _done = <String, TextLook>{};
  final _numbered = <String, Set<int>>{};
  final _named = <String>[];
  TextLook _base = const TextLook();

  /// A cara do estilo [name], com a dos pais.
  TextLook look(String family, String? name, [int depth = 0]) {
    final end = family == 'paragraph' ? _base : const TextLook();
    if (name == null || depth > 20) return end;
    final key = '$family $name';
    final known = _done[key];
    if (known != null) return known;
    final s = _raw[key];
    if (s == null) return end;
    return _done[key] = s.look.over(look(family, s.parent, depth + 1));
  }

  /// O nome do estilo com nome de um parágrafo, e não o do automático que a
  /// formatação direta cria.
  String paragraphName(String? name) {
    final s = _raw['paragraph $name'];
    final named = s != null && s.automatic ? s.parent : name;
    return named == null ? '' : odfUnescape(decodeStyleName(named));
  }

  bool isNumbered(String? list, int level) =>
      _numbered[list]?.contains(level) ?? false;

  /// Os estilos de parágrafo com nome, na ordem do documento.
  List<NamedStyle> get paragraphStyles => [
    for (final n in _named)
      (name: decodeStyleName(n), look: look('paragraph', n)),
  ];
}
