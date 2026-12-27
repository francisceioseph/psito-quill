// Colar vários parágrafos no telefone (D-146): o que veio de fora aparece na
// hora, com a cara do vizinho, sem linhas em branco, e o campo fica à vista.
import 'package:bolso/src/library.dart';
import 'package:bolso/src/pages/runs_controller.dart';
import 'package:bolso/src/sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill_book/chapter_text.dart';
import 'package:psito_quill_book/overlay.dart';
import 'package:psito_quill_book/paragraphs.dart';

import '../../../test/support/odt_stub.dart';
import 'support.dart';

const _folder = 'Terra.psitobook';

/// Trinta parágrafos com a formatação neles, e não no estilo.
final _content =
    '<office:document-content><office:automatic-styles>'
    '<style:style style:name="P1" style:family="paragraph" '
    'style:parent-style-name="Text_20_body"><style:paragraph-properties '
    'fo:text-indent="1cm" fo:margin-bottom="0cm"/><style:text-properties '
    'fo:font-size="14pt" fo:color="#990000" fo:font-style="italic"/>'
    '</style:style></office:automatic-styles><office:body><office:text>'
    '${[for (var i = 0; i < 30; i++) '<text:p text:style-name="P1">Parágrafo $i do poço, que é bem comprido para quebrar em mais de uma linha.</text:p>'].join()}'
    '</office:text></office:body></office:document-content>';

String _line(int i) =>
    'Colado $i, uma frase bem comprida que quebra em mais de uma linha.';

void main() {
  late Library library;

  Future<void> open(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(390, 800)
      ..devicePixelRatio = 1
      ..viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);
    final phone = FakePhone(tempRoot());
    final home = '${phone.root}/livros/$_folder';
    writeSmallBook(home);
    writeOdtWithContent('$home/capitulos/002-o-poco.odt', _content);
    await pumpBolso(
      tester,
      phone,
      sync: (l) => PhoneSync(phone, library = l, phone.root)
        ..computer = (Computer(
          key: 'k',
          fingerprint: List.filled(32, 1),
          hosts: const [],
          port: 1,
        )..books['l1'] = _folder),
    );
    await tester.tap(find.text('Terra de Poeira'));
    await tester.pumpAndSettle();
    await tapAndRead(tester, find.text('O poço').last);
  }

  RenderParagraph drawn(WidgetTester tester, String start) =>
      tester.renderObject(
        find.byWidgetPredicate(
          (w) =>
              w is RichText &&
              w.text.toPlainText(includePlaceholders: false).startsWith(start),
        ),
      );

  /// Cola [text] no parágrafo 2, no lugar de tudo ou, com [at], nesse ponto.
  Future<void> paste(WidgetTester tester, String text, {int? at}) async {
    await tester.tapAt(
      drawn(tester, 'Parágrafo 2 ').localToGlobal(const Offset(60, 10)),
    );
    await tester.pumpAndSettle();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (c) async => switch (c.method) {
        'Clipboard.getData' => {'text': text},
        'Clipboard.hasStrings' => {'value': true},
        _ => null,
      },
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final e = tester.state<EditableTextState>(find.byType(EditableText));
    if (at == null) {
      e.selectAll(SelectionChangedCause.toolbar);
    } else {
      e.widget.controller.selection = TextSelection.collapsed(offset: at + 1);
    }
    await tester.pump();
    await e.pasteText(SelectionChangedCause.toolbar);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
  }

  List<String> texts() => [
    for (final p in library.pending.textOf(_folder, 'c2')!.paras) p.text,
  ];
  TextEditingController ctl(WidgetTester t) =>
      t.widget<TextField>(find.byKey(const Key('campo'))).controller!;

  for (final (name, gap) in [
    ('do Claude', '\n\n'),
    ('do Windows', ' \r\n\r\n'),
  ]) {
    testWidgets('Dado um texto $name, quando o colo no lugar de um parágrafo, '
        'então cada parágrafo aparece na hora, sem linhas em branco e com a '
        'cara do vizinho', (tester) async {
      await open(tester);
      final near = drawn(tester, 'Parágrafo 1 ').text as TextSpan;
      await paste(
        tester,
        '${[for (var i = 0; i < 3; i++) _line(i)].join(gap)}$gap',
      );
      expect(texts(), hasLength(32));
      expect(texts().sublist(2, 5), [for (var i = 0; i < 3; i++) _line(i)]);
      final middle = drawn(tester, 'Colado 1'),
          above = drawn(tester, 'Colado 0');
      final style = (middle.text as TextSpan).style!;
      expect(style.color, near.style!.color);
      expect(style.fontSize, near.style!.fontSize);
      expect(
        middle.text.toPlainText()[0],
        near.toPlainText()[0],
        reason: 'o recuo',
      );
      expect(
        middle.localToGlobal(Offset.zero).dy,
        moreOrLessEquals(above.localToGlobal(Offset(0, above.size.height)).dy),
        reason: 'encostados, como os do livro',
      );
      // O cursor está no fim do colado, e o teclado aberto.
      expect(ctl(tester).selection.baseOffset, _line(2).length + 1);
      expect(tester.testTextInput.isVisible, isTrue);

      // Fechar o teclado não muda a cara de nada, e desfazer é um passo só.
      final before = middle.localToGlobal(Offset.zero);
      await tester.tap(find.byTooltip('Fechar o teclado'));
      await tester.pumpAndSettle();
      expect(drawn(tester, 'Colado 1').localToGlobal(Offset.zero), before);
      expect(drawn(tester, 'Colado 2').size.height, greaterThan(22));
      await tester.tapAt(
        drawn(tester, 'Colado 1').localToGlobal(const Offset(60, 10)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Desfazer'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      expect(library.pending.hasUnsent(_folder), isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Dado um colar no meio de um parágrafo, então o cursor fica '
      'entre o colado e o resto', (tester) async {
    await open(tester);
    await paste(tester, 'um.\n\nDois', at: 9);
    expect(texts().sublist(2, 4), [
      'Parágrafoum.',
      'Dois 2 do poço, que é bem comprido para quebrar em mais de uma linha.',
    ]);
    expect(ctl(tester).selection.baseOffset, 5);
  });

  testWidgets('Dado um capítulo inteiro colado, então o campo fica à vista com '
      'o teclado, e refazer também leva até ele', (tester) async {
    await open(tester);
    await paste(tester, [for (var i = 0; i < 60; i++) _line(i)].join('\n\n'));
    void there() {
      expect(find.byKey(const Key('campo')).hitTestable(), findsOneWidget);
      expect(ctl(tester).text, endsWith(_line(59)));
      expect(tester.testTextInput.isVisible, isTrue);
      expect(tester.takeException(), isNull);
    }

    there();
    // O de antes também está à vista.
    expect(
      drawn(tester, 'Colado 58').localToGlobal(Offset.zero).dy,
      greaterThan(0),
    );
    await tester.tap(find.byTooltip('Desfazer'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('campo')).hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip('Refazer'));
    await tester.pumpAndSettle();
    there();
  });

  test(
    'Dado um Enter, então ele não é um colar; e o que se cola perde só o que '
    'não é do texto',
    () {
      String tidy(String t, {bool start = false, bool end = false}) =>
          RunsController.tidyPaste(t, atStart: start, atEnd: end);
      for (final t in ['\n', '\n\n', 'avra\n', 'uma  frase', ' \n']) {
        expect(tidy(t, start: true, end: true), t);
      }
      expect(tidy('a \r\n \r\n\tb\u2029c\n'), 'a\nb\nc\n');
      expect(tidy('\n\na\n\nb\n\n'), '\na\nb\n');
      expect(tidy('\n\na\n\nb\n\n', start: true, end: true), 'a\nb');
    },
  );

  test('Dado um parágrafo novo, então ele tem a cara do de cima do mesmo '
      'estilo, sem o itálico dele; de outro estilo, a do estilo', () {
    final text = parseChapterText(_content);
    Para p(String t, [String s = 'Text body']) => Para(s, [ParaRun(t)]);
    final file = [
      for (final b in text.blocks)
        Para('Text body', [ParaRun(b.text, italic: true)]),
    ];
    final (:blocks, :frames) = blocksByPara(text, file, [
      ...file.take(2),
      p('Novo.'),
      p('Outro.'),
      p('Título', 'Heading 2'),
      p('Depois.'),
      ...file.skip(2),
    ]);
    for (final i in [2, 3, 5]) {
      expect(frames[i].look.color, 0x990000);
      expect(frames[i].look.indent, 1);
      expect(blocks[i].single.runs.single.italic, isFalse);
    }
    expect(frames[4].kind, BlockKind.heading);
    expect(frames[4].look.color, isNull);
  });
}
