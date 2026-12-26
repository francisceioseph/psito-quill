// O que chega do telefone (D-132): a página põe quem junta ao livro, com os
// nomes na língua da pessoa, e avisa quando algo entrou.
import 'package:flutter/material.dart';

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

  AppLocalizations get _l10n => AppLocalizations.of(scope.context());

  void start() {
    final phone = _phone;
    if (phone == null) return;
    _seen = phone.lastArrival;
    phone.applier = _apply.apply;
    phone.addListener(_onPhone);
  }

  void dispose() {
    _phone?.removeListener(_onPhone);
    if (_phone?.applier == _apply.apply) _phone?.applier = null;
  }

  late final _apply = PhoneApply(workspace, () {
    final l10n = _l10n;
    return (
      before: l10n.phoneSnapshotBefore,
      fromPhone: l10n.phoneSnapshotFrom,
      rescued: (t) => t.isEmpty ? l10n.phoneSnapshotFrom : l10n.phoneRescued(t),
    );
  });

  void _onPhone() {
    final now = _phone?.lastArrival;
    if (now == null || now == _seen || !scope.mounted()) return;
    _seen = now;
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
