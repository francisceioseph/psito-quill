import 'dart:convert';
import 'dart:io';

/// Um dicionário de sinônimos pequeno, no formato do mythes: o `.dat` e o
/// `.idx` com os bytes de cada entrada.
void writeThesaurus(
  Directory dir, {
  String name = 'th_pt_BR',
  Encoding encoding = utf8,
  String header = 'UTF-8',
}) {
  const entries = {
    'casa': ['(Sinônimo)lar|lar|casa|moradia'],
    'escuro': [
      '(Sinônimo)sombrio|sombrio|escuro|tenebroso|sombrio',
      '(Sinônimo)moreno|moreno|escuro|trigueiro',
    ],
    'órfão': ['(Sinônimo)desamparado|desamparado|órfão'],
  };
  final dat = <int>[...encoding.encode('$header\n')];
  final idx = StringBuffer('$header\n${entries.length}\n');
  for (final MapEntry(key: word, value: senses) in entries.entries) {
    idx.writeln('$word|${dat.length}');
    dat.addAll(
      encoding.encode('$word|${senses.length}\n${senses.join('\n')}\n'),
    );
  }
  File('${dir.path}/$name.dat').writeAsBytesSync(dat);
  File('${dir.path}/$name.idx')
      .writeAsBytesSync(encoding.encode(idx.toString()));
}
