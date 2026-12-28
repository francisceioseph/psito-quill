// As opções de colar (M3, D-101): depois de um colar que tinha duas formas
// (com a formatação, ou só o texto), o controlador lembra só a forma
// (`lastPaste`), nunca o conteúdo. A troca é o Ctrl+Z do motor (o undo()
// com o Repair), conferido pelo topo do desfazer (a sonda m3-desfazer), e o
// colar de novo, lendo a área outra vez. A escolha some na primeira ação da
// pessoa (o userKit), ao trocar de aba e ao perder o foco da janela.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/document/paste_plan.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/kit/fake/fake_quill_kit.dart';
import 'package:psito_quill/src/kit/lok/quill_macros.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';

void main() {
  late FakeQuillKit kit;
  late DocumentController doc;

  setUp(() async {
    kit = FakeQuillKit();
    doc = DocumentController(kit)..start();
    doc.open('/a.odt');
    await pumpEventQueue();
  });
  tearDown(() => doc.dispose());

  const html = '<p>Poeira na estrada de <b>Dustland</b>.</p>';
  const text = 'Poeira na estrada de Dustland.';

  /// O motor responde (a leitura da área, o cursor, a lista do desfazer).
  Future<void> settle() => pumpEventQueue();

  Future<void> pasteHtml() async {
    kit.setForeignClipboard(text: text, rich: html);
    await doc.paste();
    await settle();
  }

  bool sentUndo() => kit.unoCommands.contains('.uno:Undo');

  test('Dado um HTML na área, quando aperto Ctrl+V, então a escolha fica '
      'lembrada com "Manter a formatação", no cursor de depois do '
      'colar', () async {
    await pasteHtml();
    expect(kit.pastedData, hasLength(1));
    final last = doc.lastPaste;
    expect(last, isNotNull);
    expect(last!.form, PasteForm.keep);
    expect(last.at, doc.cursor);
    expect(last.at, isNot(Rect.zero));
  });

  test('Dada a escolha na tela, quando digito uma letra, então ela some, e o '
      'motor não recebe Undo', () async {
    await pasteHtml();
    doc.insertText('a');
    expect(doc.lastPaste, isNull);
    expect(await doc.repasteAs(PasteForm.text), isFalse);
    expect(sentUndo(), isFalse);
  });

  test('Dada a escolha na tela, quando escolho "Só o texto", então o kit '
      'recebe o .uno:Undo e depois o pasteText com o texto da área', () async {
    await pasteHtml();
    kit.unoCommands.clear();
    expect(await doc.repasteAs(PasteForm.text), isTrue);
    await settle();
    expect(kit.unoCommands, ['.uno:Undo']);
    expect(kit.unoArgs.single, contains('"Repair"'));
    expect(kit.pasted, [text]);
    expect(kit.text, isNot(contains('[text/html]')));
    // O colar novo também tem as duas formas: a escolha continua, com a
    // outra marcada.
    expect(doc.lastPaste?.form, PasteForm.text);
  });

  test('Dada a cópia do Quill (a macro Colar), quando escolho "Só o texto", '
      'então o Undo e o texto dela', () async {
    kit
      ..text = ''
      ..selectedText = 'trecho copiado'
      ..emit(const SelectionChanged([Rect.fromLTWH(0, 0, 10, 10)]));
    await settle();
    doc.copy();
    await doc.paste();
    await settle();
    expect(kit.unoCommands.last, quillMacro('Colar'));
    expect(doc.lastPaste?.form, PasteForm.keep);
    expect(await doc.repasteAs(PasteForm.text), isTrue);
    await settle();
    expect(kit.pasted, ['trecho copiado']);
  });

  test('Dado um HTML, quando colo mesclando, então vai a macro, e a escolha '
      'fica com a mescla marcada (D-151)', () async {
    kit.setForeignClipboard(text: text, rich: html);
    await doc.pasteMerged();
    await settle();
    expect(kit.merged.single, contains('1:'));
    expect(kit.pasted, isEmpty);
    expect(kit.pastedData, isEmpty);
    expect(doc.lastPaste?.form, PasteForm.merge);
    expect(await doc.repasteAs(PasteForm.keep), isTrue);
    await settle();
    expect(kit.pastedData.single.$1, 'text/html');
    expect(await doc.repasteAs(PasteForm.merge), isTrue);
    await settle();
    expect(kit.merged, hasLength(2));
  });

  test('Dada a cópia do Quill, quando colo mesclando, então o HTML dela é que '
      'vai à macro', () async {
    kit
      ..text = ''
      ..selectedText = 'trecho'
      ..selectionHtml = '<p>um <i>trecho</i></p>'
      ..emit(const SelectionChanged([Rect.fromLTWH(0, 0, 10, 10)]));
    await settle();
    doc.copy();
    await doc.pasteMerged();
    await settle();
    expect(kit.merged.single, contains('2:'));
    expect(kit.unoCommands, isNot(contains(quillMacro('Colar'))));
  });

  test('Dado um RTF de fora, quando colo mesclando, então entra o texto, e a '
      'escolha não oferece a mescla', () async {
    kit.setForeignClipboard(
      text: text,
      rich: r'{\rtf1 x}',
      richMime: 'text/rtf',
    );
    await doc.pasteMerged();
    await settle();
    expect(kit.pasted, [text]);
    expect(kit.merged, isEmpty);
    expect(doc.lastPaste?.form, PasteForm.text);
    expect(doc.lastPaste?.canMerge, isFalse);
  });

  test('Dado um texto simples de fora na área, quando aperto Ctrl+V, então a '
      'escolha não aparece (o defeito 4)', () async {
    kit.setForeignClipboard(text: 'só texto');
    await doc.paste();
    await settle();
    expect(kit.pasted, ['só texto']);
    expect(doc.lastPaste, isNull);
  });

  test('Dada a área vazia, quando aperto Ctrl+V, então a escolha não aparece '
      '(o defeito 3)', () async {
    kit.setForeignClipboard();
    await doc.paste();
    await settle();
    expect(doc.lastPaste, isNull);
  });

  test('Dado um HTML na área, quando aperto Ctrl+Shift+V, então a escolha não '
      'aparece', () async {
    kit.setForeignClipboard(text: text, rich: html);
    await doc.pastePlain();
    await settle();
    expect(kit.pasted, [text]);
    expect(doc.lastPaste, isNull);
  });

  test('Dada a preferência "só o texto", quando aperto Ctrl+V com um HTML, '
      'então entra o texto, e a escolha oferece "Manter a '
      'formatação"', () async {
    doc.pasteKeepsFormat = false;
    await pasteHtml();
    expect(kit.pasted, [text]);
    expect(kit.pastedData, isEmpty);
    expect(doc.lastPaste?.form, PasteForm.text);
    kit.unoCommands.clear();
    expect(await doc.repasteAs(PasteForm.keep), isTrue);
    await settle();
    expect(kit.unoCommands, ['.uno:Undo']);
    expect(kit.pastedData.single.$1, 'text/html');
    expect(doc.lastPaste?.form, PasteForm.keep);
  });

  test('Dada a preferência "só o texto", quando aperto Ctrl+Shift+V, então '
      'também só o texto, sem escolha', () async {
    doc.pasteKeepsFormat = false;
    kit.setForeignClipboard(text: text, rich: html);
    await doc.pastePlain();
    await settle();
    expect(kit.pasted, [text]);
    expect(doc.lastPaste, isNull);
  });

  test('Dada a escolha na tela, quando troco de aba, então ela some (o '
      'defeito 2)', () async {
    await pasteHtml();
    doc.open('/b.odt');
    await settle();
    expect(doc.lastPaste, isNull);
  });

  test('Dada a escolha na tela, quando entro na Leitura, então ela some (o '
      'Esc da Leitura não fica preso na escolha escondida)', () async {
    await pasteHtml();
    doc.reading = true;
    expect(doc.lastPaste, isNull);
  });

  test('Dada a escolha na tela, quando a janela perde o foco, então ela some '
      '(o defeito 2)', () async {
    await pasteHtml();
    doc.dismissPasteChoice();
    expect(doc.lastPaste, isNull);
  });

  test('Dado que o topo do desfazer não é mais o colar (pelo caminho da '
      'sonda), quando escolho "Só o texto", então nada vai ao motor (o '
      'defeito 1)', () async {
    await pasteHtml();
    // Uma edição que não passa pela pessoa (o motor mudou o documento por
    // outro caminho): o topo do desfazer deixa de ser o colar.
    kit.pasteText('x');
    await settle();
    kit
      ..unoCommands.clear()
      ..pasted.clear();
    expect(await doc.repasteAs(PasteForm.text), isFalse);
    await settle();
    expect(sentUndo(), isFalse);
    expect(kit.pasted, isEmpty);
    expect(doc.lastPaste, isNull);
  });

  test('Dado que o desfazer não responde, quando escolho "Só o texto", então '
      'nada vai ao motor', () async {
    await pasteHtml();
    kit.unoCommands.clear();
    kit.dropCommandValues = true;
    doc.undoCheckTimeout = const Duration(milliseconds: 50);
    expect(await doc.repasteAs(PasteForm.text), isFalse);
    expect(sentUndo(), isFalse);
  });
}
