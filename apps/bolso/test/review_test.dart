// A Revisão no telefone (D-161): decidir aqui aparece feito na hora, se desfaz
// enquanto não foi, e espera no diário até o computador.
import 'dart:typed_data';

import 'package:bolso/src/desk.dart';
import 'package:bolso/src/library.dart';
import 'package:bolso/src/pending.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/review.dart';
import 'package:psito_quill_sync/packet.dart' show DocVersion;

import '../../../test/support/odt_stub.dart';
import '../../../test/support/tracked.dart';
import 'support.dart';

const folder = 'Terra.psitobook';
const file = 'capitulos/001-a-poeira.odt';

class _Desk implements Desk {
  Set<String> abilities = {'comentarios', 'versoes', 'revisao'};
  @override
  bool can(String what) => abilities.contains(what);
  @override
  Future<List<DocVersion>> versions(String folder, String doc) async =>
      const [];
  @override
  Future<Uint8List> version(String folder, String doc, String f) async =>
      Uint8List(0);
  @override
  Future<void> restore(String folder, String doc, String f) async {}
}

/// Três sugestões, duas num lote, e um comentário no meio.
String chapter() {
  final t = Tracked();
  final body =
      '<text:p>Ficava ${t.del('lá ', why: '[repetições] Dois “lá”.')}depois.'
      '</text:p><text:p>Embaixo, ${t.del('uma luz', why: 'Mais claro.')}'
      '${t.ins('um clarão', why: 'Mais claro.')} se mexeu.</text:p>'
      '<text:p>Teo <office:annotation office:name="a"><dc:creator>Bia'
      '</dc:creator><dc:date>2026-12-28T10:00:00</dc:date><text:p>Quem?'
      '</text:p></office:annotation>olhou<office:annotation-end '
      'office:name="a"/> para cima.</text:p>'
      '<text:p>Não disse ${t.del('mesmo ', why: '[repetições] Sobra.')}nada.'
      '</text:p>';
  return contentXml(t.around(body));
}

void main() {
  group('o diário', () {
    late Pending d;
    late String root;
    final all = suggestionsOn(chapter());
    setUp(() => d = Pending(root = tempRoot()));

    test('Dada uma decisão, então a última vale, sobrevive a fechar o app, e o '
        'desfazer volta', () {
      final was = d.decidedNow(folder);
      d.putVerdict(folder, 'c1', [all[1].key], Verdict.accept);
      d.putVerdict(folder, 'c1', [all[1].key], Verdict.reject);
      expect(
        Pending(root).verdictsOf(folder, 'c1').values.single.verdict,
        Verdict.reject,
      );
      expect(d.hasFreshText(folder), isFalse);
      final then = d.decidedNow(folder);
      expect(d.undoTo(folder, was, then), isTrue);
      expect(d.hasUnsent(folder), isFalse);
      // Depois de ir, não há o que desfazer.
      d.putVerdict(folder, 'c1', [all[1].key], Verdict.accept);
      final late = d.decidedNow(folder);
      expect(d.toSend(folder)!.reviews, hasLength(1));
      expect(d.undoTo(folder, was, late), isFalse);
      expect(d.verdictsOf(folder, 'c1'), hasLength(1));
    });

    test('Dado um computador antigo, então as decisões e os comentários novos '
        'esperam, e o resto vai', () {
      final t = parseThreads(chapter()).single;
      d
        ..putVerdict(folder, 'c1', [all[0].key], Verdict.accept)
        ..addComment(folder, 'c1', (
          para: 0,
          text: 'Ficava depois.',
          quote: 'Ficava',
          offset: 0,
        ), 'Onde?')
        ..putComment(folder, 'c1', t, CommentAction.resolve);
      final sent = d.toSend(folder, review: false)!;
      expect(sent.comments.single.action, CommentAction.resolve);
      expect(sent.reviews, isEmpty);
      d.settle(folder, const []);
      final rest = Pending(root).toSend(folder)!;
      expect(rest.reviews, hasLength(1));
      expect(rest.comments.single.action, CommentAction.create);
    });

    test('Dado um comentário mudado e depois apagado, então só o apagar vai; '
        'mudado duas vezes, vale a última', () {
      final t = parseThreads(chapter()).single;
      d
        ..putComment(folder, 'c1', t, CommentAction.edit, text: 'Quem é?')
        ..putComment(
          folder,
          'c1',
          d.commentsOver(folder, 'c1', [t]).single,
          CommentAction.edit,
          text: 'Quem é ele?',
        );
      expect(d.commentsIn(folder, 'c1').single.at.text, 'Quem?');
      expect(
        d.commentsOver(folder, 'c1', [t]).single.root.key.text,
        'Quem é ele?',
      );
      d.putComment(
        folder,
        'c1',
        d.commentsOver(folder, 'c1', [t]).single,
        CommentAction.remove,
      );
      expect(d.commentsIn(folder, 'c1').single.action, CommentAction.remove);
      expect(d.commentsOver(folder, 'c1', [t]), isEmpty);
    });
  });

  group('as telas', () {
    late FakePhone phone;
    late _Desk desk;
    setUp(() {
      phone = FakePhone(tempRoot());
      desk = _Desk();
      final dir = '${phone.root}/livros/$folder';
      writeSmallBook(dir);
      writeOdtWithContent('$dir/$file', chapter());
    });
    Future<Library> open(WidgetTester tester) async {
      final l = await pumpBolso(tester, phone)
        ..isLinked = ((_) => true)
        ..desk = desk;
      await tapAndRead(tester, find.text('A poeira'));
      return l;
    }

    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    Future<void> review(WidgetTester tester) =>
        tap(tester, find.byTooltip(RegExp('^Revisão')));
    Finder text(String t) => find.textContaining(t, findRichText: true);

    testWidgets('Dada a fila, então ela segue o texto; aceitar passa à '
        'próxima, o texto muda, e o desfazer volta', (tester) async {
      final l = await open(tester);
      expect(find.byTooltip('Revisão: 4 para rever'), findsOneWidget);
      await review(tester);
      expect(find.text('4 para rever'), findsOneWidget);
      expect(find.text('Exclusão'), findsOneWidget);
      expect(find.text('1 de 4'), findsOneWidget);
      expect(find.textContaining('repetições'), findsOneWidget);
      await tap(tester, find.text('Aceitar'));
      expect(find.text('Aceita'), findsOneWidget);
      expect(find.text('Troca'), findsOneWidget);
      expect(find.text('1 de 3'), findsOneWidget);
      expect(text('Ficava depois.'), findsOneWidget);
      await tap(tester, find.text('Desfazer'));
      expect(find.text('Exclusão'), findsOneWidget);
      expect(find.text('1 de 4'), findsOneWidget);
      expect(l.pending.hasUnsent(folder), isFalse);
    });

    testWidgets('Dado o lápis, então se aceita com outro texto', (
      tester,
    ) async {
      final l = await open(tester);
      await review(tester);
      expect(find.byTooltip('Editar antes de aceitar'), findsNothing);
      await tap(tester, find.byTooltip('Próxima'));
      await tap(tester, find.byTooltip('Editar antes de aceitar'));
      await tester.enterText(find.byKey(const Key('resposta')), 'uma centelha');
      await tap(tester, find.text('Aceitar assim'));
      expect(find.text('Aceita com a sua mudança'), findsOneWidget);
      expect(text('Embaixo, uma centelha se mexeu.'), findsOneWidget);
      final r = l.pending.toSend(folder)!.reviews.single;
      expect((r.verdict, r.text), (Verdict.edit, 'uma centelha'));
      expect(r.at.now, 'um clarão');
    });

    testWidgets('Dado o olho, então o texto se vê como fica, e volta', (
      tester,
    ) async {
      await open(tester);
      expect(text('uma luzum clarão'), findsOneWidget);
      await tap(tester, find.byTooltip('Ver como fica'));
      expect(find.text('Como fica'), findsOneWidget);
      expect(text('Embaixo, um clarão se mexeu.'), findsOneWidget);
      expect(text('Não disse nada.'), findsOneWidget);
      await tap(tester, find.byTooltip('Mostrar as marcas'));
      expect(text('uma luzum clarão'), findsOneWidget);
    });

    testWidgets('Dado um lote, então ele se decide de uma vez na lista; no '
        'fim, o resumo', (tester) async {
      final l = await open(tester);
      await review(tester);
      await tap(tester, find.text('1 de 4'));
      expect(find.text('O que falta rever'), findsOneWidget);
      expect(find.text('Sugestões 3'), findsOneWidget);
      await tap(tester, find.text('Comentários 1'));
      expect(find.text('Quem?'), findsOneWidget);
      expect(find.text('Lote “repetições”'), findsNothing);
      await tap(tester, find.text('Tudo 4'));
      expect(find.text('Lote “repetições”'), findsOneWidget);
      await tap(tester, find.widgetWithText(TextButton, 'Rejeitar'));
      expect(find.text('Lote rejeitado'), findsOneWidget);
      expect(l.pending.verdictsOf(folder, 'c1'), hasLength(2));
      expect(find.text('Troca'), findsOneWidget);
      await tap(tester, find.text('Aceitar'));
      expect(find.text('Quem?'), findsOneWidget);
      await tap(tester, find.byTooltip('Apagar o comentário'));
      expect(find.text('Capítulo revisto'), findsOneWidget);
      expect(
        find.textContaining('1 aceita, 2 rejeitadas, 1 comentário apagado'),
        findsOneWidget,
      );
      await tap(tester, find.text('Ler'));
      expect(find.text('Capítulo revisto'), findsNothing);
      expect(find.byTooltip('Revisão'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Dada uma marca no texto, então o toque nela abre o cartão', (
      tester,
    ) async {
      await open(tester);
      final p = tester.renderObject<RenderBox>(text('Não disse'));
      // "Não disse mesmo nada.": no meio do riscado.
      await tester.tapAt(p.localToGlobal(Offset(p.size.width * 0.3, 10)));
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      expect(find.text('4 de 4'), findsOneWidget);
    });

    testWidgets('Dada uma sugestão no fim de um parágrafo comprido e longe, '
        'então ela fica à vista, fora do aviso e do cartão', (tester) async {
      final t = Tracked();
      final long = List.filled(120, 'palavra').join(' ');
      final body = [
        '<text:p>Perto ${t.ins('daqui')}.</text:p>',
        for (var i = 0; i < 30; i++) '<text:p>$long</text:p>',
        '<text:p>$long ${t.ins('AQUI')} fim.</text:p>',
      ].join();
      writeOdtWithContent(
        '${phone.root}/livros/$folder/$file',
        contentXml(t.around(body)),
      );
      await open(tester);
      await review(tester);
      await tap(tester, find.text('Aceitar'));
      final last = find.textContaining('AQUI fim', findRichText: true);
      final box = tester.getRect(last);
      final card = tester.getRect(find.text('Inserção'));
      final notice = tester.getRect(find.text('Desfazer'));
      // A última linha do parágrafo.
      expect(box.bottom, lessThan(card.top));
      expect(box.bottom - 20, greaterThan(notice.bottom));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Dado um trecho selecionado, então ele se comenta; o '
        'comentário se muda e se apaga antes de ir', (tester) async {
      final l = await open(tester);
      final where = tester.getTopLeft(text('Teo olhou')) + const Offset(12, 12);
      await tester.longPressAt(where);
      await tester.pumpAndSettle();
      await tapInMenu(tester, 'Comentar');
      await tester.pumpAndSettle();
      expect(find.text('“Teo”'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('resposta')), 'Filho?');
      await tap(tester, find.text('Comentar'));
      final c = l.pending.commentsIn(folder, 'c1').single;
      expect(c.anchor, (
        para: 2,
        text: 'Teo olhou para cima.',
        quote: 'Teo',
        offset: 0,
      ));
      expect(find.byTooltip('Revisão: 5 para rever'), findsOneWidget);
      await tap(tester, find.byTooltip('2 comentários'));
      expect(find.text('Filho?'), findsOneWidget);
      expect(find.text('Você · vai na próxima sincronização'), findsOneWidget);
      expect(find.text('Resolver'), findsNothing);
      await tap(tester, find.byTooltip('Editar o comentário'));
      await tester.enterText(find.byKey(const Key('resposta')), 'Filho dele?');
      await tap(tester, find.text('Guardar'));
      expect(find.text('Filho dele?'), findsOneWidget);
      expect(l.pending.commentsIn(folder, 'c1').single.text, 'Filho dele?');
      await tap(tester, find.byTooltip('Apagar o comentário'));
      expect(l.pending.hasUnsent(folder), isFalse);
    });

    testWidgets('Dado o copiar, então o que sai não vai junto', (tester) async {
      await open(tester);
      final e = editorOf(tester);
      expect(e.items[1].kept, 'Embaixo, um clarão se mexeu.');
      expect(e.items[3].kept, 'Não disse nada.');
    });

    testWidgets('Dado um computador antigo, então se vê, e não se promete '
        'decidir', (tester) async {
      desk.abilities = {'comentarios'};
      await open(tester);
      await review(tester);
      expect(find.text('Exclusão'), findsOneWidget);
      expect(find.text('Aceitar'), findsNothing);
      expect(find.textContaining('versão nova do Quill'), findsOneWidget);
    });

    testWidgets('Dada a letra a 200% e uma tela pequena, então tudo cabe', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(320, 640)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester);
      await review(tester);
      Future<void> fits() async {
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      }

      await fits();
      await tap(tester, find.text('1 de 4'));
      await fits();
    });
  });
}
