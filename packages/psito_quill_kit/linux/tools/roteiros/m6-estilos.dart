// M6: as cópias com os estilos mudados, pelo mesmo código do app
// (style_patch.dart), a partir das cópias FODT que o m6-preparo grava.
// Uso (da raiz do projeto): dart run <este arquivo> <SAIDA>
import 'dart:io';

import '../../../../../lib/src/document/style_patch.dart';

void main(List<String> args) {
  final out = args.single;
  String copy(String name) => stylesOnly(File('$out/$name').readAsStringSync());
  void write(String name, String xml) =>
      File('$out/$name').writeAsStringSync(xml);

  final m6 = copy('m6-copia.fodt');
  for (final lines in [2, 3]) {
    final (xml, name) = addDropCapStyle(
      m6,
      base: 'Text body',
      label: 'Corpo de texto',
      lines: lines,
    );
    write('m6-estilos-$lines.fodt', xml);
    stdout.writeln('capitular $lines: $name');
  }
  write('m6-estilos-hifen.fodt', xmlDocumentHyphenation(m6, true));
  final cab = copy('m6-cab-copia.fodt');
  write('m6-estilos-semcab.fodt', xmlRemoveHeaderFooter(cab, footer: false));
  write('m6-estilos-primeira.fodt', xmlFirstDifferent(cab, true));
}
