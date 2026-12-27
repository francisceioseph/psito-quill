// Só para os testes: a macro `AplicarParagrafos` (D-133) sem o LibreOffice.
// Faz no ODT de mentira o que as linhas das trocas mandam, na ordem
// delas. O motor de verdade se prova no `integration_test`.
import 'dart:convert';

import 'package:psito_quill_book/odt_zip.dart';
import 'package:psito_quill_book/paragraphs.dart';

import 'odt_stub.dart';

/// O nome do estilo automático de um alinhamento por cima do estilo.
String _named(String style, ParaAlign? align) => switch (align) {
  null || ParaAlign.style => style,
  final a => 'QA${a.name}-$style',
}.replaceAll(' ', '_20_');

String _xml(String v) =>
    const HtmlEscape(HtmlEscapeMode.element)
        .convert(v)
        .replaceAll('\n', '<text:line-break/>');

String paraXml(String style, Iterable<ParaRun> runs, {ParaAlign? align}) =>
    '<text:p text:style-name="${_named(style, align)}">'
    '${[for (final r in runs) r.flags == 0 ? _xml(r.text) : '<text:span text:style-name="M${r.flags}">${_xml(r.text)}</text:span>'].join()}'
    '</text:p>';

/// Um documento com o corpo [body] e os estilos dos trechos.
void writeParasOdt(String path, String body) => writeOdtWithContent(
  path,
  '<office:document-content><office:automatic-styles>'
  '${[
    for (var f = 1; f <= ParaRun.allFlags; f++) '<style:style style:name="M$f" style:family="text"><style:text-properties${[if (f & ParaRun.boldFlag != 0) ' fo:font-weight="bold"', if (f & ParaRun.italicFlag != 0) ' fo:font-style="italic"', if (f & ParaRun.underlineFlag != 0) ' style:text-underline-style="solid" style:text-underline-width="auto" style:text-underline-color="font-color"', if (f & ParaRun.strikeFlag != 0) ' style:text-line-through-style="solid" style:text-line-through-type="single"'].join()}/></style:style>',
    for (final m in {for (final m in RegExp(r'"(QA(\w+)-([^"]+))"').allMatches(body)) m[1]!: m}.values) '<style:style style:name="${m[1]}" style:family="paragraph" style:parent-style-name="${m[3]}"><style:paragraph-properties fo:text-align="${m[2]}"/></style:style>',
  ].join()}'
  '</office:automatic-styles><office:body><office:text>$body'
  '</office:text></office:body></office:document-content>',
);

String _hex(String h) => String.fromCharCodes([
  for (var i = 0; i + 4 <= h.length; i += 4)
    int.parse(h.substring(i, i + 4), radix: 16),
]);

const _aligns = {
  'e': ParaAlign.style,
  '0': ParaAlign.start,
  '1': ParaAlign.end,
  '2': ParaAlign.justify,
  '3': ParaAlign.center,
};

final _element = RegExp(r'<text:p\b[^>]*?(?:/>|>[\s\S]*?</text:p>)');

/// Aplica as trocas de [command] (a macro) em [source] e grava em [target].
/// Só entende um corpo de parágrafos, um depois do outro.
void applyOpsLikeEngine(String source, String target, String command) {
  final ops = RegExp(r'"([^"]*)"').firstMatch(command)![1]!;
  final xml = readOdtContent(source)!;
  final from = xml.indexOf('>', xml.indexOf('<office:text')) + 1;
  final to = xml.lastIndexOf('</office:text>');
  final paras = [
    for (final m in _element.allMatches(xml.substring(from, to))) m[0]!,
  ];
  final doc = parseParagraphs(xml);
  for (final line in ops.split('|')) {
    if (line.isEmpty) continue;
    final v = line.split(';');
    final i = int.parse(v[1]);
    final runs = [
      for (final r in v.skip(4))
        ParaRun.of(
          _hex(r.substring(r.indexOf(':') + 1)),
          int.parse(r.substring(0, r.indexOf(':')), radix: 16),
        ),
    ];
    final align = v[0] == 'D' ? null : _aligns[v[3]];
    switch (v[0]) {
      case 'T':
        final style = _hex(v[2]), was = doc.paras[i];
        paras[i] = style.isEmpty
            ? paraXml(was.style, runs, align: align ?? was.align)
            : paraXml(style, runs, align: align);
      case 'I':
        paras.insert(i + 1, paraXml(_hex(v[2]), runs, align: align));
      case 'D':
        paras.removeAt(i);
    }
  }
  writeParasOdt(target, paras.join());
}
