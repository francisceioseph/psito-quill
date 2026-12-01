// A régua escreve as tabulações (Etapa 7, M5, D-102): o clique põe, o botão
// escolhe o tipo, as marcas arrastam e andam pelo teclado, e a medida é a do
// recuo (a sonda m5-medida).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/app.dart';
import 'package:psito_quill/src/document/paragraph_format.dart';
import 'package:psito_quill/src/kit/fake/fake_quill_kit.dart';
import 'package:psito_quill/src/kit/quill_kit.dart';
import 'package:psito_quill/src/ui/organisms/ruler.dart';

import '../support/harness.dart';

void main() {
  late Harness h;
  late FakeQuillKit kit;
  Harness? current;

  /// A régua com o recuo esquerdo de 2 cm e [tabs] (da margem, como o motor).
  Future<void> pumpApp(
    WidgetTester tester, {
    List<({int position, int style})> tabs = const [],
    double leftCm = 2,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1500, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.localesTestValue = [const Locale('pt', 'BR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    h = current = Harness();
    kit = h.kit;
    h.settings.inspector = false;
    await tester.pumpWidget(
      QuillApp(
        workspace: h.workspace,
        settings: h.settings,
        window: h.window,
        showMemory: false,
      ),
    );
    h.doc.open('/livro/cap.odt');
    await tester.pump();
    await tester.pump();
    kit.emit(
      RulerUpdated(
        RulerInfo(
          pageWidth: 21001,
          leftMargin: 2000,
          textWidth: 18000,
          pageOffset: 501,
          tabs: tabs,
        ),
      ),
    );
    kit.emitState(
      '.uno:LeftRightParaMargin',
      '{"left":"${leftCm.toString().replaceAll('.', ',')}",'
          '"right":"0,0","firstline":"0,0","unit":"cm"}',
    );
    await tester.pump();
    await tester.pump();
  }

  tearDown(() {
    current?.dispose();
    current = null;
  });

  String macro(String name, String args) =>
      'macro:///PsitoQuill.Referencias.$name($args)';

  HRulerGeometry geometry(WidgetTester tester) {
    final ruler = tester.widget<HorizontalRuler>(find.byType(HorizontalRuler));
    return HRulerGeometry(ruler.viewport.value!, ruler.data!);
  }

  /// O ponto da régua (em coordenadas da tela) em [cmFromMargin].
  Offset at(WidgetTester tester, double cmFromMargin, {double dy = 12}) {
    final g = geometry(tester);
    final box = tester.getTopLeft(find.byType(HorizontalRuler));
    return box + Offset(g.marginLeft + cmFromMargin * g.pxPerCm, dy);
  }

  group('a posição da tabulação (defeito 3)', () {
    testWidgets('tabPositionAt com o recuo de 2 cm dá a medida do recuo (3 cm '
        'para o clique a 5 cm da margem), e o desenho cai no mesmo x', (
      tester,
    ) async {
      await pumpApp(tester, tabs: const [(position: 5000, style: 0)]);
      final g = geometry(tester);
      final x = g.marginLeft + 5 * g.pxPerCm;
      expect(tabPositionAt(g, x), 3000);
      expect(
        tabPositionAt(g, x + 0.03 * g.pxPerCm),
        3000,
        reason: 'arredonda ao milímetro',
      );
      expect(tabX(g, 3000), closeTo(x, 0.01));
      // E o contrário: 3000 do recuo é 5000 da margem, onde o motor a diz.
      expect(tabX(g, 3000), g.marginLeft + 5000 * g.pxPerMm100);
    });
  });

  group('o clique põe a tabulação', () {
    testWidgets('Dada a régua, quando clico entre as margens sem marca, então '
        'o kit recebe a PorTabulacao na posição arredondada, com o tipo do '
        'botão', (tester) async {
      await pumpApp(tester);
      await tester.tapAt(at(tester, 5.04));
      await tester.pump(const Duration(milliseconds: 400));
      expect(kit.unoCommands.last, macro('PorTabulacao', '"3000","0","32"'));
    });

    testWidgets('Quando clico no botão do tipo, então o tipo anda: esquerda, '
        'centro, direita, decimal, e a dica diz', (tester) async {
      await pumpApp(tester);
      final button = find.byTooltip(RegExp('Tipo de tabulação'));
      expect(button, findsOneWidget);
      expect(find.bySemanticsLabel('Tipo de tabulação'), findsWidgets);
      expect(
        find.byTooltip(RegExp('Tipo de tabulação: à esquerda')),
        findsOneWidget,
      );
      await tester.tap(button);
      await tester.pump();
      expect(
        find.byTooltip(RegExp('Tipo de tabulação: ao centro')),
        findsOneWidget,
      );
      await tester.tap(button);
      await tester.pump();
      expect(
        find.byTooltip(RegExp('Tipo de tabulação: à direita')),
        findsOneWidget,
      );
      await tester.tapAt(at(tester, 6));
      await tester.pump(const Duration(milliseconds: 400));
      expect(kit.unoCommands.last, macro('PorTabulacao', '"4000","2","32"'));
      await tester.tap(button);
      await tester.pump();
      expect(
        find.byTooltip(RegExp('Tipo de tabulação: decimal')),
        findsOneWidget,
      );
      await tester.tap(button);
      await tester.pump();
      expect(
        find.byTooltip(RegExp('Tipo de tabulação: à esquerda')),
        findsOneWidget,
      );
    });

    testWidgets('Quando clico numa marca de tabulação, então não põe outra', (
      tester,
    ) async {
      await pumpApp(tester, tabs: const [(position: 5000, style: 0)]);
      final before = kit.unoCommands.length;
      await tester.tapAt(at(tester, 5));
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        kit.unoCommands.skip(before).where((c) => c.contains('PorTabulacao')),
        isEmpty,
      );
    });

    testWidgets('Um duplo clique num lugar sem marca põe a tabulação no '
        'primeiro clique e abre o painel no segundo, como no Word', (
      tester,
    ) async {
      await pumpApp(tester);
      final p = at(tester, 7);
      await tester.tapAt(p);
      await tester.pump(const Duration(milliseconds: 50));
      expect(kit.unoCommands.last, macro('PorTabulacao', '"5000","0","32"'));
      await tester.tapAt(p);
      await tester.pump(const Duration(milliseconds: 400));
      expect(h.settings.inspector, isTrue, reason: 'o painel Formatar abriu');
    });

    testWidgets('Fora das margens, o clique não põe nada', (tester) async {
      await pumpApp(tester);
      final before = kit.unoCommands.length;
      await tester.tapAt(at(tester, -1.2));
      await tester.pump(const Duration(milliseconds: 400));
      expect(kit.unoCommands.length, before);
    });
  });

  group('as marcas das tabulações', () {
    testWidgets('Quando arrasto uma tabulação para baixo, para fora da '
        'régua, então o kit recebe a TirarTabulacao; para o lado, a '
        'MoverTabulacao', (tester) async {
      await pumpApp(tester, tabs: const [(position: 5000, style: 0)]);
      final from = at(tester, 5, dy: 20);
      var g = await tester.startGesture(from);
      await g.moveBy(const Offset(0, 40));
      await g.up();
      await tester.pump(const Duration(milliseconds: 400));
      expect(kit.unoCommands.last, macro('TirarTabulacao', '"3000"'));

      g = await tester.startGesture(from);
      await g.moveBy(const Offset(geometryStep, 0));
      await g.up();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        kit.unoCommands.last,
        startsWith('macro:///PsitoQuill.Referencias.MoverTabulacao("3000","'),
      );
    });

    testWidgets('Dado o foco numa tabulação, quando aperto Delete, então ela '
        'sai; com a seta, ela anda 1 mm', (tester) async {
      await pumpApp(tester, tabs: const [(position: 5000, style: 0)]);
      final mark = find.bySemanticsLabel(RegExp('Tabulação à esquerda'));
      expect(mark, findsOneWidget);
      Focus.of(
        tester.element(
          find.descendant(of: mark, matching: find.byType(SizedBox)).first,
        ),
      ).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(kit.unoCommands.last, macro('MoverTabulacao', '"3000","3100"'));
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pump();
      expect(kit.unoCommands.last, macro('TirarTabulacao', '"3000"'));
    });

    testWidgets('Então a tabulação padrão (tipo 4) não recebe o foco, e cada '
        'tipo tem o nome', (tester) async {
      await pumpApp(
        tester,
        tabs: const [
          (position: 3000, style: 0),
          (position: 4000, style: 3),
          (position: 5000, style: 1),
          (position: 6000, style: 2),
          (position: 7500, style: 4),
        ],
      );
      for (final name in [
        'Tabulação à esquerda',
        'Tabulação ao centro',
        'Tabulação à direita',
        'Tabulação decimal',
      ]) {
        expect(
          find.bySemanticsLabel(RegExp(name)),
          findsOneWidget,
          reason: name,
        );
      }
      expect(find.bySemanticsLabel(RegExp(r'^Tabulação')), findsNWidgets(4));
    });

    test('Então as quatro tabulações (esquerda, centro, direita, decimal) '
        'são desenhadas diferentes (defeito 4)', () {
      final shapes = [
        for (final a in TabAlign.values) tabGlyphLines(a, 100, 20),
      ];
      for (var i = 0; i < shapes.length; i++) {
        for (var j = i + 1; j < shapes.length; j++) {
          expect(shapes[i], isNot(shapes[j]), reason: '$i e $j');
        }
      }
    });
  });
}

/// Um passo de arrastar para o lado, em pixels.
const geometryStep = 60.0;
