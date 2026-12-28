// Ler e escrever são a mesma página (D-139): abrir o campo não mexe em nada.
import 'dart:io';

import 'package:bolso/src/library.dart';
import 'package:bolso/src/sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../test/support/odt_stub.dart';
import 'support.dart';

const _long =
    'Ana desceu a ladeira devagar, com a corda no ombro e a poeira já na '
    'garganta. O poço ficava depois da última casa, onde ninguém mais passava '
    'desde a seca.';

String _p(String style, String body) =>
    '<text:p text:style-name="$style">$body</text:p>';

/// Cada cara que um parágrafo editável tem: título, primeira linha recuada,
/// justificado, à direita, no meio, negrito, itálico e sublinhado.
final _content =
    '<office:document-content><office:automatic-styles>'
    '<style:style style:name="I" style:family="text">'
    '<style:text-properties fo:font-style="italic"/></style:style>'
    '<style:style style:name="B" style:family="text">'
    '<style:text-properties fo:font-weight="bold"/></style:style>'
    '$_styles</office:automatic-styles><office:body><office:text>'
    '<text:h text:style-name="Titulo" text:outline-level="1">A corda de '
    'Ana e o poço que ninguém mais visita</text:h>'
    '${_p('Recuo', _long)}'
    '${_p('Recuo', '— Vem — <text:span text:style-name="I">disse</text:span> '
        '<text:span text:style-name="B">Teo, sem olhar para trás</text:span>. $_long')}'
    '${_p('Justo', _long)}${_p('Direita', _long)}${_p('Meio', _long)}'
    '${_p('Forte', _long)}${_p('Corpo', _long)}'
    '${_p('Corpo', 'Fim.')}'
    '</office:text></office:body></office:document-content>';

String _style(String name, String para, [String text = '']) =>
    '<style:style style:name="$name" style:family="paragraph" '
    'style:parent-style-name="${name.startsWith('Tit') ? 'Heading_20_1' : 'Text_20_body'}">'
    '<style:paragraph-properties $para/>'
    '<style:text-properties fo:font-size="12pt" $text/></style:style>';

final _styles =
    '${_style('Titulo', 'fo:margin-top="0.4cm" fo:margin-bottom="0.3cm"', 'fo:font-weight="bold" fo:color="#990000"')}'
    '${_style('Corpo', 'fo:margin-bottom="0.25cm"')}'
    '${_style('Recuo', 'fo:text-indent="1cm" fo:text-align="justify"')}'
    '${_style('Justo', 'fo:margin-left="1cm" fo:text-align="justify"')}'
    '${_style('Direita', 'fo:text-align="end"')}'
    '${_style('Meio', 'fo:text-align="center"')}'
    '${_style('Forte', 'fo:margin-bottom="0.25cm"', 'fo:font-weight="bold" fo:font-style="italic" style:text-underline-style="solid"')}'
    '';

void main() {
  for (final (book, align) in [(true, false), (true, true), (false, false)]) {
    testWidgets(
      'Dado um capítulo ${book ? 'com a fonte do livro' : 'na de leitura'}'
      '${align ? ', justificado' : ''}, quando toco em cada parágrafo, então '
      'nenhuma linha dele nem dos outros sai do lugar',
      (tester) async {
        final semantics = tester.ensureSemantics();
        tester.view
          ..physicalSize = const Size(390, 3600)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final phone = FakePhone(tempRoot());
        const folder = 'Terra.psitobook';
        final home = '${phone.root}/livros/$folder';
        writeSmallBook(home);
        writeOdtWithContent('$home/capitulos/002-o-poco.odt', _content);
        File('${phone.root}/estado.json').writeAsStringSync(
          '{"letra_do_livro": $book, "alinhar_como_no_livro": $align}',
        );
        late Library library;
        await pumpBolso(
          tester,
          phone,
          sync: (l) => PhoneSync(phone, library = l, phone.root)
            ..computer = (Computer(
              key: 'k',
              fingerprint: List.filled(32, 1),
              hosts: const [],
              port: 1,
            )..books['l1'] = folder),
        );
        await tester.tap(find.text('Terra de Poeira'));
        await tester.pumpAndSettle();
        await tapAndRead(tester, find.text('O poço').last);

        /// Onde cada letra do parágrafo está na tela, sem os espaços.
        final list = find.byKey(const Key('leitura'));
        List<(String, Rect)> letters(RenderBox box) {
          final (text, boxes) = switch (box) {
            final RenderParagraph p => (
              p.text.toPlainText(),
              (TextSelection s) => p.getBoxesForSelection(
                s,
                boxHeightStyle: EditableText.defaultSelectionHeightStyle,
              ),
            ),
            final RenderEditable e => (
              e.text!.toPlainText(),
              (TextSelection s) => e.getBoxesForSelection(s),
            ),
            _ => throw StateError('$box'),
          };
          final at = box.localToGlobal(Offset.zero);
          return [
            for (var i = 0; i < text.length; i++)
              if (!' \u200b\u2003\uFFFC'.contains(text[i]))
                (
                  text[i],
                  boxes(TextSelection(baseOffset: i, extentOffset: i + 1)).first
                      .toRect()
                      .shift(at),
                ),
          ];
        }

        void same(
          List<(String, Rect)> now,
          List<(String, Rect)> was,
          String why,
        ) {
          expect(
            now.map((l) => l.$1).join(),
            was.map((l) => l.$1).join(),
            reason: why,
          );
          for (var k = 0; k < now.length; k++) {
            final a = now[k].$2, b = was[k].$2;
            expect(
              (a.topLeft - b.topLeft).distance,
              lessThan(0.6),
              reason: '$why, letra $k: $a em vez de $b',
            );
          }
        }

        List<RenderBox> texts() => tester
            .renderObjectList<RenderParagraph>(
              find.descendant(
                of: list,
                matching: find.byWidgetPredicate(
                  (w) => w is RichText && w.text.toPlainText().length > 3,
                ),
              ),
            )
            .take(9)
            .toList();
        final before = [for (final t in texts()) letters(t)];
        expect(before, hasLength(9));

        for (var i = 0; i < 9; i++) {
          await tester.tapAt(before[i][2].$2.center + const Offset(2, 0));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('campo')), findsOneWidget);
          final edit = tester.state<EditableTextState>(
            find.byType(EditableText),
          );
          same(letters(edit.renderEditable), before[i], 'o campo $i');
          // O cursor cai onde se tocou, e não no fim: 1 é o invisível.
          expect(
            edit.textEditingValue.selection.baseOffset,
            inInclusiveRange(3, 6),
          );
          final others = [...before]..removeAt(i);
          final now = texts();
          for (var k = 0; k < 8; k++) {
            same(letters(now[k]), others[k], 'com o campo em $i, o texto $k');
          }
        }
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        // Fechar também não mexe.
        await tester.tap(find.byTooltip('Fechar o teclado'));
        await tester.pumpAndSettle();
        for (var k = 0; k < 9; k++) {
          same(letters(texts()[k]), before[k], 'fechado, o texto $k');
        }
        expect(library.pending.hasUnsent(folder), isFalse);
        semantics.dispose();
      },
    );
  }
}
