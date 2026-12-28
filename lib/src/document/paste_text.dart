// As regras de texto do colar de fora (C3, D-099). Puras, sem o motor.

/// Os elementos que saem com tudo o que têm dentro: rodam código, trazem
/// CSS (que pode ter `@import` e `url()`) ou carregam outro documento.
const _blockTags =
    'script|style|iframe|object|applet|frameset|noscript|video|audio|svg|template';

/// Os elementos sem fim que buscam alguma coisa (`<base>` faria um endereço
/// relativo virar remoto).
const _voidTags = 'link|base|embed|frame|source|track';

/// Os atributos que fazem o leitor de HTML buscar um arquivo.
const _fetchAttributes = 'src|srcset|background|poster|lowsrc|dynsrc|data';

final _blockElement = RegExp(
  '<($_blockTags)\\b[\\s\\S]*?</\\1\\s*>',
  caseSensitive: false,
);
final _unclosedBlock = RegExp(
  '<($_blockTags)\\b[\\s\\S]*\$',
  caseSensitive: false,
);
final _voidElement = RegExp(
  '<($_voidTags)\\b(?:[^>"\']|"[^"]*"|\'[^\']*\')*>',
  caseSensitive: false,
);

/// Uma tag de abertura, com os valores entre aspas inteiros (um `>` dentro
/// de um `alt` não a corta).
final _openTag = RegExp('<[a-zA-Z][^\\s/>]*(?:[^>"\']|"[^"]*"|\'[^\']*\')*>');
final _fetchAttribute = RegExp(
  '\\s($_fetchAttributes)\\s*=\\s*("[^"]*"|\'[^\']*\'|[^\\s>]+)',
  caseSensitive: false,
);
final _cssUrl = RegExp(r'url\(([^)]*)\)', caseSensitive: false);

/// O HTML de fora sem nada que faça o motor buscar a rede, com a formatação
/// intacta. Por quê: o filtro HTML do LibreOffice busca as imagens
/// remotas ao colar (a sonda c3-rede: 5 pedidos por uma `<img>`), e o Quill
/// não acessa a rede (CLAUDE.md). Ficam as imagens embutidas (`data:`), que
/// é como o próprio LibreOffice põe uma imagem na área.
String sanitizePastedHtml(String html) {
  var out = html.replaceAll(_blockElement, '').replaceAll(_voidElement, '');
  out = out.replaceFirst(_unclosedBlock, '');
  return out.replaceAllMapped(_openTag, (m) => _cleanTag(m[0]!));
}

String _cleanTag(String tag) => tag
    .replaceAllMapped(
      _fetchAttribute,
      (m) => _isEmbedded(m[2]!) && m[1]!.toLowerCase() != 'srcset' ? m[0]! : '',
    )
    .replaceAllMapped(_cssUrl, (m) => _isEmbedded(m[1]!) ? m[0]! : 'none');

/// Um valor embutido no próprio HTML (`data:`), que não busca nada. Tudo o
/// mais (`http`, `//host`, relativo, `file:`) sai: na dúvida, sai.
bool _isEmbedded(String value) {
  final v = value
      .replaceAll('&quot;', '')
      .replaceAll('&#39;', '')
      .replaceAll(RegExp('["\']'), '')
      .trim()
      .toLowerCase();
  return v.startsWith('data:');
}

final _invisible = RegExp(
  '[\u200B\uFEFF]|&(?:#(?:8203|65279|x200b|xfeff)|ZeroWidthSpace);',
  caseSensitive: false,
);

/// [text] (ou o HTML) sem os espaços de largura zero que as páginas e os
/// chats deixam no meio (D-153): ninguém os vê, e uma busca não acha a
/// palavra. Os que ligam ou separam letras (U+200C, U+200D) ficam: um emoji e
/// outras escritas precisam deles.
String stripInvisible(String text) => text.replaceAll(_invisible, '');

/// As quebras do Windows (`\r\n`) e do Mac antigo (`\r`) viram `\n`. Por
/// quê: o `paste` de texto do LibreOffice só parte no `\n`, e o `\r` ficava
/// no fim de cada parágrafo, ou juntava tudo num só (a sonda c3-texto).
String normalizeNewlines(String text) =>
    text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
