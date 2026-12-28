// Só para os testes: a macro `AplicarParagrafos` (D-133) sem o LibreOffice.
// Faz no ODT de mentira o que as linhas das trocas mandam, na ordem
// delas. O motor de verdade se prova no `integration_test`.
import 'dart:convert';

import 'package:psito_quill_book/odt_zip.dart';
import 'package:psito_quill_book/paragraphs.dart';

import 'odt_stub.dart';

const _look = ['', 'B', 'I', 'BI'];

String _xml(String v) =>
    const HtmlEscape(HtmlEscapeMode.element)
        .convert(v)
        .replaceAll('\n', '<text:line-break/>');

String paraXml(String style, Iterable<ParaRun> runs) =>
    '<text:p text:style-name="${style.replaceAll(' ', '_20_')}">'
    '${[for (final r in runs) r.flags == 0 ? _xml(r.text) : '<text:span text:style-name="${_look[r.flags]}">${_xml(r.text)}</text:span>'].join()}'
    '</text:p>';

/// Um documento com o corpo [body] e os estilos dos trechos.
void writeParasOdt(String path, String body) => writeOdtWithContent(
  path,
  '<office:document-content><office:automatic-styles>'
  '${[
    for (final (n, b, i) in [('B', true, false), ('I', false, true), ('BI', true, true)]) '<style:style style:name="$n" style:family="text"><style:text-properties${b ? ' fo:font-weight="bold"' : ''}${i ? ' fo:font-style="italic"' : ''}/></style:style>',
  ].join()}'
  '</office:automatic-styles><office:body><office:text>$body'
  '</office:text></office:body></office:document-content>',
);

String _hex(String h) => String.fromCharCodes([
  for (var i = 0; i + 4 <= h.length; i += 4)
    int.parse(h.substring(i, i + 4), radix: 16),
]);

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
      for (final r in v.skip(3))
        if (int.parse(r.substring(0, r.indexOf(':'))) case final f)
          ParaRun(
            _hex(r.substring(r.indexOf(':') + 1)),
            bold: f & 1 != 0,
            italic: f & 2 != 0,
          ),
    ];
    switch (v[0]) {
      case 'T':
        final style = _hex(v[2]);
        paras[i] = paraXml(style.isEmpty ? doc.paras[i].style : style, runs);
      case 'I':
        paras.insert(i + 1, paraXml(_hex(v[2]), runs));
      case 'D':
        paras.removeAt(i);
    }
  }
  writeParasOdt(target, paras.join());
}
