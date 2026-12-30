// A integração com IA na página (D-155, D-157): o sinal da barra de status, o
// aviso da primeira conexão e o de cada sugestão. O valor é se há uma IA ligada
// agora, e se ela pode sugerir: a página só se refaz quando isso muda, não a
// cada leitura.
import 'package:flutter/material.dart';

import '../../../../l10n/gen/app_localizations.dart';
import '../../../ai/ai_broker.dart' show AiDeed;
import '../../../ai/ai_service.dart';
import '../../../document/review.dart' show aiProgramName;
import '../../../document/workspace.dart';
import 'flow_scope.dart';
import 'slots_env.dart';

class AiFlows extends ValueNotifier<(bool, bool)> {
  AiFlows(this._workspace, this._scope, this._page) : super((false, false));

  final Workspace _workspace;
  final FlowScope _scope;
  final PageActions _page;
  bool _told = false;

  AiService? get _ai => _workspace.ai;
  AppLocalizations get _l10n => AppLocalizations.of(_scope.context());

  void start() {
    final ai = _ai;
    if (ai == null) return;
    value = (ai.connected, ai.suggesting);
    ai
      ..names = (() => (
        before: _l10n.aiSnapshotBefore,
        author: (p) => p.isEmpty
            ? _l10n.aiAuthorUnknown
            : _l10n.aiAuthor(aiProgramName(p)),
        look: (
          italic: _l10n.aiLookItalic,
          bold: _l10n.aiLookBold,
          noItalic: _l10n.aiLookNoItalic,
          noBold: _l10n.aiLookNoBold,
        ),
      ))
      ..onSuggested = _onSuggested
      ..addListener(_onAi);
  }

  @override
  void dispose() {
    _ai
      ?..names = null
      ..onSuggested = null
      ..removeListener(_onAi);
    super.dispose();
  }

  void _onAi() {
    value = (_ai!.connected, _ai!.suggesting);
    // Um aviso por sessão: vale também com a barra de status escondida.
    if (!value.$1 || _told || !_scope.mounted()) return;
    _told = true;
    _tell(_l10n.aiConnected, _page.manageAi);
  }

  void _onSuggested(AiEvent e) {
    if (!_scope.mounted()) return;
    final comment = e.deed == AiDeed.comment;
    _tell(
      comment
          ? _l10n.aiCommented(e.count, e.where)
          : _l10n.aiSuggested(e.count, e.where),
      () => _show(e.id, comments: comment),
    );
  }

  /// O capítulo na tela, com o painel Alterações ou o Comentários.
  void _show(String id, {required bool comments}) {
    if (!_scope.mounted()) return;
    final books = _workspace.book;
    final node = books.book?.chapters.where((c) => c.id == id).firstOrNull;
    if (node == null) return;
    if (_workspace.doc.path != books.pathOf(node)) _workspace.openChapter(node);
    if (comments) {
      if (!_page.commentsOpen) _page.toggleComments();
    } else if (!_page.changesOpen) {
      _page.toggleChanges();
    }
  }

  void _tell(String text, VoidCallback see) {
    // Só o último interessa: não fazem fila.
    ScaffoldMessenger.maybeOf(_scope.context())
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          behavior: SnackBarBehavior.floating,
          // Com um botão, ele ficaria até alguém fechar, por cima da barra.
          persist: false,
          action: SnackBarAction(label: _l10n.aiConnectedSee, onPressed: see),
        ),
      );
  }
}
