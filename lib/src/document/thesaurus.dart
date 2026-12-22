// Os sinônimos (Fase 5, D-124): o dicionário do LibreOffice (o pacote mythes)
// lido do disco, sem rede e sem o motor.
//
// Dois arquivos por idioma: o `.idx` diz em que byte do `.dat` começa cada
// palavra. O índice é percorrido e só a entrada pedida é lida, num isolate:
// nada fica na memória depois da resposta (o `.dat` tem 15 MB).
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

/// Onde a distribuição põe os dicionários (Debian, Ubuntu e Fedora). Trocado
/// nos testes.
Directory thesaurusDir = Directory('/usr/share/mythes');

/// Um sentido: o nome dele e as palavras.
typedef Sense = ({String title, List<String> words});

sealed class ThesaurusAnswer {
  const ThesaurusAnswer();
}

/// [form] é a forma achada: "casa", para quem pediu "casas".
class SynonymsFound extends ThesaurusAnswer {
  const SynonymsFound(this.form, this.senses);
  final String form;
  final List<Sense> senses;
}

class SynonymsNotFound extends ThesaurusAnswer {
  const SynonymsNotFound();
}

/// Não há dicionário deste idioma no computador.
class ThesaurusMissing extends ThesaurusAnswer {
  const ThesaurusMissing();
}

/// O dicionário está lá e não se deixa ler.
class ThesaurusUnreadable extends ThesaurusAnswer {
  const ThesaurusUnreadable();
}

/// Os sinônimos de [word] em [language] ("pt-BR").
Future<ThesaurusAnswer> findSynonyms(String word, String language) {
  final dir = thesaurusDir.path;
  return Isolate.run(() => findSynonymsIn(Directory(dir), word, language));
}

/// O mesmo, sem o isolate.
ThesaurusAnswer findSynonymsIn(Directory dir, String word, String language) {
  try {
    final base = _baseFor(dir, language);
    if (base == null) return const ThesaurusMissing();
    final index = File('$base.idx').readAsBytesSync();
    final encoding = _encodingOf(index);
    final found = _lookUp(
      encoding.decode(index),
      dictionaryForms(word, language),
    );
    if (found == null) return const SynonymsNotFound();
    final senses = _readEntry(File('$base.dat'), found, encoding);
    return senses.isEmpty
        ? const SynonymsNotFound()
        : SynonymsFound(found.form, senses);
  } on Exception {
    // Vira a resposta: a janela diz que não conseguiu ler.
    return const ThesaurusUnreadable();
  }
}

/// `th_pt_BR` (Debian) ou `th_pt_BR_v2` (Fedora); sem o do país, um do mesmo
/// idioma.
String? _baseFor(Directory dir, String language) {
  if (!dir.existsSync()) return null;
  final wanted = 'th_${language.replaceAll('-', '_')}';
  final lang = 'th_${language.split(RegExp('[-_]')).first}_';
  final bases = [
    for (final f in dir.listSync())
      if (f.path.endsWith('.idx')) f.path.substring(0, f.path.length - 4),
  ]..sort();
  String name(String base) => base.split('/').last;
  return bases.where((b) => name(b).startsWith(wanted)).firstOrNull ??
      bases.where((b) => name(b).startsWith(lang)).firstOrNull;
}

/// A primeira linha dos dois arquivos é o nome da codificação.
Encoding _encodingOf(Uint8List bytes) {
  final end = bytes.indexOf(10);
  if (end < 0 || end > 40) throw const FormatException('cabeçalho');
  return switch (ascii.decode(bytes.sublist(0, end)).trim().toUpperCase()) {
    'UTF-8' => utf8,
    'ISO8859-1' || 'ISO-8859-1' => latin1,
    _ => throw const FormatException('codificação'),
  };
}

typedef _Found = ({String form, int offset});

/// A primeira das [forms] que o índice tem.
_Found? _lookUp(String index, List<String> forms) {
  final at = <String, int>{};
  for (final line in LineSplitter.split(index)) {
    final bar = line.indexOf('|');
    if (bar <= 0) continue;
    final word = line.substring(0, bar);
    if (forms.contains(word)) {
      at[word] = int.parse(line.substring(bar + 1).trim());
      if (word == forms.first) break;
    }
  }
  for (final f in forms) {
    if (at[f] case final offset?) return (form: f, offset: offset);
  }
  return null;
}

/// O bastante para as maiores entradas; um arquivo estragado não passa disso.
const _maxEntry = 256 << 10;

List<Sense> _readEntry(File dat, _Found found, Encoding encoding) {
  final file = dat.openSync();
  try {
    file.setPositionSync(found.offset);
    final bytes = file.readSync(_maxEntry);
    var line = 0, start = 0, count = 0;
    final senses = <Sense>[];
    for (var i = 0; i < bytes.length; i++) {
      if (bytes[i] != 10) continue;
      final text = encoding.decode(bytes.sublist(start, i)).trim();
      start = i + 1;
      if (line++ == 0) {
        final parts = text.split('|');
        if (parts.length != 2 || parts.first != found.form) {
          throw const FormatException('o índice não bate com o dicionário');
        }
        count = int.parse(parts.last);
      } else {
        if (parseSense(text, found.form) case final s?) senses.add(s);
      }
      if (line > count) return senses;
    }
    throw const FormatException('entrada cortada');
  } finally {
    file.closeSync();
  }
}

final _category = RegExp(r'^\(([^)]*)\)');
final _remark = RegExp(r' \(([^)]*)\)$');

/// Uma linha do dicionário: `(Sinônimo)borda|borda|aba|beira` ou, em inglês,
/// `(adj)|black (similar term)|light (antonym)`. A própria palavra, as
/// repetidas e os antônimos saem.
@visibleForTesting
Sense? parseSense(String line, String word) {
  final parts = line.split('|');
  final head = parts.first.replaceFirst(_category, '').trim();
  final words = <String>[];
  for (final p in parts.skip(1)) {
    if (_remark.firstMatch(p)?.group(1) == 'antonym') continue;
    final w = p.replaceFirst(_remark, '').trim();
    if (w.isEmpty || w == word || words.contains(w)) continue;
    words.add(w);
  }
  if (words.isEmpty) return null;
  return (
    title: head.isEmpty || head == word ? words.first : head,
    words: words,
  );
}

/// As formas a procurar, na ordem: como está, em minúsculas, e o que as
/// regras simples de plural e de gênero dizem que é a de dicionário. Um verbo
/// conjugado não tem regra: a pessoa escreve o infinitivo.
@visibleForTesting
List<String> dictionaryForms(String word, String language) {
  final w = word.trim(), lower = w.toLowerCase();
  final out = <String>{w, lower};
  final rules = language.startsWith('pt')
      ? const [
          ('ões', 'ão'),
          ('ães', 'ão'),
          ('ãos', 'ão'),
          ('ais', 'al'),
          ('éis', 'el'),
          ('óis', 'ol'),
          ('uis', 'ul'),
          ('ns', 'm'),
          ('es', ''),
          ('s', ''),
        ]
      : language.startsWith('en')
      ? const [('ies', 'y'), ('es', ''), ('s', '')]
      : const <(String, String)>[];
  for (final (ending, singular) in rules) {
    if (lower.length > ending.length + 1 && lower.endsWith(ending)) {
      out.add(lower.substring(0, lower.length - ending.length) + singular);
    }
  }
  if (language.startsWith('pt')) {
    // O feminino: "escura" e "escuras" estão em "escuro".
    for (final f in out.toList()) {
      if (f.length > 2 && f.endsWith('a')) {
        out.add('${f.substring(0, f.length - 1)}o');
      }
    }
  }
  return out.toList();
}

final _letter = RegExp(r'\p{L}', unicode: true);

/// Há uma palavra aqui? (O motor seleciona também um ponto.)
bool hasLetter(String text) => _letter.hasMatch(text);

/// [synonym] no lugar de [original]: a maiúscula do começo, ou de tudo, e os
/// espaços das pontas da seleção ficam.
String fitSynonym(String original, String synonym) {
  final core = original.trim();
  if (core.isEmpty) return synonym;
  final start = original.indexOf(core);
  final upper = core.toUpperCase(), lower = core.toLowerCase();
  final String fitted;
  if (core.length > 1 && core == upper && core != lower) {
    fitted = synonym.toUpperCase();
  } else if (core[0] != lower[0]) {
    fitted = synonym[0].toUpperCase() + synonym.substring(1);
  } else {
    fitted = synonym;
  }
  return original.substring(0, start) +
      fitted +
      original.substring(start + core.length);
}
