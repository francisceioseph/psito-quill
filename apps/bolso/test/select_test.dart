// Selecionar vários parágrafos (D-144).
import 'dart:io';

import 'package:bolso/src/library.dart';
import 'package:bolso/src/sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../test/support/odt_stub.dart';
import 'support.dart';

const folder = 'Terra.psitobook';

void main() {
  late Library library;
  late String clip;

  Future<void> openChapter(
    WidgetTester tester, {
    String? body,
    bool linked = true,
  }) async {
    clip = '';
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (c) async {
        if (c.method == 'Clipboard.setData') {
          clip = (c.arguments as Map)['text'] as String;
        }
        return c.method == 'Clipboard.hasStrings' ? {'value': true} : null;
      },
    );
    final phone = FakePhone(tempRoot());
    final home = '${phone.root}/livros/$folder';
    writeSmallBook(home);
    if (body != null) {
      writeOdtWithContent('$home/capitulos/002-o-poco.odt', contentXml(body));
    }
    File('${phone.root}/estado.json').writeAsStringSync('{}');
    await pumpBolso(
      tester,
      phone,
      sync: (l) {
        final s = PhoneSync(phone, library = l, phone.root);
        if (linked) {
          s.computer = Computer(
            key: 'k',
            fingerprint: List.filled(32, 1),
            hosts: const [],
            port: 1,
          )..books['l1'] = folder;
        }
        return s;
      },
    );
    await tester.tap(find.text('Terra de Poeira'));
    await tester.pumpAndSettle();
    await tapAndRead(tester, find.text('O poço').last);
  }

  Finder para(String t) => find.byWidgetPredicate(
    (w) => w is RichText && w.text.toPlainText().endsWith(t),
  );

  /// Onde a letra [i] de [t] está.
  Offset letter(WidgetTester tester, String t, int i) {
    final p = tester.renderObject<RenderParagraph>(para(t));
    final lead = p.text.toPlainText().length - t.length;
    final b = p
        .getBoxesForSelection(
          TextSelection(baseOffset: i + lead, extentOffset: i + lead + 1),
        )
        .first
        .toRect();
    return p.localToGlobal(b.centerLeft + const Offset(1, 0));
  }

  /// Segura em [from] e arrasta até [to], como o dedo.
  Future<void> select(WidgetTester tester, Offset from, Offset to) async {
    final g = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 600));
    await g.moveTo(Offset.lerp(from, to, 0.5)!);
    await tester.pump();
    await g.moveTo(to);
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
  }

  List<String> now() => [
    for (final p in library.pending.textOf(folder, 'c2')?.paras ?? []) p.text,
  ];

  testWidgets('Dado o dedo segurado e arrastado por três parágrafos, quando '
      'copio, então vêm os três, um por linha', (tester) async {
    await openChapter(tester);
    await select(
      tester,
      letter(tester, 'Parágrafo 1 do poço.', 0),
      letter(tester, 'Parágrafo 3 do poço.', 2),
    );
    await tester.tap(find.text('Copiar'));
    await tester.pumpAndSettle();
    expect(clip, 'Parágrafo 1 do poço.\nParágrafo 2 do poço.\nParágrafo');
    expect(find.text('Copiar'), findsNothing);
    expect(find.byKey(const Key('campo')), findsNothing);
    expect(library.pending.hasUnsent(folder), isFalse);
  });

  testWidgets('Dado um trecho de três parágrafos, quando recorto, então o que '
      'sobra se junta, e o Desfazer devolve tudo', (tester) async {
    await openChapter(tester);
    await select(
      tester,
      letter(tester, 'Parágrafo 1 do poço.', 12),
      letter(tester, 'Parágrafo 3 do poço.', 2),
    );
    await tester.tap(find.text('Cortar'));
    await tester.pumpAndSettle();
    expect(clip, 'do poço.\nParágrafo 2 do poço.\nParágrafo');
    expect(now().take(3), [
      'Parágrafo 0 do poço.',
      'Parágrafo 1  3 do poço.',
      'Parágrafo 4 do poço.',
    ]);
    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();
    expect(library.pending.hasUnsent(folder), isFalse);
    expect(para('Parágrafo 2 do poço.'), findsOneWidget);
    expect(find.byKey(const Key('campo')), findsNothing);
  });

  testWidgets('Dado parágrafos inteiros, quando apago, então não fica um '
      'vazio no lugar, e nada vai para a área de transferência', (
    tester,
  ) async {
    await openChapter(tester);
    await select(
      tester,
      letter(tester, 'Parágrafo 1 do poço.', 0),
      letter(tester, 'Parágrafo 2 do poço.', 19),
    );
    await tester.tap(find.text('Apagar'));
    await tester.pumpAndSettle();
    expect(now(), hasLength(198));
    expect(now().take(2), ['Parágrafo 0 do poço.', 'Parágrafo 3 do poço.']);
    expect(clip, isEmpty);
  });

  testWidgets('Dado o dedo parado na borda, então a página rola e o trecho '
      'cresce; o apagar vai até onde ele começou', (tester) async {
    await openChapter(tester);
    final from = letter(tester, 'Parágrafo 2 do poço.', 0);
    final g = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 600));
    for (var y = from.dy; y < 836; y += 40) {
      await g.moveTo(Offset(200, y));
      await tester.pump(const Duration(milliseconds: 16));
    }
    for (var i = 0; i < 200; i++) {
      await g.moveTo(Offset(200, 838 + i % 2));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(para('Parágrafo 2 do poço.').hitTestable(), findsNothing);
    await tester.tap(find.text('Copiar'));
    await tester.pumpAndSettle();
    final lines = clip.split('\n');
    expect(lines.length, greaterThan(40));
    for (var i = 0; i < lines.length - 1; i++) {
      expect(lines[i], 'Parágrafo ${i + 2} do poço.');
    }

    // De novo, e agora apaga: a página volta para onde o trecho começava.
    await select(
      tester,
      letter(tester, lines[lines.length - 3], 0),
      letter(tester, lines[lines.length - 2], 12),
    );
    await tester.drag(
      find.byKey(const Key('leitura')),
      const Offset(0, -900),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(para(lines[lines.length - 3]).hitTestable(), findsNothing);
    await tester.tap(find.text('Apagar'));
    await tester.pumpAndSettle();
    expect(now(), hasLength(199));
    expect(now(), contains('do poço.'));
    expect(
      find.text('do poço.', findRichText: true).hitTestable(),
      findsOneWidget,
    );
    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();
    expect(library.pending.hasUnsent(folder), isFalse);
  });

  testWidgets('Dado o campo aberto, quando peço "Selecionar mais", então ele '
      'fecha e o parágrafo fica selecionado, com as alças', (tester) async {
    await openChapter(tester);
    await tester.tapAt(letter(tester, 'Parágrafo 2 do poço.', 3));
    await tester.pumpAndSettle();
    final field = find.byKey(const Key('campo'));
    expect(field, findsOneWidget);
    await tester.longPressAt(tester.getTopLeft(field) + const Offset(40, 12));
    await tester.pumpAndSettle();
    // A letra dos testes é larga: com o Colar, ele passa dos três pontos.
    if (find.text('Selecionar mais').evaluate().isEmpty) {
      await tester.tap(find.byTooltip('Mais'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Selecionar mais'));
    await tester.pumpAndSettle();
    expect(field, findsNothing);
    await tester.tap(find.text('Copiar'));
    await tester.pumpAndSettle();
    expect(clip, 'Parágrafo 2 do poço.');
  });

  testWidgets('Dado o campo aberto, quando seguro em outro parágrafo, então a '
      'escrita para e ele se seleciona', (tester) async {
    await openChapter(tester);
    await tester.tapAt(letter(tester, 'Parágrafo 2 do poço.', 3));
    await tester.pumpAndSettle();
    await select(
      tester,
      letter(tester, 'Parágrafo 4 do poço.', 0),
      letter(tester, 'Parágrafo 5 do poço.', 19),
    );
    expect(find.byKey(const Key('campo')), findsNothing);
    await tester.tap(find.text('Copiar'));
    await tester.pumpAndSettle();
    expect(clip, 'Parágrafo 4 do poço.\nParágrafo 5 do poço.');
  });

  testWidgets('Dado um trecho selecionado, quando toco no texto, então ele só '
      'se solta, e o toque seguinte escreve', (tester) async {
    await openChapter(tester);
    await select(
      tester,
      letter(tester, 'Parágrafo 1 do poço.', 0),
      letter(tester, 'Parágrafo 2 do poço.', 19),
    );
    // As barras saem de cima das alças, e voltam ao soltar.
    final bar = find.byTooltip('Buscar no livro').hitTestable();
    expect(bar, findsNothing);
    final at = letter(tester, 'Parágrafo 6 do poço.', 3);
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(bar, findsOneWidget);
    expect(find.byKey(const Key('campo')), findsNothing);
    expect(find.text('Copiar'), findsNothing);
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('campo')), findsOneWidget);
  });

  testWidgets('Dado um parágrafo travado no meio, então ele se copia e não se '
      'apaga, e o itálico do que sobra fica', (tester) async {
    await openChapter(
      tester,
      body:
          '<text:p>Antes <text:span text:style-name="I">do</text:span> poço.</text:p>'
          '<text:p>Com <text:a xlink:href="quill:nota/n1">Teo</text:a>.</text:p>'
          '<text:p>Depois do poço.</text:p><text:p>Fim do poço.</text:p>',
    );
    await select(
      tester,
      letter(tester, 'Antes do poço.', 0),
      letter(tester, 'Depois do poço.', 2),
    );
    await tester.tap(find.text('Apagar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('só se muda no computador'), findsOneWidget);
    expect(library.pending.hasUnsent(folder), isFalse);

    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    // Com o aviso, o trecho continua selecionado: um toque o solta.
    await tester.tapAt(letter(tester, 'Fim do poço.', 3));
    await tester.pumpAndSettle();
    await select(
      tester,
      letter(tester, 'Antes do poço.', 0),
      letter(tester, 'Depois do poço.', 2),
    );
    await tester.tap(find.text('Copiar'));
    await tester.pumpAndSettle();
    expect(clip, 'Antes do poço.\nCom Teo.\nDepois');
  });

  testWidgets('Dada uma cópia solta, então só se copia', (tester) async {
    await openChapter(tester, linked: false);
    await select(
      tester,
      letter(tester, 'Parágrafo 1 do poço.', 0),
      letter(tester, 'Parágrafo 2 do poço.', 19),
    );
    expect(find.text('Copiar'), findsOneWidget);
    expect(find.text('Cortar'), findsNothing);
    expect(find.text('Apagar'), findsNothing);
  });
}
