import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/kit/lok/lo_profile.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('quill-perfil-'));
  tearDown(() => dir.deleteSync(recursive: true));

  File registry() => File('${dir.path}/user/registrymodifications.xcu');

  test('cria o registro com os esquemas dos temas', () {
    LoProfile(dir).ensureSettings(paperSchemes(builtInThemes));
    final text = registry().readAsStringSync();
    expect(text, startsWith('<?xml'));
    expect(text, contains('oor:name="PsitoQuillClaro"'));
    expect(text, contains('oor:name="PsitoQuillEscuro"'));
    // O papel do tema Escuro.
    expect(
      text,
      contains('<value>${escuro.colors.paper.toARGB32() & 0xFFFFFF}</value>'),
    );
    expect(text.trim(), endsWith('</oor:items>'));
  });

  test('não duplica ao chamar de novo e preserva o resto', () {
    final p = LoProfile(dir);
    p.ensureSettings(paperSchemes(builtInThemes));
    final file = registry();
    file.writeAsStringSync(
      file.readAsStringSync().replaceFirst(
        '</oor:items>',
        '<item oor:path="/org.openoffice.Office.Common/Misc"><prop oor:name="X"><value>1</value></prop></item>\n</oor:items>',
      ),
    );
    p.ensureSettings(paperSchemes(builtInThemes));
    final text = file.readAsStringSync();
    expect('PsitoQuillEscuro'.allMatches(text).length, 1);
    expect(text, contains('Office.Common/Misc'));
  });

  test(
    'o LibreOffice regrava sem os comentários: os nós antigos saem pelo nome',
    () {
      final p = LoProfile(dir);
      p.ensureSettings(paperSchemes(builtInThemes));
      final file = registry();
      file.writeAsStringSync(
        file.readAsStringSync().replaceAll(RegExp(r'<!--[^>]*-->\n'), ''),
      );
      p.ensureSettings(paperSchemes(builtInThemes));
      expect('PsitoQuillClaro'.allMatches(file.readAsStringSync()).length, 1);
    },
  );

  test('a cor da ortografia e o esquema atual (D-067)', () {
    final p = LoProfile(dir);
    p.ensureSettings(
      paperSchemes(builtInThemes, spell: spellMarkColors['azul']),
      current: 'PsitoQuillSepia',
    );
    var text = registry().readAsStringSync();
    expect(
      'oor:name="Spell"'.allMatches(text).length,
      builtInThemes.length,
      reason: 'em cada esquema',
    );
    expect(text, contains('<value>${spellMarkColors['azul']}</value>'));
    expect(
      text,
      contains(
        '<prop oor:name="CurrentColorScheme" oor:op="fuse"><value>PsitoQuillSepia</value>',
      ),
    );

    // O LibreOffice regrava o esquema atual sem o comentário: não duplica.
    final file = registry();
    file.writeAsStringSync(
      file.readAsStringSync().replaceAll(
        RegExp(r'<!-- /?psito-quill: esquemas -->\n'),
        '',
      ),
    );
    p.ensureSettings(paperSchemes(builtInThemes), current: 'PsitoQuillClaro');
    text = file.readAsStringSync();
    expect('CurrentColorScheme'.allMatches(text).length, 1);
    expect(text, contains('<value>PsitoQuillClaro</value></prop></item>'));
    expect(
      text,
      isNot(contains('oor:name="Spell"')),
      reason: 'o vermelho do LibreOffice: sem a entrada',
    );
  });

  test(
    'Dado o perfil de uma instalação de antes, regravado pelo LibreOffice, '
    'quando o Quill liga, então os esquemas novos entram e nenhum duplica',
    () {
      const added = {'PsitoQuillSepiaEscuro', 'PsitoQuillClassicoEscuro'};
      final all = paperSchemes(builtInThemes);
      final before = [
        for (final s in all)
          if (!added.contains(s.name)) s,
      ];
      expect(before, hasLength(all.length - added.length));
      final p = LoProfile(dir)..ensureSettings(before);
      final file = registry();
      file.writeAsStringSync(
        file.readAsStringSync().replaceAll(RegExp(r'<!--[^>]*-->\n'), ''),
      );

      p.ensureSettings(all);

      final text = file.readAsStringSync();
      for (final s in all) {
        expect(
          'oor:name="${s.name}"'.allMatches(text),
          hasLength(1),
          reason: s.name,
        );
      }
    },
  );

  test('a URL do perfil é file:// sem barra no fim', () {
    expect(
      LoProfile(Directory('/tmp/a b/perfil')).url,
      'file:///tmp/a%20b/perfil',
    );
  });
}
