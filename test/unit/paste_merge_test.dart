// O colar que mescla (D-151): do HTML só saem os parágrafos e as marcas.
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/document/paste_merge.dart';
import 'package:psito_quill/src/document/paste_plan.dart';
import 'package:psito_quill/src/document/system_clipboard.dart';
import 'package:psito_quill/src/kit/lok/quill_macros.dart';

/// `um *dois* _três_`: as marcas à vista. b, i, u, s antes do trecho.
String show(List<MergeRun> p) => [
  for (final r in p)
    r.marks == 0
        ? r.text
        : '[${r.marks & mergeBold != 0 ? 'b' : ''}'
              '${r.marks & mergeItalic != 0 ? 'i' : ''}'
              '${r.marks & mergeUnderline != 0 ? 'u' : ''}'
              '${r.marks & mergeStrike != 0 ? 's' : ''}:${r.text}]',
].join();

List<String> read(String html) => mergeParagraphs(html).map(show).toList();

void main() {
  test('As tags: negrito, itálico, sublinhado e riscado, também juntos', () {
    expect(
      read(
        '<h1>Título</h1><p>Um <b>dois <i>três</i></b> <em>quatro</em>, '
        '<u>cinco</u> e <s>seis</s>.</p>',
      ),
      ['Título', 'Um [b:dois ][bi:três] [i:quatro], [u:cinco] e [s:seis].'],
    );
  });

  test('O Google Docs: o <b> de peso normal em volta, os pesos no style, e o '
      '<br> solto entre os parágrafos', () {
    expect(
      read(
        '<meta charset="utf-8"><b style="font-weight:normal;" id="docs-x">'
        '<p dir="ltr"><span style="font-size:11pt;font-weight:400;'
        'text-decoration:none">Ela </span><span style="font-weight:700;'
        'font-style:italic">correu</span></p><br>'
        '<p><span style="font-weight:400;">Fim.</span></p></b>'
        '<br class="Apple-interchange-newline">',
      ),
      ['Ela [bi:correu]', 'Fim.'],
    );
  });

  test('O LibreOffice: o cabeçalho e o CSS saem, o parágrafo vazio fica, e a '
      'nota de rodapé não vira texto', () {
    expect(
      read(
        '<!DOCTYPE html>\n<html><head><title>x</title><style>p { color: red }'
        '</style></head>\n<body><p class="western">Com nota<a class='
        '"sdfootnoteanc" name="a" href="#b"><sup>1</sup></a> aqui.</p>\n'
        '<p><br/>\n\n</p>\n<ol>\n\t<li><p>item</p></li>\n</ol>\n'
        '<div id="sdfootnote1"><p>a nota</p></div></body></html>',
      ),
      ['Com nota aqui.', '', 'item'],
    );
  });

  test('Os espaços do código são um só; a quebra de linha e os acentos '
      'ficam', () {
    expect(
      read(
        '<p>\n  Um\n  <b> dois</b> &ldquo;n&atilde;o&rdquo; &#8212; '
        '&amp;lt; &nope;<br>embaixo </p>',
      ),
      ['Um [b:dois] “não” — &lt; &nope;\nembaixo'],
    );
  });

  test('Um HTML estragado não quebra, e o código não vira texto', () {
    expect(
      read(
        '</p><b>a < b</i><script>alert("x")</script><p x=">">c'
        '<!-- fora -->',
      ),
      ['[b:a < b]', '[b:c]'],
    );
    expect(read('&#0;&#xD800;&#99999999999;a'), ['a']);
    expect(read(''), isEmpty);
    expect(read('<img src="data:x">'), isEmpty);
  });

  test('O que vai à macro: os campos, as marcas e o texto em hexadecimal', () {
    final ops = mergeOps(
      mergeParagraphs('<p>a<b>b</b></p><p><br></p><p>c</p>'),
    );
    expect(ops, ';;;;0:0061;1:0062|;;;|;;;;0:0063');
    expect(() => quillMacro('ColarMesclado', [MacroOps(ops)]), returnsNormally);
  });

  group('mergeActionFor', () {
    test('A cópia do Quill e o HTML de fora mesclam', () {
      expect(
        mergeActionFor(const QuillCopy('', html: '<p>a</p>')),
        isA<PasteMerged>(),
      );
      expect(
        mergeActionFor(const ForeignRich('text/html', '<p>a</p>')),
        isA<PasteMerged>(),
      );
    });

    test('Só uma imagem entra como no Ctrl+V; o texto, como texto; o RTF '
        'não é lido', () {
      expect(
        mergeActionFor(const QuillCopy('', html: '<p><img src="data:"></p>')),
        isA<PasteQuillCopy>(),
      );
      expect(mergeActionFor(const ForeignText('a')), isA<PastePlain>());
      expect(mergeActionFor(const EmptyClipboard()), isA<PasteNothing>());
      expect(mergeActionFor(const ForeignRich('text/rtf', r'{\rtf}')), isNull);
    });
  });
}
