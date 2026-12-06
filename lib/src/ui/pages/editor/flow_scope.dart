import 'package:flutter/widgets.dart';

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
  });

  final BuildContext Function() context;
  final bool Function() mounted;
  final VoidCallback focusDocument;
}
