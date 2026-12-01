// Só para os testes: um "ODT" mínimo, um zip com o `content.xml` guardado
// (sem compressão), para a busca no livro ler um capítulo fechado com o
// texto que o teste quer. O app nunca escreve ODT (quem escreve é o motor);
// o leitor (`odt_zip.dart`) não confere o CRC, então ele vai zerado.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Grava em [path] um ODT com um parágrafo por item de [paragraphs].
void writeOdtStub(String path, List<String> paragraphs) {
  String esc(String v) => v.replaceAll('&', '&amp;').replaceAll('<', '&lt;');
  final content = utf8.encode(
    '<?xml version="1.0" encoding="UTF-8"?>'
    '<office:document-content xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" '
    'xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0">'
    '<office:body><office:text>'
    '${paragraphs.map((p) => '<text:p>${esc(p)}</text:p>').join()}'
    '</office:text></office:body></office:document-content>',
  );
  final name = utf8.encode('content.xml');
  final out = BytesBuilder();
  void u16(int v) => out.add(
    (ByteData(2)..setUint16(0, v, Endian.little)).buffer.asUint8List(),
  );
  void u32(int v) => out.add(
    (ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List(),
  );
  // O cabeçalho local e o conteúdo.
  u32(0x04034b50);
  u16(20); // versão
  u16(0); // flags
  u16(0); // guardado
  u16(0);
  u16(0); // hora e data
  u32(0); // CRC (não conferido)
  u32(content.length);
  u32(content.length);
  u16(name.length);
  u16(0);
  out
    ..add(name)
    ..add(content);
  final central = out.length;
  // O diretório central, com uma entrada.
  u32(0x02014b50);
  u16(20);
  u16(20);
  u16(0);
  u16(0);
  u16(0);
  u16(0);
  u32(0);
  u32(content.length);
  u32(content.length);
  u16(name.length);
  u16(0); // extra
  u16(0); // comentário
  u16(0); // disco
  u16(0); // atributos internos
  u32(0); // externos
  u32(0); // o cabeçalho local está no começo
  out.add(name);
  final centralSize = out.length - central;
  // O fim do diretório central.
  u32(0x06054b50);
  u16(0);
  u16(0);
  u16(1);
  u16(1);
  u32(centralSize);
  u32(central);
  u16(0);
  File(path).writeAsBytesSync(out.toBytes());
}
