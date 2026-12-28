// A integração com IA na página (D-155): o sinal da barra de status e o aviso
// da primeira conexão. O valor é se há uma IA ligada agora: a página só se
// refaz quando isso muda, não a cada leitura.
import 'package:flutter/material.dart';

import '../../../../l10n/gen/app_localizations.dart';
import '../../../ai/ai_service.dart';
import 'flow_scope.dart';

class AiFlows extends ValueNotifier<bool> {
  AiFlows(this._ai, this._scope, this._manage) : super(false);

  final AiService? _ai;
  final FlowScope _scope;
  final VoidCallback _manage;
  bool _told = false;

  void start() {
    value = _ai?.connected ?? false;
    _ai?.addListener(_onAi);
  }

  @override
  void dispose() {
    _ai?.removeListener(_onAi);
    super.dispose();
  }

  void _onAi() {
    value = _ai!.connected;
    // Um aviso por sessão: vale também com a barra de status escondida.
    if (!value || _told || !_scope.mounted()) return;
    _told = true;
    final context = _scope.context(), l10n = AppLocalizations.of(context);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(l10n.aiConnected),
        behavior: SnackBarBehavior.floating,
        // Com um botão, ele ficaria até alguém fechar, por cima da barra.
        persist: false,
        action: SnackBarAction(label: l10n.aiConnectedSee, onPressed: _manage),
      ),
    );
  }
}
