import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/commands/command_registry.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/organisms/binder_section.dart';
import 'package:psito_quill/src/ui/panel_widths.dart';
import 'package:psito_quill/src/ui/tokens/themes/families.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('quill-pref-'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('os padrões: o Moderno seguindo o sistema e atalhos do Word em '
      'português', () {
    final s = Settings(null);
    expect(
      (s.themeFamily, s.themeMode, s.zenFamily, s.shortcuts),
      ('moderno', QuillThemeMode.sistema, 'sepia', ShortcutScheme.wordPt),
    );
    s.dispose();
  });

  test(
    'Dado um settings.json antigo com "tema": "sepia" e "zenPapel": "escuro", '
    'quando abro, então a família é o Sépia, o modo é claro, a família do zen '
    'é o Moderno, e ao gravar sai temaFamilia, temaModo e zenFamilia, sem o '
    'tema e o zenPapel',
    () {
      final f = File('${dir.path}/preferencias.json')
        ..writeAsStringSync('{"tema": "sepia", "zenPapel": "escuro"}');
      final s = Settings(f);
      expect(
        (s.themeFamily, s.themeMode, s.zenFamily),
        ('sepia', QuillThemeMode.claro, 'moderno'),
      );
      s.inspector = false; // qualquer mudança grava
      final saved = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      expect(saved['temaFamilia'], 'sepia');
      expect(saved['temaModo'], 'claro');
      expect(saved['zenFamilia'], 'moderno');
      expect(saved.keys, isNot(anyOf(contains('tema'), contains('zenPapel'))));
      s.dispose();
    },
  );

  test('Dado um settings.json sem tema nenhum, então a família é o Moderno e o '
      'modo é sistema', () {
    final f = File('${dir.path}/preferencias.json')..writeAsStringSync('{}');
    final s = Settings(f);
    expect((s.themeFamily, s.themeMode), ('moderno', QuillThemeMode.sistema));
    s.dispose();
  });

  test('guarda e lê de volta', () {
    final f = File('${dir.path}/preferencias.json');
    Settings(f)
      ..useTheme('sepia')
      ..zenFamily = 'altoContraste'
      ..shortcuts = ShortcutScheme.wordEn
      ..dispose();
    final again = Settings(f);
    expect(
      (again.themeFamily, again.themeMode, again.zenFamily, again.shortcuts),
      ('sepia', QuillThemeMode.claro, 'altoContraste', ShortcutScheme.wordEn),
    );
    again.dispose();
  });

  test('Dada a preferência "só o texto" ao colar, quando gravo e abro de '
      'novo, então ela volta, e o padrão é manter a formatação (M3)', () {
    final f = File('${dir.path}/preferencias.json');
    expect(Settings(null).pasteKeepsFormat, isTrue);
    Settings(f)
      ..pasteKeepsFormat = false
      ..dispose();
    expect(f.readAsStringSync(), contains('"colarComFormatacao": false'));
    final again = Settings(f);
    expect(again.pasteKeepsFormat, isFalse);
    again.dispose();
  });

  test('Dadas as seções do fichário fechadas, quando gravo e abro de novo, '
      'então elas voltam fechadas, e o padrão é só o Manuscrito aberto (D-116, D-119)', () {
    final f = File('${dir.path}/preferencias.json');
    expect(Settings(null).binderClosed, BinderSectionIds.closedAtFirst);
    // Quem abriu tudo continua com tudo aberto.
    Settings(f)
      ..binderClosed = {}
      ..dispose();
    expect(Settings(f).binderClosed, isEmpty);
    Settings(f)
      ..binderClosed = {'rascunhos', 'versoes'}
      ..dispose();
    final again = Settings(f);
    expect(again.binderClosed, {'rascunhos', 'versoes'});
    again.dispose();
  });

  test('arquivo estragado ou com valor desconhecido: os padrões', () {
    final f = File('${dir.path}/preferencias.json')
      ..writeAsStringSync('{"atalhos":"emacs"}');
    final s = Settings(f);
    expect(s.shortcuts, ShortcutScheme.wordPt);
    f.writeAsStringSync('lixo');
    expect(Settings(f).themeFamily, 'moderno');
    s.dispose();
  });

  test('Dado um escalaInterface: 9 no JSON, quando leio, então o uiScale é 2, '
      'e 0,1 vira 0,8 (B3, defeito 3)', () {
    final f = File('${dir.path}/preferencias.json');
    f.writeAsStringSync('{"escalaInterface": 9}');
    final big = Settings(f);
    expect(big.uiScale, 2.0);
    big.dispose();
    f.writeAsStringSync('{"escalaInterface": 0.1}');
    final small = Settings(f);
    expect(small.uiScale, 0.8);
    small.dispose();
    final s = Settings(null)..uiScale = 7;
    expect(s.uiScale, 2.0);
    s.dispose();
  });

  test('nextUiScale: passos de 10 % entre 80 % e 200 %, e do valor fora da '
      'grade vai ao vizinho (B3)', () {
    expect(uiScaleSteps.first, 0.8);
    expect(uiScaleSteps.last, 2.0);
    expect(uiScaleSteps.length, 13);
    expect(nextUiScale(1.0, up: true), closeTo(1.1, 1e-9));
    expect(nextUiScale(1.0, up: false), closeTo(0.9, 1e-9));
    expect(nextUiScale(2.0, up: true), 2.0);
    expect(nextUiScale(0.8, up: false), 0.8);
    // O 1,25 de antes (de um arquivo velho) cai nos vizinhos da grade.
    expect(nextUiScale(1.25, up: true), closeTo(1.3, 1e-9));
    expect(nextUiScale(1.25, up: false), closeTo(1.2, 1e-9));
  });

  test('Dadas as buscas e os comandos recentes, quando gravo e abro, então '
      'voltam, com o "Guardar recentes" ligado (B6)', () {
    final f = File('${dir.path}/preferencias.json');
    Settings(f)
      ..addRecentSearch('dragão')
      ..addRecentSearch('estrada')
      ..addRecentCommand('formatar.negrito')
      ..dispose();
    final again = Settings(f);
    expect(again.recentSearches, ['estrada', 'dragão']);
    expect(again.recentCommands, ['formatar.negrito']);
    again
      ..clearPaletteRecents()
      ..dispose();
    final empty = Settings(f);
    expect(empty.recentSearches, isEmpty);
    expect(empty.recentCommands, isEmpty);
    empty.dispose();
  });

  test('Dado o "Guardar recentes" desligado, quando gravo as preferências, '
      'então o JSON não tem as buscas, os comandos nem as fontes (B6, '
      'defeito 1)', () {
    final f = File('${dir.path}/preferencias.json');
    Settings(f)
      ..useFont('Garamond')
      ..addRecentSearch('dragão')
      ..addRecentCommand('formatar.negrito')
      ..dispose();
    expect(f.readAsStringSync(), contains('dragão'));
    expect(f.readAsStringSync(), contains('Garamond'));

    final s = Settings(f)..keepRecents = false;
    // Na memória ainda valem, nesta sessão.
    expect(s.recentSearches, ['dragão']);
    s
      ..addRecentSearch('estrada')
      ..useFont('Cambria');
    final json = f.readAsStringSync();
    for (final rastro in [
      'dragão',
      'estrada',
      'Garamond',
      'Cambria',
      'formatar.negrito',
    ]) {
      expect(json, isNot(contains(rastro)), reason: rastro);
    }
    s.dispose();
    // E ao abrir de novo, nada voltou.
    final again = Settings(f);
    expect(again.recentSearches, isEmpty);
    expect(again.recentFonts, isEmpty);
    again.dispose();
  });

  test('Dadas as listas gravadas por uma versão com o "Guardar recentes" '
      'ligado, quando abro com ele desligado, então elas não entram', () {
    final f = File('${dir.path}/preferencias.json');
    f.writeAsStringSync(
      '{"guardarRecentes": false, "buscasRecentes": ["x"], '
      '"fontesRecentes": ["Y"]}',
    );
    final s = Settings(f);
    expect(s.recentSearches, isEmpty);
    expect(s.recentFonts, isEmpty);
    s.dispose();
  });

  test('As listas recentes têm no máximo 8 itens, e as fontes 5 (B6)', () {
    final s = Settings(null);
    for (var i = 0; i < 12; i++) {
      s
        ..addRecentSearch('b$i')
        ..addRecentCommand('c$i')
        ..useFont('f$i');
    }
    expect(s.recentSearches.length, 8);
    expect(s.recentCommands.length, 8);
    expect(s.recentFonts.length, 5);
    s.dispose();
  });

  test('Dado um settings.json com larguraPaineis: {fichario: 600, xyz: 300}, '
      'quando leio, então o fichário tem 480 e o xyz some', () {
    final f = File('${dir.path}/preferencias.json')
      ..writeAsStringSync(
        '{"larguraPaineis":{"fichario":600,"xyz":300,'
        '"notas":"larga","formatar":10}}',
      );
    final s = Settings(f);
    expect(s.panelWidth(PanelId.fichario), 480);
    expect(s.panelWidth(PanelId.formatar), 240);
    expect(s.panelWidth(PanelId.notas), 320, reason: 'não é um número');
    s.useTheme('escuro'); // grava
    final saved = f.readAsStringSync();
    expect(saved, isNot(contains('xyz')));
    expect(saved, contains('"fichario": 480'));
    s.dispose();
  });

  test('Dado um painel na largura padrão, quando gravo, então o settings.json '
      'não tem a chave dele', () {
    final f = File('${dir.path}/preferencias.json');
    final s = Settings(f)
      ..setPanelWidth(PanelId.fichario, 360)
      ..setPanelWidth(PanelId.notas, 400)
      ..setPanelWidth(PanelId.notas, PanelId.notas.standard);
    final saved = f.readAsStringSync();
    expect(saved, contains('"fichario": 360'));
    expect(saved, isNot(contains('"notas":')));
    final again = Settings(f);
    expect(again.panelWidth(PanelId.fichario), 360);
    expect(again.panelWidth(PanelId.notas), 320);
    s.dispose();
    again.dispose();
  });

  test('Dada a preferência "Guardar recentes" desligada, então as larguras '
      'continuam a ser gravadas', () {
    final f = File('${dir.path}/preferencias.json');
    final s = Settings(f)
      ..keepRecents = false
      ..setPanelWidth(PanelId.estilos, 420);
    final again = Settings(f);
    expect(again.panelWidth(PanelId.estilos), 420);
    s.dispose();
    again.dispose();
  });
}
