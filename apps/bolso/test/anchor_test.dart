// A leitura não sai do lugar quando o livro muda debaixo dela (D-137).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../test/support/odt_stub.dart';
import 'support.dart';

void main() {
  testWidgets(
    'Dado o capítulo que muda com a leitura no meio, então o parágrafo '
    'da tela não se mexe',
    (tester) async {
      final phone = FakePhone(tempRoot());
      const folder = 'Terra.psitobook';
      writeSmallBook('${phone.root}/livros/$folder');
      final library = await pumpBolso(tester, phone);
      await tester.tap(find.text('Terra de Poeira'));
      await tester.pumpAndSettle();
      await tapAndRead(tester, find.text('O poço'));

      Future<void> change(List<String> paras) async {
        final from = library.newIncoming();
        Directory('$from/capitulos').createSync(recursive: true);
        writeOdtStub('$from/capitulos/002-o-poco.odt', paras);
        library.patch(from, folder, [
          'livro.json',
          'capitulos/001-a-poeira.odt',
          'capitulos/002-o-poco.odt',
        ]);
        await waitReading(tester);
      }

      final all = [for (var i = 0; i < 200; i++) 'Parágrafo $i do poço.'];
      double at(int i) =>
          tester.getTopLeft(find.text(all[i], findRichText: true)).dy;
      // Alturas diferentes: a lista não pode guardar as do texto de antes.
      for (var i = 0; i < all.length; i += 3) {
        all[i] = '${all[i]} ${'O vento não parava desde a manhã. ' * 5}';
      }
      // A primeira mudança depois de abrir já aparece.
      await change(all);
      expect(find.text(all[0], findRichText: true), findsOneWidget);
      late int mark;
      late double before;
      // Várias paradas: no meio de um parágrafo longo, de um curto, na borda.
      for (final dy in [230.0, 130.0, 60.0, 310.0, 45.0]) {
        await tester.drag(find.byKey(const Key('leitura')), Offset(0, -dy));
        await tester.pumpAndSettle();
        final seen = [
          for (var i = 0; i < all.length; i++)
            if (find
                .text(all[i], findRichText: true)
                .hitTestable()
                .evaluate()
                .isNotEmpty)
              i,
        ];
        mark = seen[1];
        before = at(mark);
        all[mark + 1] = '${all[mark + 1]} Mudou.';
        await change(all);
        expect(
          find.text(all[mark + 1], findRichText: true),
          findsOneWidget,
          reason: 'parada $dy',
        );
        expect(
          at(mark),
          moreOrLessEquals(before, epsilon: 0.5),
          reason: 'parada $dy',
        );
      }
      // Dois parágrafos novos acima da tela: também não.
      all.insertAll(0, ['Novo um.', 'Novo dois.']);
      mark += 2;
      await change(all);
      expect(at(mark), moreOrLessEquals(before, epsilon: 0.5));
    },
  );
}
