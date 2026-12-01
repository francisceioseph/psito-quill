// As tabulações por diferença e o Tab que recua, pelo controlador (Etapa 7,
// M5, D-102): o kit falso conta os comandos.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/document/document_controller.dart';
import 'package:psito_quill/src/document/indent_keys.dart';
import 'package:psito_quill/src/document/paragraph_format.dart';
import 'package:psito_quill/src/kit/fake/fake_quill_kit.dart';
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

  String macro(String name, [String args = '']) =>
      'macro:///PsitoQuill.Referencias.$name($args)';

  /// A régua com duas tabulações: uma de 3 cm e uma de 6 cm (da margem).
  void rulerWithTabs() => kit.emit(
    const RulerUpdated(
      RulerInfo(
        pageWidth: 21001,
        leftMargin: 2000,
        textWidth: 18000,
        pageOffset: 501,
        tabs: [(position: 3000, style: 0), (position: 6000, style: 0)],
      ),
    ),
  );

  test('putTabStop, removeTabStop e moveTabStop mandam a macro certa pelo '
      'userKit (e desligam o cursor quieto)', () {
    doc.putTabStop(3000, TabAlign.right, TabLeader.dots);
    expect(kit.unoCommands.last, macro('PorTabulacao', '"3000","2","46"'));
    doc.removeTabStop(3000);
    expect(kit.unoCommands.last, macro('TirarTabulacao', '"3000"'));
    doc.moveTabStop(3000, 4000);
    expect(kit.unoCommands.last, macro('MoverTabulacao', '"3000","4000"'));
    expect(kit.unoCommands.where((c) => c.contains('Tabulacoes')), isEmpty);
  });

  test('Dada a janela do parágrafo com duas tabulações, quando mudo só a '
      'segunda, então o kit recebe só a macro da segunda (defeito 1)', () {
    rulerWithTabs();
    final before = kit.unoCommands.length;
    doc.applyParagraph(
      const ParagraphChanges(
        tabs: [
          TabStopSpec(positionMm100: 3000),
          TabStopSpec(positionMm100: 6000, align: TabAlign.right),
        ],
      ),
    );
    expect(kit.unoCommands.sublist(before), [
      macro('PorTabulacao', '"6000","2","32"'),
    ]);
  });

  test('applyParagraph: uma tabulação que saiu é a TirarTabulacao, e '
      'nenhum caminho grava a lista inteira (a Tabulacoes é só para voltar às '
      'do estilo)', () {
    rulerWithTabs();
    final before = kit.unoCommands.length;
    doc.applyParagraph(
      const ParagraphChanges(tabs: [TabStopSpec(positionMm100: 3000)]),
    );
    expect(kit.unoCommands.sublist(before), [
      macro('TirarTabulacao', '"6000"'),
    ]);
    doc.applyParagraph(const ParagraphChanges(tabs: []));
    expect(
      kit.unoCommands.where((c) => c.contains('.Tabulacoes(')).length,
      0,
      reason: 'a lista vazia também sai por diferença',
    );
  });

  test('o "voltar às do estilo" é a Tabulacoes com zero', () {
    doc.resetTabStops();
    expect(kit.unoCommands.last, macro('Tabulacoes', '"0"'));
  });

  group('indentKey', () {
    void caretAt(double xMm100) => kit.emit(
      CursorMoved(Rect.fromLTWH(xMm100 * 1440 / 2540, 1000, 0, 276)),
    );

    setUp(() {
      kit.emit(
        const RulerUpdated(
          RulerInfo(
            pageWidth: 21001,
            leftMargin: 2000,
            textWidth: 18000,
            pageOffset: 501,
          ),
        ),
      );
    });

    test('no x da primeira linha o Tab vai à macro, pelo userKit, e o '
        'Shift+Tab e o Backspace também', () {
      caretAt(501 + 2000);
      expect(doc.indentKey(IndentKey.tab), isTrue);
      expect(kit.unoCommands.last, macro('RecuoNoTab', '"0"'));
      expect(doc.indentKey(IndentKey.shiftTab), isTrue);
      expect(kit.unoCommands.last, macro('RecuoNoTab', '"1"'));
      expect(doc.indentKey(IndentKey.backspace), isTrue);
      expect(kit.unoCommands.last, macro('RecuoNoBackspace'));
    });

    test('Dado o cursor no meio do texto, quando aperto Backspace dez vezes, '
        'então o kit não recebe nenhum uno (a tecla vai direto)', () {
      caretAt(501 + 2000 + 700);
      final before = kit.unoCommands.length;
      for (var i = 0; i < 10; i++) {
        expect(doc.indentKey(IndentKey.backspace), isFalse);
      }
      expect(kit.unoCommands.length, before);
    });

    test('com a preferência desligada, nada vai à macro', () {
      caretAt(501 + 2000);
      doc.tabIndents = false;
      expect(doc.indentKey(IndentKey.tab), isFalse);
    });

    test('numa lista ou numa tabela, o Tab é do motor', () {
      caretAt(501 + 2000);
      kit.emitState('.uno:DefaultBullet', 'true');
      expect(doc.indentKey(IndentKey.tab), isFalse);
      kit.emitState('.uno:DefaultBullet', 'false');
      kit.emit(const TableSelected(true));
      expect(doc.indentKey(IndentKey.tab), isFalse);
    });
  });
}
