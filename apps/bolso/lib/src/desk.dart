// O computador pareado, como as páginas o veem (D-142): o que ele sabe fazer, e
// as versões de um documento, que só ele tem. Quem fala com ele é o `sync.dart`.
import 'dart:typed_data';

import 'package:psito_quill_sync/packet.dart' show DocVersion;

abstract interface class Desk {
  /// O que o computador sabia na última conversa.
  bool can(String what);

  /// As versões guardadas do documento [doc], da mais nova à mais velha. As
  /// três lançam um `SyncException`.
  Future<List<DocVersion>> versions(String folder, String doc);
  Future<Uint8List> version(String folder, String doc, String file);

  /// Pede a volta, e traz o livro como ficou.
  Future<void> restore(String folder, String doc, String file);
}
