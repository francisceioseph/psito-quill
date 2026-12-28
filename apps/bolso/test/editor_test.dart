// O cursor e a seleção do capítulo inteiro (D-150), com um teclado de mentira e
// sem página: o que ele manda, o texto que fica, as marcas e o desfazer.
import 'dart:math';

import 'package:bolso/src/library.dart';
import 'package:bolso/src/pages/page_editor.dart';
import 'package:bolso/src/pages/page_item.dart';
import 'package:bolso/src/pages/typing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill_book/paragraphs.dart';

import 'support.dart';

void main() {
  late PageEditor e;

  /// Um texto de um parágrafo por item, já com o cursor em [at].
  void start(
    WidgetTester tester,
    List<Para> paras, {
    Pos at = const Pos(0, 0),
  }) {
    final phone = FakePhone(tempRoot());
    e = PageEditor(Library(phone, phone.root)..load(), 'Terra', 'c1')
      ..input.viewId = tester.view.viewId
      ..put([for (final (i, p) in paras.indexed) PageItem(i, p)], paras, at: 0)
      ..open(at.para, at.offset);
  }

  Future<void> end(WidgetTester tester) async {
    e.dispose();
    await tester.pump(const Duration(seconds: 2));
  }

  TextEditingValue seen() => e.input.currentTextEditingValue;
  void keyboard(String text, int at) => e.input.updateEditingValue(
    TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: at),
    ),
  );
  void key(String k) {
    final v = seen(), s = v.selection;
    keyboard(v.text.replaceRange(s.start, s.end, k), s.start + k.length);
  }

  void back() {
    final v = seen(), s = v.selection;
    final from = s.isCollapsed ? s.start - 1 : s.start;
    keyboard(v.text.replaceRange(from, s.end, ''), from);
  }

  Para p(String t, {int flags = 0}) =>
      Para(bodyStyle, [if (t.isNotEmpty) ParaRun.of(t, flags)]);
  List<String> texts() => [for (final x in e.items) x.plain];
  List<(int, String)> marks(int i) => [
    for (final r in e.items[i].para.runs) (r.flags, r.text),
  ];

  testWidgets(
    'Dado um trecho em itálico, quando se escreve no meio e se apaga, '
    'então as marcas acompanham',
    (tester) async {
      start(tester, [
        Para(bodyStyle, const [ParaRun('ab'), ParaRun('cd', italic: true)]),
      ], at: const Pos(0, 3));
      key('X');
      expect(marks(0), [(0, 'ab'), (2, 'cXd')]);
      e.select(const Pos(0, 1), const Pos(0, 3));
      back();
      expect(marks(0), [(0, 'a'), (2, 'Xd')]);
      e.toggle(ParaRun.boldFlag);
      key('1');
      expect(marks(0), [(0, 'a'), (1, '1'), (2, 'Xd')]);
      e
        ..select(const Pos(0, 0), const Pos(0, 4))
        ..toggle(ParaRun.italicFlag);
      expect(marks(0), [(2, 'a'), (3, '1'), (2, 'Xd')]);
      await end(tester);
    },
  );

  testWidgets(
    'Dado o Enter, o apagar no começo e um trecho de três parágrafos, '
    'então o texto se parte, junta e troca, e desfazer volta',
    (tester) async {
      start(tester, [p('abcd'), p('efgh'), p('ijkl')], at: const Pos(0, 2));
      key('\n');
      expect(texts(), ['ab', 'cd', 'efgh', 'ijkl']);
      expect(e.extent, const Pos(1, 0));
      back();
      expect(texts(), ['abcd', 'efgh', 'ijkl']);
      e.select(const Pos(2, 2), const Pos(0, 1));
      key('Z');
      expect(texts(), ['aZkl']);
      e.undo();
      expect(texts(), ['abcd', 'efgh', 'ijkl']);
      expect((e.base, e.extent), (const Pos(2, 2), const Pos(0, 1)));
      await end(tester);
    },
  );

  testWidgets('Dado um parágrafo que só o computador muda, então nada o toca, '
      'e o teclado volta a ver o texto de verdade', (tester) async {
    var refused = 0;
    start(tester, [
      p('ab'),
      Para.locked('imagem', 'foto'),
      p('cd'),
    ], at: const Pos(2, 0));
    e.onRefused = () => refused++;
    back();
    expect(texts(), ['ab', 'foto', 'cd']);
    expect((refused, seen().text, e.extent), (1, 'foto\ncd', const Pos(2, 0)));
    e.select(const Pos(0, 1), const Pos(2, 1));
    key('X');
    expect(refused, 2);
    expect(texts(), ['ab', 'foto', 'cd']);
    e.toggle(ParaRun.boldFlag);
    expect(marks(1), [(0, 'foto')]);
    expect(marks(2), [(1, 'c'), (0, 'd')]);
    await end(tester);
  });

  testWidgets('Dado o que se digita, então sai como num livro; cada troca é um '
      'passo só dela', (tester) async {
    for (final (keys, want) in const [
      ('"Vem", disse. ("Já")', '“Vem”, disse. (“Já”)'),
      ("copo d'água 'sim'", 'copo d’água ‘sim’'),
      ('- Vem', '— Vem'),
      ('Ela -- só ela -- veio...', 'Ela — só ela — veio…'),
      ('guarda-chuva e 1.5', 'guarda-chuva e 1.5'),
    ]) {
      start(tester, [p('')]);
      keys.split('').forEach(key);
      expect(texts().single, want);
      expect(e.offset, want.length);
      await end(tester);
    }
    start(tester, [p('')]);
    key('-');
    key('-');
    expect(texts().single, '—');
    e.undo();
    expect(texts().single, '--');
    e.insertDash();
    expect(texts().single, '--—');
    e
      ..selectAll()
      ..insertDash();
    expect(texts().single, '— ');
    await end(tester);
  });

  testWidgets('Dado o "selecionar tudo" do teclado, então é o capítulo todo', (
    tester,
  ) async {
    start(tester, [
      for (var i = 0; i < 9; i++) p('par $i'),
    ], at: const Pos(4, 1));
    final v = seen();
    expect(v.text, 'par 3\npar 4\npar 5');
    e.input.updateEditingValue(
      v.copyWith(
        selection: TextSelection(baseOffset: 0, extentOffset: v.text.length),
      ),
    );
    expect(e.allSelected, isTrue);
    await end(tester);
  });

  testWidgets('Dadas mil mudanças sorteadas, então o teclado e o texto dizem '
      'sempre o mesmo, e desfazer tudo volta ao começo', (tester) async {
    final r = Random(7);
    start(tester, [p('começo 😀'), p('meio', flags: 1), p(''), p('fim')]);
    var expected = texts().join('\n');
    int flat(Pos x) {
      var at = x.offset;
      for (var i = 0; i < x.para; i++) {
        at += e.items[i].plain.length + 1;
      }
      return at;
    }

    Pos any() {
      final i = r.nextInt(e.items.length);
      return Pos(i, r.nextInt(e.items[i].plain.length + 1));
    }

    for (var i = 0; i < 1000; i++) {
      if (r.nextInt(3) == 0) e.select(any(), any());
      final a = flat(e.from), z = flat(e.to);
      final add = ['', 'x', 'aa', ' ', '\n', 'b\nc'][r.nextInt(6)];
      final v = seen(), s = v.selection;
      keyboard(v.text.replaceRange(s.start, s.end, add), s.start + add.length);
      expected = expected.replaceRange(a, z, add);
      expect(texts().join('\n'), expected, reason: 'mudança $i');
      expect(flat(e.extent), a + add.length, reason: 'cursor $i');
      expect(
        seen().text,
        contains(e.items[e.extent.para].plain),
        reason: 'teclado $i',
      );
      if (r.nextInt(5) == 0) e.toggle(1 << r.nextInt(4));
      if (r.nextInt(20) == 0) {
        final was = texts();
        e
          ..undo()
          ..redo();
        expect(texts(), was, reason: 'desfazer $i');
      }
    }
    await end(tester);
  });
}
