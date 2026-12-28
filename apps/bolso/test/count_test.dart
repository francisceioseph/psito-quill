// Quanto se escreveu (D-141): o telefone soma o que se escreveu aqui à conta do
// computador, e as de hoje partem da base dele.
import 'dart:io';

import 'package:bolso/src/library.dart';
import 'package:bolso/src/pending.dart';
import 'package:bolso/src/sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/book_io.dart';
import 'package:psito_quill_book/goals.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/paragraphs.dart';

import 'support.dart';

const folder = 'Terra.psitobook';
Para p(String t) => Para('Text body', [ParaRun(t)]);

void main() {
  late FakePhone phone;
  late String dir;
  setUp(() {
    phone = FakePhone(tempRoot());
    dir = '${phone.root}/livros/$folder';
    writeSmallBook(dir);
  });
  Library load() => Library(phone, phone.root)..load();
  void write(Library l, String id, String text) {
    final base = readParagraphs('$dir/${readBook(dir).findAny(id)!.file}')!;
    l.pending.putText(
      folder,
      id,
      TextEdit(base.paras, [
        for (final (i, x) in base.paras.indexed) (origin: i, para: x),
        (origin: null, para: p(text)),
      ]),
    );
  }

  test('Dado um travessão de diálogo, então a conta é a do computador', () {
    expect(wordsIn([p('— Vamos — disse ela.'), p('um—dois')]), 5);
  });

  test('Dado o que escrevi, então o capítulo e o dia crescem o mesmo tanto, e '
      'continuam depois de ir e de reabrir', () {
    var l = load();
    final now = DateTime(2026, 12, 26, 10);
    Book book() => l.open(dir)!;
    expect(l.writtenToday(folder, book(), now: now), 0);
    write(l, 'c1', 'Três palavras novas.');
    expect(l.wordsOf(folder, book().findAny('c1')!), 1203);
    expect(l.writtenToday(folder, book(), now: now), 3);
    l.pending.toSend(folder);
    expect(l.writtenToday(folder, book(), now: now), 3, reason: 'a caminho');
    l = load();
    expect(l.writtenToday(folder, book(), now: now), 3);
    // Chegou: a cópia nova já conta.
    final b = book()..findAny('c1')!.words = 1203;
    writeBook(dir, b);
    l.pending.settle(folder, const []);
    expect(l.wordsOf(folder, book().findAny('c1')!), 1203);
    expect(l.writtenToday(folder, book(), now: now), 3);
    // Outro dia começa do zero.
    expect(
      l.writtenToday(folder, book(), now: now.add(const Duration(days: 1))),
      0,
    );
  });

  test('Dada a base do computador, então o que se escreveu lá também conta; a '
      'de outro dia não serve; cortar não tira', () {
    final l = load(), now = DateTime(2026, 12, 26, 10);
    final book = l.open(dir)!;
    l.writtenToday(folder, book, now: now);
    l.keepDay(folder, (day: '2026-12-25', base: {'c1': 0, 'c2': 0}), now: now);
    expect(l.writtenToday(folder, book, now: now), 0);
    l.keepDay(folder, (
      day: '2026-12-26',
      base: {'c1': 1000, 'c2': 900},
    ), now: now);
    expect(l.writtenToday(folder, book, now: now), 200);
    final log = GoalLog(baseDay: '2026-12-26', base: {'c1': 1000, 'c2': 900});
    expect(l.writtenToday(folder, book, now: now), log.written(book));
  });

  testWidgets(
    'Dado que escrevo, então a barra diz quanto, só enquanto escrevo, '
    'e o livro diz o de hoje e a meta; no foco, só o parágrafo fica aceso',
    (tester) async {
      final b = readBook(dir)..goals = const BookGoals(daily: 500);
      writeBook(dir, b);
      final library = await pumpBolso(
        tester,
        phone,
        sync: (l) => PhoneSync(phone, l, phone.root)
          ..computer = (Computer(
            key: 'k',
            fingerprint: List.filled(32, 1),
            hosts: const [],
            port: 1,
          )..books['l1'] = folder),
      );
      expect(find.text('2.000 palavras, 0 de 500 hoje'), findsOneWidget);
      await tapAndRead(tester, find.text('O poço'));
      expect(find.text('800 palavras'), findsNothing);
      await tester.tap(find.text('Parágrafo 1 do poço.', findRichText: true));
      await tester.pumpAndSettle();
      expect(find.text('800 palavras'), findsOneWidget);
      expect(find.byType(Opacity), findsNothing);
      library.setFocusMode(true);
      await tester.pumpAndSettle();
      expect(find.byType(Opacity), findsWidgets);
      double lightOf(Finder f) => tester
          .widget<Opacity>(find.ancestor(of: f, matching: find.byType(Opacity)))
          .opacity;
      expect(lightOf(writing), 1);
      expect(
        lightOf(find.text('Parágrafo 2 do poço.', findRichText: true)),
        .35,
      );
      await penWrite(tester, '${penText(tester)} Mais duas.');
      await tester.pump();
      expect(find.text('802 palavras, 2 agora'), findsOneWidget);
      await tester.tap(find.byTooltip('Fechar o teclado'));
      await tester.pumpAndSettle();
      expect(find.byType(Opacity), findsNothing);
      await toShelf(tester);
      expect(find.text('2.002 palavras, 2 de 500 hoje'), findsOneWidget);
      expect(find.textContaining('802 palavras'), findsOneWidget);
      expect(File('${phone.root}/estado.json').existsSync(), isTrue);
    },
  );
}
