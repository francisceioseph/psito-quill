// As cores da Revisão (M7, emenda ao D-089): a inserção e a deleção saíam
// na mesma cor, a do autor, porque o perfil não dizia nada em
// `Revision/TextDisplay`. A sonda m7-cores mostrou que o par do perfil muda
// os pixels; a m7-vivo, que o motor só lê ao ligar.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';
import 'package:psito_quill/src/ui/tokens/tokens.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// A distância entre dois tons, em graus (0 a 180).
double _hueDistance(Color a, Color b) {
  final d = (HSVColor.fromColor(a).hue - HSVColor.fromColor(b).hue).abs();
  return d > 180 ? 360 - d : d;
}

int _rgb(Color c) => c.toARGB32() & 0xFFFFFF;

/// O tema cujo esquema o motor desenha para [t] (o próprio, ou o claro
/// irmão de um escuro, D-074).
QuillTokens _engineTheme(QuillTokens t) =>
    builtInThemes.firstWhere((x) => x.paperScheme == enginePaper(t).scheme);

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('quill-revisao-'));
  tearDown(() => dir.deleteSync(recursive: true));

  String registry() =>
      File('${dir.path}/user/registrymodifications.xcu').readAsStringSync();

  const display = '/org.openoffice.Office.Writer/Revision/TextDisplay';
  String colorItem(String group, int rgb) =>
      '<item oor:path="$display/$group"><prop oor:name="Color" oor:op="fuse">'
      '<value>$rgb</value></prop></item>';

  test('Dado o tema claro, quando o perfil é escrito, então o '
      'registrymodifications.xcu tem o Insert/Color e o Delete/Color dos '
      'tokens, e escrever duas vezes não duplica os itens', () {
    final p = LoProfile(dir);
    final current = enginePaper(claro).scheme;
    p.ensureSettings(paperSchemes(builtInThemes), current: current);
    p.ensureSettings(paperSchemes(builtInThemes), current: current);
    final text = registry();
    expect(
      text,
      contains(colorItem('Insert', _rgb(claro.colors.changeInsert))),
    );
    expect(
      text,
      contains(colorItem('Delete', _rgb(claro.colors.changeDelete))),
    );
    // O negrito marcado (m7-atributo) também saía na cor do autor.
    expect(
      text,
      contains(colorItem('ChangedAttribute', _rgb(claro.colors.changeFormat))),
    );
    for (final g in ['Insert', 'Delete', 'ChangedAttribute']) {
      expect(
        '<item oor:path="$display/$g">'.allMatches(text).length,
        1,
        reason: g,
      );
    }
  });

  test('Dado que o LibreOffice regravou o perfil sem os comentários, quando o '
      'perfil é escrito três vezes, então os itens da Revisão não se '
      'repetem', () {
    final p = LoProfile(dir);
    final file = File('${dir.path}/user/registrymodifications.xcu');
    for (var i = 0; i < 3; i++) {
      p.ensureSettings(paperSchemes(builtInThemes), current: claro.paperScheme);
      file.writeAsStringSync(
        file.readAsStringSync().replaceAll(RegExp(r'<!--[^>]*-->\n'), ''),
      );
    }
    final text = registry();
    expect('$display/Insert"'.allMatches(text).length, 1);
    expect('$display/Delete"'.allMatches(text).length, 1);
  });

  test('Dado o tema escuro, quando o perfil é escrito, então as cores são as '
      'do esquema claro irmão', () {
    LoProfile(dir).ensureSettings(
      paperSchemes(builtInThemes),
      current: enginePaper(escuro).scheme,
    );
    final text = registry();
    expect(
      text,
      contains(colorItem('Insert', _rgb(claro.colors.changeInsert))),
    );
    expect(
      text,
      contains(colorItem('Delete', _rgb(claro.colors.changeDelete))),
    );
  });

  for (final t in builtInThemes) {
    test('Para o tema ${t.id}, a inserção e a deleção diferem no tom, e cada '
        'uma tem contraste de pelo menos 3:1 contra o papel como a pessoa o '
        'vê', () {
      // O motor desenha o par do esquema dele; num tema escuro, o Quill
      // inverte os ladrilhos (D-074), e é isso que a pessoa vê.
      final engine = _engineTheme(t).colors;
      final invert = enginePaper(t).invert;
      Color seen(Color c) =>
          invert == null ? c : Color(0xFF000000 | invert.apply(_rgb(c)));
      final ins = seen(engine.changeInsert), del = seen(engine.changeDelete);
      // 60°: tons de famílias diferentes (o azul e o vermelho ficam a ~140°),
      // que não se confundem mesmo com a luminosidade parecida.
      expect(_hueDistance(ins, del), greaterThanOrEqualTo(60));
      // 3:1: o mínimo de uma marca que não é texto (WCAG 1.4.11).
      expect(_contrast(ins, t.colors.paper), greaterThanOrEqualTo(3));
      expect(_contrast(del, t.colors.paper), greaterThanOrEqualTo(3));
    });

    test('Para o tema ${t.id}, os ícones do painel Alterações aparecem na '
        'superfície (3:1) e diferem no tom', () {
      final c = t.colors;
      expect(_contrast(c.changeInsert, c.surface), greaterThanOrEqualTo(3));
      expect(_contrast(c.changeDelete, c.surface), greaterThanOrEqualTo(3));
      expect(
        _hueDistance(c.changeInsert, c.changeDelete),
        greaterThanOrEqualTo(60),
      );
      // Os cinco tipos do painel (D-158): cada um com um tom só dele.
      final all = [
        c.changeSwap,
        c.changeInsert,
        c.changeDelete,
        c.changeMove,
        c.changeFormat,
      ];
      for (final (i, a) in all.indexed) {
        expect(_contrast(a, c.surfaceContainer), greaterThanOrEqualTo(3));
        for (final b in all.skip(i + 1)) {
          expect(_hueDistance(a, b), greaterThanOrEqualTo(30));
        }
      }
    });
  }

  test('O alto contraste claro tem o par dele, não o do claro', () {
    expect(
      altoContrasteClaro.colors.changeInsert,
      isNot(claro.colors.changeInsert),
    );
    expect(
      altoContrasteClaro.colors.changeDelete,
      isNot(claro.colors.changeDelete),
    );
  });
}
