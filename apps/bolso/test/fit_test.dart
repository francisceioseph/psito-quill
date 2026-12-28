// As telas do D-149 numa tela de 320 com a letra a 200%: tudo cabe ou rola, e
// os alvos continuam do tamanho do dedo.
import 'package:bolso/src/library.dart';
import 'package:bolso/src/sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  const folder = 'Terra.psitobook';
  testWidgets(
    'Dada a letra a 200% e uma tela pequena, então o livro, a página, '
    'a escrita, o plano e a ideia cabem',
    (tester) async {
      tester.view
        ..physicalSize = const Size(320, 640)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final phone = FakePhone(tempRoot());
      writeSmallBook('${phone.root}/livros/$folder');
      await pumpBolso(
        tester,
        phone,
        sync: (Library l) => PhoneSync(phone, l, phone.root)
          ..computer = (Computer(
            key: 'k',
            fingerprint: List.filled(32, 1),
            hosts: const [],
            port: 1,
          )..books['l1'] = folder),
      );
      Future<void> check(String where) async {
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: where);
        await expectLater(
          tester,
          meetsGuideline(androidTapTargetGuideline),
          reason: where,
        );
        await expectLater(
          tester,
          meetsGuideline(labeledTapTargetGuideline),
          reason: where,
        );
      }

      await check('o livro');
      await tester.tap(find.byTooltip('Anotar uma ideia'));
      await check('a ideia');
      await tester.tapAt(const Offset(160, 5));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Estante, computador e letra'));
      await check('o menu');
      await tester.tapAt(const Offset(160, 5));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('O poço'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tapAndRead(tester, find.text('O poço'));
      await check('a página');
      await tester.tap(find.byTooltip('Plano do capítulo'));
      await check('o plano');
      await tester.tapAt(const Offset(160, 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Parágrafo 0 do poço.', findRichText: true));
      await check('a escrita');
      for (final name in ['Estilo', 'Inserir', 'Fechar o teclado']) {
        expect(find.byTooltip(name).hitTestable(), findsOneWidget);
      }
      await tester.tap(find.byTooltip('Fechar o teclado'));
      await tester.pumpAndSettle();
    },
  );
}
