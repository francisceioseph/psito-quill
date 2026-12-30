// A página do Quill (site/, D-163) promete não ter rastreadores: nada nela se carrega de
// fora. E o tool/build-site.sh põe as versões sem deixar marca para trás.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final pages = [File('site/index.html'), File('site/android/index.html')];

  test('nada se carrega de fora', () {
    // Um <a> pode sair da página; o que o navegador busca sozinho, não.
    final loads = RegExp(
      r'''<(?:img|script|link|iframe|source|video|audio)\b[^>]*?\b(?:src|href|srcset)="([^"]*)"''',
    );
    for (final page in pages) {
      final html = page.readAsStringSync();
      final urls = [for (final m in loads.allMatches(html)) m[1]!];
      expect(urls, isNotEmpty);
      for (final url in urls) {
        expect(url, isNot(contains('//')), reason: page.path);
        final file = File('${page.parent.path}/$url');
        expect(file.existsSync(), isTrue, reason: '${page.path}: $url');
      }
    }
    final css = File('site/pagina.css').readAsStringSync();
    expect(css, isNot(contains('@import')));
    for (final m in RegExp(r'url\(([^)]*)\)').allMatches(css)) {
      expect(File('site/${m[1]}').existsSync(), isTrue, reason: m[1]);
    }
    final js = File('site/pagina.js').readAsStringSync();
    for (final s in ['fetch(', 'http', 'cookie', 'Storage', 'sendBeacon']) {
      expect(js, isNot(contains(s)));
    }
  });

  test('toda imagem tem alt, e toda âncora tem destino', () {
    final html = pages.first.readAsStringSync();
    for (final m in RegExp('<img[^>]*>').allMatches(html)) {
      expect(m[0], contains(' alt="'));
    }
    for (final m in RegExp('href="#([^"]+)"').allMatches(html)) {
      expect(html, contains('id="${m[1]}"'));
    }
    for (final m in RegExp('data-mostra="([^"]+)"').allMatches(html)) {
      expect(html, contains('id="${m[1]}"'));
    }
  });

  test('o script põe as versões, e recusa uma inválida', () {
    final out = Directory.systemTemp.createTempSync('quill-site-');
    addTearDown(() => out.deleteSync(recursive: true));
    ProcessResult build(String version) => Process.runSync(
      'tool/build-site.sh',
      [out.path, version, '4.5.6', '38167130'],
    );
    expect(build('1.2.3').exitCode, 0);
    final html = File('${out.path}/index.html').readAsStringSync();
    expect(html, contains('Versão 1.2.3.'));
    expect(html, contains('/bolso-v4.5.6/quill-de-bolso-4.5.6.apk'));
    expect(html, contains('(38 MB)'));
    expect(
      File('${out.path}/android/index.html').readAsStringSync(),
      contains('url=https://github.com/'),
    );
    expect(build('').exitCode, isNot(0));
    expect(build('1.2|x').exitCode, isNot(0));
  });
}
