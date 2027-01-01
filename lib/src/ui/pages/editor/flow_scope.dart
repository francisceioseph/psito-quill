import 'package:flutter/widgets.dart';

import '../../../notices/notice_center.dart';

/// O que um fluxo de diálogo pede à página que o hospeda: o contexto, se a
/// página ainda está viva e como devolver o foco ao texto.
///
/// Vem por função (nunca o `State`): depois de um `await` quem chama confere
/// o [mounted] antes de usar o [context], como a página sempre fez.
class FlowScope {
  const FlowScope({
    required this.context,
    required this.mounted,
    required this.focusDocument,
    required this.notices,
  });

  final BuildContext Function() context;
  final bool Function() mounted;
  final VoidCallback focusDocument;

  /// Onde um fluxo conta o que houve (D-168).
  final NoticeCenter notices;
}
