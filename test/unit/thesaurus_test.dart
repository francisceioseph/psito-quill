// Os sinônimos (Fase 5, Etapa 1, D-124), com um dicionário pequeno no formato
// do mythes.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/document/thesaurus.dart';

import '../support/thesaurus_stub.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('sinonimos-'));
  tearDown(() => dir.deleteSync(recursive: true));

  SynonymsFound found(String word, [String language = 'pt-BR']) =>
      findSynonymsIn(dir, word, language) as SynonymsFound;

  test('Dado "escuro", Quando procuro, Então vejo os sentidos em grupos', () {
    writeThesaurus(dir);
    final a = found('escuro');
    expect(a.form, 'escuro');
    expect(a.senses.map((s) => s.title), ['sombrio', 'moreno']);
    expect(a.senses.first.words, ['sombrio', 'tenebroso']);
  });

  test('Uma palavra com acento, depois de outras, é lida no byte certo', () {
    writeThesaurus(dir);
    expect(found('órfão').senses.single.words, ['desamparado']);
  });

  test('Dado "Casas", Quando procuro, Então a forma achada é "casa"', () {
    writeThesaurus(dir);
    expect(found('Casas').form, 'casa');
    expect(found('escuras').form, 'escuro');
  });

  test('Um verbo conjugado não é adivinhado', () {
    writeThesaurus(dir);
    expect(findSynonymsIn(dir, 'correu', 'pt-BR'), isA<SynonymsNotFound>());
  });

  test('As formas de dicionário do plural', () {
    String last(String w) => dictionaryForms(w, 'pt-BR').skip(1).join(' ');
    expect(last('corações'), contains('coração'));
    expect(last('homens'), contains('homem'));
    expect(last('animais'), contains('animal'));
    expect(last('flores'), contains('flor'));
    expect(dictionaryForms('stories', 'en-US'), contains('story'));
  });

  test('Dado um computador sem o dicionário, Então a resposta diz isso', () {
    expect(findSynonymsIn(dir, 'escuro', 'pt-BR'), isA<ThesaurusMissing>());
    final none = Directory('${dir.path}/nada');
    expect(findSynonymsIn(none, 'escuro', 'pt-BR'), isA<ThesaurusMissing>());
    writeThesaurus(dir);
    expect(findSynonymsIn(dir, 'escuro', 'de-DE'), isA<ThesaurusMissing>());
  });

  test('O nome do Fedora, e o do mesmo idioma sem o do país', () {
    writeThesaurus(dir, name: 'th_pt_BR_v2');
    expect(found('casa').form, 'casa');
    expect(found('casa', 'pt-PT').form, 'casa');
  });

  test('Dado um índice estragado, Então a resposta é "não consegui ler"', () {
    writeThesaurus(dir);
    void broken(String idx) {
      File('${dir.path}/th_pt_BR.idx').writeAsStringSync(idx);
      expect(
        findSynonymsIn(dir, 'casa', 'pt-BR'),
        isA<ThesaurusUnreadable>(),
        reason: idx,
      );
    }

    broken('');
    broken('KOI8-R\n1\ncasa|6\n');
    broken('UTF-8\n1\ncasa|xx\n');
    broken('UTF-8\n1\ncasa|9\n');
    broken('UTF-8\n1\ncasa|999999\n');
  });

  test('O dicionário em inglês: sem as marcas, e sem os antônimos', () {
    final s = parseSense('(adj)|black (similar term)|light (antonym)', 'dark')!;
    expect(s.title, 'black');
    expect(s.words, ['black']);
  });

  test('Um dicionário em latin1', () {
    writeThesaurus(dir, encoding: latin1, header: 'ISO8859-1');
    expect(found('órfão').form, 'órfão');
  });

  test('A troca mantém as maiúsculas e os espaços da seleção', () {
    expect(fitSynonym('escuro', 'sombrio'), 'sombrio');
    expect(fitSynonym('Escuro', 'sombrio'), 'Sombrio');
    expect(fitSynonym('ESCURO', 'sombrio'), 'SOMBRIO');
    expect(fitSynonym('É', 'são'), 'São');
    expect(fitSynonym(' Escuro ', 'órfão'), ' Órfão ');
  });
}
