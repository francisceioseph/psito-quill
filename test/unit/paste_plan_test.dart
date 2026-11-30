// A decisão do colar (C3, M1, M2, D-099): pelo dono da área do sistema, não
// pelo texto. As oito células da tabela do desenho (docs/AJUSTES-ETAPA3.md).
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/document/paste_plan.dart';
import 'package:psito_quill/src/document/system_clipboard.dart';

void main() {
  const html = '<p>A <b>b</b> <img src="https://exemplo.com/x.png"></p>';

  group('Ctrl+V (com a formatação)', () {
    test('Dada uma cópia do Quill, então cola pela macro Colar', () {
      expect(
        pasteActionFor(const QuillCopy('trecho'), plainOnly: false),
        isA<PasteQuillCopy>(),
      );
    });

    test('Dada uma cópia do Quill só com uma imagem (o texto vazio), então '
        'cola pela macro Colar (o defeito 4)', () {
      expect(
        pasteActionFor(const QuillCopy(''), plainOnly: false),
        isA<PasteQuillCopy>(),
      );
    });

    test('Dado um HTML de fora, então cola o HTML limpo', () {
      final a = pasteActionFor(
        const ForeignRich('text/html', html),
        plainOnly: false,
      );
      expect(
        a,
        isA<PasteRich>()
            .having((r) => r.mime, 'mime', 'text/html')
            .having((r) => r.data, 'data', contains('<b>b</b>'))
            .having((r) => r.data, 'data', isNot(contains('exemplo.com'))),
      );
    });

    test('Dado um texto de fora com \\r\\n, então cola o texto com \\n', () {
      expect(
        pasteActionFor(const ForeignText('um\r\ndois'), plainOnly: false),
        isA<PastePlain>().having((p) => p.text, 'text', 'um\ndois'),
      );
    });

    test('Dada a área vazia, então não cola nada', () {
      expect(
        pasteActionFor(const EmptyClipboard(), plainOnly: false),
        isA<PasteNothing>(),
      );
      expect(
        pasteActionFor(const ForeignText(''), plainOnly: false),
        isA<PasteNothing>(),
      );
    });
  });

  group('Ctrl+Shift+V (só o texto)', () {
    test('Dada uma cópia do Quill, então cola o texto, sem a macro', () {
      expect(
        pasteActionFor(const QuillCopy('trecho'), plainOnly: true),
        isA<PastePlain>().having((p) => p.text, 'text', 'trecho'),
      );
    });

    test('Dada uma cópia do Quill sem texto (uma imagem), então não cola '
        'nada', () {
      expect(
        pasteActionFor(const QuillCopy(''), plainOnly: true),
        isA<PasteNothing>(),
      );
    });

    test('Dado um HTML (não acontece: o colar só o texto pede o texto), '
        'então não cola o HTML', () {
      expect(
        pasteActionFor(const ForeignRich('text/html', html), plainOnly: true),
        isA<PasteNothing>(),
      );
    });

    test('Dado um texto de fora, então cola o texto com \\n', () {
      expect(
        pasteActionFor(const ForeignText('um\rdois'), plainOnly: true),
        isA<PastePlain>().having((p) => p.text, 'text', 'um\ndois'),
      );
    });

    test('Dada a área vazia, então não cola nada', () {
      expect(
        pasteActionFor(const EmptyClipboard(), plainOnly: true),
        isA<PasteNothing>(),
      );
    });
  });
}
