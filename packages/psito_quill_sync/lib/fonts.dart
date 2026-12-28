// As fontes do livro no canal (D-136): o que cada arquivo de fonte permite, e
// o que o computador responde de cada família. Uma fonte só vai se ela mesma
// disser que pode ser incorporada.
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'server.dart' show cleanName;

/// O que o fabricante deixa fazer (o `fsType` da tabela OS/2).
enum FontRight {
  /// Ler e escrever com ela.
  edit,

  /// Só ver e imprimir: serve para a leitura.
  view,

  /// Não se copia.
  none,
}

/// Lê a permissão de uma fonte TrueType ou OpenType. null: o arquivo não é
/// uma, ou não diz; na dúvida, não se copia.
FontRight? fontRight(Uint8List bytes) {
  if (bytes.length < 12) return null;
  final d = ByteData.sublistView(bytes);
  const kinds = {0x00010000, 0x4F54544F, 0x74727565}; // 1.0, OTTO, true
  if (!kinds.contains(d.getUint32(0))) return null;
  final tables = d.getUint16(4);
  for (var i = 0; i < tables; i++) {
    final at = 12 + 16 * i;
    if (at + 16 > bytes.length) return null;
    if (d.getUint32(at) != 0x4F532F32) continue; // OS/2
    final from = d.getUint32(at + 8);
    if (from + 10 > bytes.length) return null;
    final type = d.getUint16(from + 8);
    if (type & 0x0200 != 0) return FontRight.none; // só os bitmaps
    // Com mais de um, vale o que permite mais.
    if (type & 0x000E == 0 || type & 0x0008 != 0) return FontRight.edit;
    if (type & 0x0004 != 0) return FontRight.view;
    return FontRight.none;
  }
  return null;
}

/// Por que uma fonte do livro não vem.
enum FontGap {
  /// Não está no computador.
  absent,

  /// Está, mas não permite cópia (ou não diz, ou o formato não serve).
  forbidden,
}

/// O resumo de um arquivo de fonte.
String fontHash(Uint8List bytes) => sha256.convert(bytes).toString();

typedef FontFile = ({String hash, int size});

/// Uma família que o livro usa: os arquivos dela (o normal, o negrito…) ou o
/// motivo de não vir.
class BookFont {
  const BookFont(
    this.family, {
    this.files = const [],
    this.viewOnly = false,
    this.gap,
  });
  final String family;
  final List<FontFile> files;
  final bool viewOnly;
  final FontGap? gap;

  static const maxFamilies = 40;
  static const maxStyles = 4;
  static const maxFile = 16 << 20;

  Map<String, Object?> toJson() => {
    'f': family,
    'arquivos': [
      for (final x in files) {'h': x.hash, 't': x.size},
    ],
    if (viewOnly) 'so_ler': true,
    'falta': ?gap?.name,
  };

  static final _hash = RegExp(r'^[0-9a-f]{64}$');

  /// null se não vale.
  static BookFont? fromJson(Object? j) {
    if (j case {'f': final String family, 'arquivos': final List<Object?> files}
        when files.length <= maxStyles) {
      final out = <FontFile>[];
      for (final x in files) {
        // O resumo vira nome de arquivo no telefone.
        if (x case {'h': final String h, 't': final int t}
            when _hash.hasMatch(h) && t > 0 && t <= maxFile) {
          out.add((hash: h, size: t));
        } else {
          return null;
        }
      }
      return BookFont(
        cleanName(family, max: 80),
        files: out,
        viewOnly: j['so_ler'] == true,
        gap: FontGap.values.asNameMap()[j['falta']],
      );
    }
    return null;
  }
}
