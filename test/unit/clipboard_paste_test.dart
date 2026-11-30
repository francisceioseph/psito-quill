// Copiar e colar pela área do sistema (C3, M1, M2, D-099): o dono decide,
// não o texto. O kit falso simula a área com a regra do plugin, e o
// controlador usa o adaptador de verdade (KitSystemClipboard) sobre ele.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/system_clipboard.dart';
import 'package:psito_quill/src/kit/fake/fake_quill_kit.dart';
import 'package:psito_quill/src/kit/lok/quill_macros.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';

void main() {
  late FakeQuillKit kit;
  late DocumentController doc;

  setUp(() {
    kit = FakeQuillKit();
    doc = DocumentController(kit)..start();
    doc.open('/a.odt');
  });
  tearDown(() => doc.dispose());

  void select(String text) => kit
    ..selectedText = text
    ..emit(const SelectionChanged([Rect.fromLTWH(0, 0, 10, 10)]));

  group('copiar', () {
    test('Dado um texto selecionado, quando copio, então a macro Copiar roda '
        'e a área do sistema passa a ser do Quill', () {
      select('trecho');
      doc.copy();
      expect(kit.unoCommands, [quillMacro('Copiar')]);
      expect(kit.clipboardOwner, ClipboardOrigin.quill);
      expect(kit.clipboardQuillHtml, '<p>trecho</p>');
    });

    test('Dado um texto selecionado, quando recorto, então a área é lida '
        'antes do corte', () {
      kit.text = 'um trecho';
      select('trecho');
      kit.holdClipboard = true;
      doc.cut();
      expect(kit.unoCommands, [quillMacro('Copiar'), '.uno:Delete']);
      kit.releaseClipboard();
      expect(kit.clipboardOwner, ClipboardOrigin.quill);
    });

    test('Dado que outro pede a seleção (requestTextSelection), então a '
        'área do sistema não muda (o defeito 3)', () {
      kit.setForeignClipboard(text: 'de fora');
      select('trecho');
      kit.requestTextSelection();
      expect(kit.clipboardOwner, ClipboardOrigin.foreign);
      expect(kit.clipboardCopies, 0);
    });
  });

  group('colar', () {
    test('Dado que copiei no Quill, quando colo, então a macro Colar '
        'roda', () async {
      select('trecho');
      doc.copy();
      await doc.paste();
      expect(kit.unoCommands.last, quillMacro('Colar'));
      expect(kit.pasted, isEmpty);
      expect(kit.pastedData, isEmpty);
    });

    test('Dado que copiei no Quill e depois outro programa copiou o mesmo '
        'texto, quando colo, então cola o de fora (o defeito 1)', () async {
      select('Capítulo 1');
      doc.copy();
      kit.setForeignClipboard(
        text: 'Capítulo 1',
        rich: '<p><b>Capítulo 1</b></p>',
      );
      await doc.paste();
      expect(kit.unoCommands, isNot(contains(quillMacro('Colar'))));
      expect(kit.pastedData, [('text/html', '<p><b>Capítulo 1</b></p>')]);
    });

    test('Dado que copio e colo sem esperar, quando o motor responde, então '
        'cola a cópia nova (o defeito 2)', () async {
      kit.setForeignClipboard(text: 'cópia velha');
      select('cópia nova');
      kit.holdClipboard = true; // o motor ainda não leu a seleção
      doc.copy();
      final colando = doc.paste();
      kit.releaseClipboard();
      await colando;
      expect(kit.pasted, isEmpty, reason: 'não a cópia velha');
      expect(kit.unoCommands.last, quillMacro('Colar'));
    });

    test('Dado um HTML de fora com um <img src="https://…">, quando colo, '
        'então o kit recebe o text/html sem o src remoto', () async {
      kit.setForeignClipboard(
        text: 'A imagem',
        rich: '<p>A <b>imagem</b> <img src="https://exemplo.com/x.png"></p>',
      );
      await doc.paste();
      final (mime, data) = kit.pastedData.single;
      expect(mime, 'text/html');
      expect(data, contains('<b>imagem</b>'));
      expect(data, isNot(contains('exemplo.com')));
    });

    test('Dado um HTML de fora, quando colo só o texto, então o kit recebe '
        'o text/plain', () async {
      kit.setForeignClipboard(text: 'um\r\ndois', rich: '<p>um</p><p>dois</p>');
      await doc.pastePlain();
      expect(kit.pasted, ['um\ndois']);
      expect(kit.pastedData, isEmpty);
    });

    test('Dado que copiei no Quill, quando colo só o texto, então o kit '
        'recebe o texto, e a macro não roda', () async {
      select('trecho');
      doc.copy();
      await doc.pastePlain();
      expect(kit.pasted, ['trecho']);
      expect(kit.unoCommands, isNot(contains(quillMacro('Colar'))));
    });

    test('Dada só uma imagem selecionada (o texto vazio), quando copio e '
        'colo, então a macro Colar roda (o defeito 4)', () async {
      kit
        ..selectedText = ''
        ..selectionHtml = '<img src="data:image/png;base64,AA==">'
        ..emit(const GraphicSelected(Rect.fromLTWH(100, 100, 600, 600)));
      expect(doc.hasSelection, isFalse, reason: 'só a imagem');
      doc.copy();
      expect(kit.clipboardOwner, ClipboardOrigin.quill);
      await doc.paste();
      expect(kit.unoCommands, [quillMacro('Copiar'), quillMacro('Colar')]);
    });

    test('Dada a área vazia, quando colo, então nada vai ao motor e o '
        'documento não fica modificado', () async {
      await doc.paste();
      await doc.pastePlain();
      expect(kit.unoCommands, isEmpty);
      expect(kit.pasted, isEmpty);
      expect(kit.pastedData, isEmpty);
      expect(doc.modified, isFalse);
    });

    test('Dado o documento só para leitura ou na Leitura, quando colo (as '
        'duas formas), então nada acontece', () async {
      kit.setForeignClipboard(text: 'de fora', rich: '<p>de fora</p>');
      doc.open('/b.odt', lockOwner: 'maria');
      await doc.paste();
      await doc.pastePlain();
      doc
        ..open('/c.odt')
        ..reading = true;
      await doc.paste();
      await doc.pastePlain();
      expect(kit.pasted, isEmpty);
      expect(kit.pastedData, isEmpty);
    });

    test('Dados dois colares seguidos, quando as respostas chegam, então '
        'cada colar recebe a sua (a fila de Completers)', () async {
      kit
        ..setForeignClipboard(text: 'primeiro')
        ..holdClipboard = true;
      final um = doc.paste();
      kit.setForeignClipboard(text: 'segundo'); // espera na fila também
      final dois = doc.paste();
      kit.releaseClipboard();
      await Future.wait([um, dois]);
      expect(kit.pasted, ['primeiro', 'segundo']);
    });
  });

  group('KitSystemClipboard', () {
    test(
      'Dado o motor desligado, quando leio, então vem vazio na hora',
      () async {
        kit.clipboardAvailable = false;
        final area = KitSystemClipboard(kit);
        expect(await area.read(rich: true), isA<EmptyClipboard>());
        area.dispose();
      },
    );

    test(
      'Dado um dono que não responde, quando leio, então vem vazio no '
      'tempo-limite, e a resposta atrasada não vai ao pedido seguinte',
      () async {
        final area = KitSystemClipboard(
          kit,
          timeout: const Duration(milliseconds: 20),
        );
        kit
          ..setForeignClipboard(text: 'atrasado')
          ..holdClipboard = true;
        expect(await area.read(rich: false), isA<EmptyClipboard>());
        kit.setForeignClipboard(text: 'em dia'); // na fila, depois da leitura
        final segundo = area.read(rich: false);
        kit.releaseClipboard(); // a atrasada e a em dia, na ordem
        expect(
          await segundo,
          isA<ForeignText>().having((t) => t.text, 'text', 'em dia'),
        );
        area.dispose();
      },
    );

    test('Dado um pedido sem resposta, quando o adaptador é descartado (o '
        'motor desligou), então ele responde vazio', () async {
      final area = KitSystemClipboard(kit);
      kit.holdClipboard = true;
      final lendo = area.read(rich: true);
      area.dispose();
      expect(await lendo, isA<EmptyClipboard>());
    });
  });
}
