// Os papéis do texto nos painéis (B2, Etapa 8 dos ajustes, D-104).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/book/book.dart';
import 'package:psito_quill/src/book/book_io.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/molecules/style_card.dart';
import 'package:psito_quill/src/ui/molecules/adaptive_ribbon.dart';
import 'package:psito_quill/src/ui/organisms/document_view.dart';
import 'package:psito_quill/src/ui/organisms/styles_dialog.dart';
import 'package:psito_quill/src/ui/tokens/tokens.dart';

import '../support/harness.dart';
import '../support/odt_stub.dart';
import '../support/real_fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  String makeBook(Harness h) {
    final dir = '${h.dir.path}/Teste.psitobook';
    createBookDir(dir);
    for (final base in ['001-abertura', '002-a-poeira']) {
      File('test/fixtures/capitulo-curto.odt')
          .copySync('$dir/capitulos/$base.odt');
    }
    writeBook(
      dir,
      Book(
        title: 'Livro de teste',
        nodes: [
          BookNode(
            id: 'a',
            kind: BookNodeKind.chapter,
            title: 'Abertura',
            file: 'capitulos/001-abertura.odt',
          ),
          BookNode(
            id: 'b',
            kind: BookNodeKind.chapter,
            title: 'A poeira',
            file: 'capitulos/002-a-poeira.odt',
            words: 2000,
            scenes: ['A estrada vazia', 'O vento parou'],
          ),
        ],
      ),
    );
    // As notas são documentos (D-114): a ficha no livro.json, o corpo num ODT.
    Directory('$dir/notas').createSync(recursive: true);
    writeOdtStub('$dir/notas/ana.odt', ['Mora longe.']);
    writeBook(
      dir,
      readBook(dir)
        ..notes.addAll([
          BookNote(
            id: 'n1',
            name: 'Ana',
            kind: NoteKind.character,
            file: 'notas/ana.odt',
          ),
        ]),
    );
    return dir;
  }

  Future<Harness> pumpApp(
    WidgetTester tester, {
    Size size = const Size(1366, 768),
    Settings? settings,
    void Function(Settings s)? configure,
    bool book = true,
    bool open = true,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    final h = Harness();
    addTearDown(h.dispose);
    final s = settings ?? h.settings;
    s.inspector = false;
    configure?.call(s);
    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: s,
        window: h.window,
        showMemory: false,
      ),
    );
    if (book) {
      final dir = makeBook(h);
      await tester.runAsync(() => h.workspace.openPath(dir));
    }
    if (open) h.doc.open('/livro/cap.odt');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    return h;
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pump();
  }

  group('B2 · os papéis do texto', () {
    testWidgets('Dado o fichário com as cenas abertas, então o nome da cena '
        'tem o tamanho do body', (tester) async {
      await pumpApp(tester, open: false);
      await tester.tap(find.text('Abertura'));
      await tester.pump();
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.arrowRight);
      final scene = find.text('A estrada vazia');
      final t = QuillTokens.of(tester.element(scene));
      expect(tester.widget<Text>(scene).style!.fontSize, t.font.body.fontSize);
    });

    testWidgets('Dado o Formatar, então "Cor da fonte" tem o peso 600 e o '
        'tamanho do bodySmall', (tester) async {
      await pumpApp(tester, configure: (s) => s.inspector = true);
      final label = find.text('Cor da fonte');
      final t = QuillTokens.of(tester.element(label));
      final style = tester.widget<Text>(label).style!;
      expect(style.fontWeight, FontWeight.w600);
      expect(style.fontSize, t.font.bodySmall.fontSize);
    });

    for (final theme in ['claro', 'classico97']) {
      testWidgets('Dada a janela dos estilos, então o nome do cartão tem o '
          'tamanho do body e nada estoura; na faixa, o cartão continua com o '
          'nome pequeno ($theme)', (tester) async {
        final h = await pumpApp(
          tester,
          book: false,
          configure: (s) => s.useTheme(theme),
        );
        QuillTokens tokens() =>
            QuillTokens.of(tester.element(find.byType(DocumentView)));
        double sizeOfName(Finder card) {
          final name = (tester.widget(card) as StyleCard).name;
          return tester
              .widget<Text>(
                find.descendant(of: card, matching: find.text(name)).last,
              )
              .style!
              .fontSize!;
        }

        // A faixa (o Clássico 97 não tem).
        if (theme == 'claro') {
          final cards = find.byType(StyleCard);
          expect(cards, findsWidgets);
          expect(sizeOfName(cards.first), tokens().font.badge.fontSize);
        }
        showStylesDialog(tester.element(find.byType(DocumentView)), h.doc);
        await tester.pumpAndSettle();
        final inDialog = find.descendant(
          of: find.byType(StylesDialog),
          matching: find.byType(StyleCard),
        );
        expect(inDialog, findsWidgets);
        for (var i = 0; i < inDialog.evaluate().length; i++) {
          expect(sizeOfName(inDialog.at(i)), tokens().font.body.fontSize);
        }
        expect(tester.takeException(), isNull);
      });
    }
  });
  // Achado na Fase 3: a faixa calcula a largura dos grupos pelo nome, e tem de
  // medir com o papel em que o desenha (D-049, D-104).
  testWidgets('Dada a faixa, então a largura medida do nome de um grupo é a do '
      'papel group', (tester) async {
    // O Clássico 97 tem família própria (Liberation Sans): só com a fonte de
    // verdade o negrito é mais largo que o normal.
    await pumpApp(
      tester,
      book: false,
      configure: (s) => s.useTheme('classico97'),
    );
    final context = tester.element(find.byType(DocumentView));
    final t = QuillTokens.of(context);
    final base = DefaultTextStyle.of(context).style;
    const title = 'Área de transferência';
    final drawn = TextPainter(
      text: TextSpan(
        text: title,
        style: base.merge(t.font.group.copyWith(fontFamily: t.font.family)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    expect(ribbonTitleWidth(title, t, base), greaterThanOrEqualTo(drawn.width));
    drawn.dispose();
  });
}
