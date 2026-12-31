// O que chega do telefone (D-132): a página põe quem junta ao livro, com os
// nomes na língua da pessoa, e avisa quando algo entrou.
import 'package:flutter/material.dart';

import 'package:psito_quill_sync/packet.dart' show ProposalAnswer;

import '../../../../l10n/gen/app_localizations.dart';
import '../../../document/phone_apply.dart';
import '../../../document/workspace.dart';
import '../../../sync/phone_service.dart';
import 'flow_scope.dart';

class PhoneFlows {
  PhoneFlows({required this.workspace, required this.scope});
  final Workspace workspace;
  final FlowScope scope;

  late final _phone = workspace.phone;
  PhoneArrival? _seen;

  /// Com o telefone escrevendo, chega algo a cada pausa (D-137): um aviso por
  /// sessão, a não ser que algo não tenha entrado.
  DateTime? _lastArrival;
  String? _lastBook;
  static const _session = Duration(minutes: 10);

  AppLocalizations get _l10n => AppLocalizations.of(scope.context());

  void start() {
    final phone = _phone;
    if (phone == null) return;
    _seen = phone.lastArrival;
    phone
      ..applier = _apply.apply
      ..day = _apply.day
      ..restorer = _apply.restore
      ..decider = _decide;
    phone.addListener(_onPhone);
    workspace.book.addListener(_onBook);
    _onBook();
  }

  void dispose() {
    _phone?.removeListener(_onPhone);
    workspace.book.removeListener(_onBook);
    if (_phone?.applier == _apply.apply) {
      _phone
        ?..applier = null
        ..day = null
        ..restorer = null
        ..decider = null;
    }
  }

  void _onBook() => _phone?.openBook = workspace.book.dir;

  /// A resposta a uma proposta da IA (D-166).
  Future<ProposalAnswer?> _decide(String dir, String id, bool accept) async =>
      workspace.ai?.proposals.answer(dir, id, accept);

  late final _apply = PhoneApply(workspace, () {
    final l10n = _l10n;
    return (
      before: l10n.phoneSnapshotBefore,
      fromPhone: l10n.phoneSnapshotFrom,
      restored: l10n.phoneSnapshotRestored,
      rescued: (t) => t.isEmpty ? l10n.phoneSnapshotFrom : l10n.phoneRescued(t),
    );
  });

  void _onPhone() {
    final now = _phone?.lastArrival;
    if (now == null || now == _seen || !scope.mounted()) return;
    _seen = now;
    final at = DateTime.now(), last = _lastArrival;
    final going =
        last != null && _lastBook == now.dir && at.difference(last) < _session;
    _lastArrival = at;
    _lastBook = now.dir;
    if (going && now.conflicts == 0) return;
    final l10n = _l10n, book = sharedBookName(now.dir);
    // Só o último interessa: não fazem fila.
    ScaffoldMessenger.maybeOf(scope.context())
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            now.conflicts == 0
                ? l10n.phoneArrived(book)
                : l10n.phoneArrivedConflicts(book, now.conflicts),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }
}
