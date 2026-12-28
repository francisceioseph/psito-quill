// As regras de texto do colar de fora (C3, D-099): o HTML limpo, para o
// motor não buscar nada na rede (a sonda c3-rede: 5 pedidos por uma
// <img src="http://…">), e as quebras de linha do Windows e do Mac antigo
// (a sonda c3-texto: o \r ficava no parágrafo, ou juntava tudo num só).
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/document/paste_text.dart';

void main() {
  group('sanitizePastedHtml', () {
    test('Dado um <img src="http://…">, quando limpo, então o src sai', () {
      final out = sanitizePastedHtml(
        '<p>A <img src="http://127.0.0.1:8765/x.png" alt="x"> fim.</p>',
      );
      expect(out, isNot(contains('127.0.0.1')));
      expect(out, contains('alt="x"'));
      expect(out, contains('<p>A '));
    });

    test('Dado um <img> com data:, quando limpo, então ele fica', () {
      const img = '<img src="data:image/png;base64,iVBORw0KGgo=">';
      expect(sanitizePastedHtml('<p>$img</p>'), contains(img));
    });

    test('Dados https, ftp e //host, quando limpo, então todos saem', () {
      for (final url in [
        'https://exemplo.com/a.png',
        'ftp://exemplo.com/a.png',
        '//exemplo.com/a.png',
        ' http://exemplo.com/a.png',
      ]) {
        expect(
          sanitizePastedHtml('<img src="$url">'),
          isNot(contains('exemplo.com')),
          reason: url,
        );
      }
    });

    test('Dadas maiúsculas, aspas simples e sem aspas, quando limpo, '
        'então o src sai do mesmo jeito', () {
      for (final tag in [
        '<IMG SRC="http://exemplo.com/a.png">',
        "<img src='http://exemplo.com/a.png'>",
        '<img src=http://exemplo.com/a.png>',
        '<img alt="a > b" src="http://exemplo.com/a.png">',
      ]) {
        expect(
          sanitizePastedHtml(tag),
          isNot(contains('exemplo.com')),
          reason: tag,
        );
      }
    });

    test('Dado um srcset, quando limpo, então ele sai', () {
      final out = sanitizePastedHtml(
        '<img src="data:image/png;base64,AA==" '
        'srcset="https://exemplo.com/a.png 2x, https://exemplo.com/b.png 3x">',
      );
      expect(out, isNot(contains('exemplo.com')));
      expect(out, contains('data:image/png'));
    });

    test('Dado um url() remoto no CSS, quando limpo, então ele sai', () {
      for (final style in [
        'background:url(http://exemplo.com/a.png)',
        "background-image: URL('https://exemplo.com/a.png')",
        'background:url(&quot;//exemplo.com/a.png&quot;)',
      ]) {
        final out = sanitizePastedHtml('<p style="$style">x</p>');
        expect(out, isNot(contains('exemplo.com')), reason: style);
        expect(out, contains('>x</p>'), reason: style);
      }
      expect(
        sanitizePastedHtml(
          '<p style="background:url(data:image/png;base64,AA==)">x</p>',
        ),
        contains('data:image/png'),
      );
    });

    test('Dados outros atributos que buscam (background, poster), quando '
        'limpo, então eles saem', () {
      final out = sanitizePastedHtml(
        '<table background="http://exemplo.com/f.png"><tr><td '
        "BACKGROUND='https://exemplo.com/g.png'>x</td></tr></table>"
        '<video poster="http://exemplo.com/p.png"></video>',
      );
      expect(out, isNot(contains('exemplo.com')));
      expect(out, contains('>x</td>'));
    });

    test('Dados <script>, <style>, <link>, <iframe>, <object> e <base>, '
        'quando limpo, então eles somem com o conteúdo', () {
      final out = sanitizePastedHtml(
        '<html><head><base href="http://exemplo.com/">'
        '<link rel="stylesheet" href="http://exemplo.com/a.css">'
        '<style>@import url(http://exemplo.com/b.css); p{color:red}</style>'
        '<SCRIPT type="text/javascript">fetch("http://exemplo.com")</SCRIPT>'
        '</head><body><p>texto</p>'
        '<iframe src="http://exemplo.com/i"></iframe>'
        '<object data="http://exemplo.com/o.swf"><p>dentro</p></object>'
        '<embed src="http://exemplo.com/e.swf">'
        '</body></html>',
      );
      expect(out, isNot(contains('exemplo.com')));
      expect(out, isNot(contains('fetch')));
      expect(out, isNot(contains('color:red')));
      expect(out, isNot(contains('dentro')));
      expect(out, contains('<p>texto</p>'));
    });

    test('Dado um <style> sem fim, quando limpo, então o resto sai', () {
      final out = sanitizePastedHtml(
        '<p>antes</p><style>@import url(http://exemplo.com/b.css);',
      );
      expect(out, '<p>antes</p>');
    });

    test('Dados o negrito, o título, a lista e um link, quando limpo, então '
        'a formatação fica igual', () {
      const html =
          '<html><head><meta http-equiv="content-type" '
          'content="text/html; charset=utf-8"/></head><body>'
          '<h1>Capítulo Um</h1>'
          '<p>Com <b>negrito</b> e <span style="font-weight:bold">mais'
          '</span>.</p>'
          '<ul><li><p>Item</p></li></ul>'
          '<p><a href="https://exemplo.com">um link</a></p>'
          '</body></html>';
      expect(
        sanitizePastedHtml(html),
        html,
        reason: 'o link (href) não busca nada: fica',
      );
    });
  });

  group('normalizeNewlines', () {
    test(r'Dados \r\n, \r e \n misturados, quando normalizo, então só \n', () {
      expect(
        normalizeNewlines('um\r\ndois\rtrês\nquatro'),
        'um\ndois\ntrês\nquatro',
      );
      expect(normalizeNewlines('a\r\n\r\nb'), 'a\n\nb');
      expect(normalizeNewlines(''), '');
      expect(normalizeNewlines('sem quebra'), 'sem quebra');
    });
  });

  group('stripInvisible (D-153)', () {
    test('Dado um texto com espaços de largura zero, quando limpo, então só '
        'eles saem', () {
      expect(
        stripInvisible('Ma\u200Brta\uFEFF riu\u00A0alto.'),
        'Marta riu\u00A0alto.',
      );
      expect(
        stripInvisible('<p>Ma&#8203;r&#x200B;t&ZeroWidthSpace;a &amp; Jay</p>'),
        '<p>Marta &amp; Jay</p>',
      );
    });

    test('Dado um emoji de várias partes, então ele fica inteiro', () {
      const family = '👨\u200D👩\u200D👧';
      expect(stripInvisible(family), family);
    });
  });
}
