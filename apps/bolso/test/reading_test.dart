import 'package:bolso/src/library.dart';
import 'package:bolso/src/pages/page_bars.dart';
import 'package:bolso/src/phone.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

/// O texto de todos os parágrafos montados.
String _shown(WidgetTester tester) => tester
    .widgetList<RichText>(find.byType(RichText))
    .map((t) => t.text.toPlainText(includeSemanticsLabels: false))
    .join('\n');

/// Toca no trecho [text] de um parágrafo.
Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.tapOnText(find.textRange.ofSubstring(text));
  await tester.pumpAndSettle();
}

void main() {
  late FakePhone phone;

  setUp(() {
    phone = FakePhone(tempRoot());
    writeSmallBook('${phone.root}/livros/Terra.psitobook');
  });

  Future<Library> openBook(WidgetTester tester) async {
    final library = await pumpBolso(tester, phone);
    await tester.tap(find.text('Terra de Poeira'));
    await tester.pumpAndSettle();
    return library;
  }

  testWidgets('Dado o app sem livros, quando escolho uma pasta que não é um '
      'livro, então ele explica', (tester) async {
    final empty = FakePhone(tempRoot())
      ..onPick = () async => throw const NotABookException();
    await pumpBolso(tester, empty);
    expect(find.text('Nenhum livro aqui ainda'), findsOneWidget);
    await tester.tap(find.text('Abrir uma pasta do telefone'));
    await tester.pumpAndSettle();
    expect(find.textContaining('não é um livro do Quill'), findsOneWidget);
  });

  testWidgets('Dado um livro, quando o abro, então vejo a parte, os capítulos, '
      'a sinopse e as batidas', (tester) async {
    await openBook(tester);
    expect(find.text('Parte um'), findsOneWidget);
    expect(find.text('Ana chega ao poço.'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Rascunho.*1 de 2 batidas', dotAll: true)),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('Pronto.*800 palavras', dotAll: true)),
      findsOneWidget,
    );
  });

  testWidgets('Dado um capítulo, quando o leio, então o itálico aparece, e a '
      'nota de rodapé abre no toque', (tester) async {
    await openBook(tester);
    await tapAndRead(tester, find.text('A poeira'));
    expect(_shown(tester), contains('Ana olhou o poço1.'));
    final spans = <TextSpan>[];
    for (final t in tester.widgetList<RichText>(find.byType(RichText))) {
      t.text.visitChildren((s) {
        spans.add(s as TextSpan);
        return true;
      });
    }
    expect(
      spans.singleWhere((s) => s.text == 'poço').style?.fontStyle,
      FontStyle.italic,
    );
    await _tapText(tester, '1');
    expect(_shown(tester), contains('Seco há anos.'));
  });

  testWidgets('Dado uma ligação, quando toco nela, então a nota abre; se o '
      'destino não existe, o app diz', (tester) async {
    await openBook(tester);
    await tapAndRead(tester, find.text('A poeira'));
    await _tapText(tester, 'Ninguém');
    expect(find.textContaining('não está no livro'), findsOneWidget);
    await _tapText(tester, 'Teo');
    await waitReading(tester);
    expect(_shown(tester), contains('Filho do balseiro.'));
  });

  testWidgets('Dado o plano do capítulo, quando o abro na leitura, então vejo '
      'a sinopse e as batidas sem os colchetes', (tester) async {
    await openBook(tester);
    await tapAndRead(tester, find.text('A poeira'));
    await tester.tap(find.byTooltip('Plano do capítulo'));
    await tester.pumpAndSettle();
    expect(find.text('Ana e Teo chegam'), findsOneWidget);
    expect(
      [
        for (final i in tester.widgetList<Icon>(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(Icon),
          ),
        ))
          i.semanticLabel,
      ],
      ['feita', 'por fazer'],
    );
  });

  testWidgets('Dado que parei no meio de um capítulo, quando volto a ele, '
      'então ele abre no mesmo parágrafo, e dá para subir', (tester) async {
    final library = await openBook(tester);
    await tapAndRead(tester, find.text('O poço'));
    await tester.drag(find.byKey(const Key('leitura')), const Offset(0, -3000));
    await tester.pumpAndSettle();
    final dir = library.books.single.dir;
    final point = library.pointOf(dir, 'c2');
    expect(point, greaterThan(20));

    // As barras saíram ao rolar: volta-se pelo sistema.
    expect(find.byType(BackButton).hitTestable(), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Continuar em'), findsOneWidget);
    await tapAndRead(tester, find.text('Continuar em'));
    final top = tester.getTopLeft(find.byKey(const Key('leitura'))).dy;
    final line = find.text('Parágrafo $point do poço.', findRichText: true);
    // Logo abaixo da barra.
    expect(tester.getTopLeft(line).dy, closeTo(top + topBarHeight, 4));
    // Só abrir não anda com o ponto.
    expect(library.pointOf(dir, 'c2'), point);

    await tester.fling(
      find.byKey(const Key('leitura')),
      const Offset(0, 6000),
      9000,
    );
    await tester.pumpAndSettle();
    expect(find.text('Parágrafo 0 do poço.', findRichText: true), findsOne);
    expect(library.pointOf(dir, 'c2'), 0);
  });

  testWidgets('Dado o fim de um capítulo, quando toco no próximo, então ele '
      'abre no lugar, e voltar leva à árvore', (tester) async {
    await openBook(tester);
    await tapAndRead(tester, find.text('A poeira'));
    expect(find.text('Capítulo anterior'), findsNothing);
    await tapAndRead(tester, find.text('Próximo capítulo'));
    expect(_shown(tester), contains('Parágrafo 0 do poço.'));
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Parte um'), findsOneWidget);
  });

  testWidgets('Dado o tamanho do texto, quando o aumento, então o parágrafo '
      'cresce', (tester) async {
    await openBook(tester);
    await tapAndRead(tester, find.text('O poço'));
    final line = find.text('Parágrafo 0 do poço.', findRichText: true);
    final before = tester.getSize(line).height;
    await tester.tap(find.byTooltip('Letra e escrita'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Aumentar o texto'));
    await tester.pumpAndSettle();
    expect(tester.getSize(line).height, greaterThan(before));
  });

  testWidgets(
    'Dado as notas e os rascunhos, então as notas têm a aba delas, os '
    'rascunhos vêm depois do manuscrito, e cada um se lê',
    (tester) async {
      await openBook(tester);
      await tester.tap(find.text('Notas'));
      await tester.pumpAndSettle();
      expect(find.text('Personagens'), findsOneWidget);
      expect(find.text('Também: o Balseiro'), findsOneWidget);
      await tester.tap(find.text('Livro'));
      await tester.pumpAndSettle();
      expect(find.text('Rascunhos'), findsOneWidget);
      await tapAndRead(tester, find.text('O fim'));
      expect(_shown(tester), contains('O fim na torre.'));
      // Fora do manuscrito não há próximo capítulo.
      expect(find.text('Próximo capítulo'), findsNothing);
    },
  );

  testWidgets('Dado um livro, quando o tiro do telefone, então ele pergunta '
      'antes', (tester) async {
    final library = await pumpBolso(tester, phone);
    await toShelf(tester);
    await tester.tap(find.byTooltip('Mais opções'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tirar do telefone'));
    await tester.pumpAndSettle();
    expect(find.text('Tirar Terra de Poeira do telefone?'), findsOneWidget);
    expect(library.books, hasLength(1));
    await tester.tap(find.widgetWithText(FilledButton, 'Tirar do telefone'));
    await tester.pumpAndSettle();
    expect(library.books, isEmpty);
    expect(find.text('Nenhum livro aqui ainda'), findsOneWidget);
  });

  testWidgets(
    'Dado as telas, então os alvos, os nomes e o contraste passam nas '
    'diretrizes, no claro e no escuro',
    (tester) async {
      final handle = tester.ensureSemantics();
      for (final b in Brightness.values) {
        tester.platformDispatcher.platformBrightnessTestValue = b;
        await tester.pumpWidget(const SizedBox());
        await openBook(tester);
        Future<void> check() async {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }

        await check();
        await tapAndRead(tester, find.text('O poço').last);
        await check();
      }
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
      handle.dispose();
    },
  );
}
