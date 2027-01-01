// O sinal do acerto, ao lado das palavras de quem escreve (D-169). Gira quando
// o computador atende; em dia, um visto; por mandar, as setas paradas; com o
// computador fora de alcance, as setas riscadas. Uma
// tentativa que não acha o computador não gira: longe de casa, ele tenta a cada
// pausa, e o sinal diria que algo vai quando nada vai.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../pending.dart';
import '../sync.dart';
import 'computer_page.dart';
import 'doc_state.dart';

class SyncMark extends StatefulWidget {
  const SyncMark({
    super.key,
    required this.sync,
    required this.pending,
    required this.folder,
    required this.doc,
  });
  final PhoneSync sync;
  final Pending pending;
  final String folder, doc;

  @override
  State<SyncMark> createState() => _SyncMarkState();
}

class _SyncMarkState extends State<SyncMark>
    with SingleTickerProviderStateMixin {
  // Só anda enquanto gira: parado, não pede quadros.
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..addStatusListener(_onTurn);

  /// A pessoa tocou: aqui também a procura pelo computador gira.
  bool _asked = false;

  /// No que deu o último acerto. Cada tentativa o apaga no [PhoneSync] até
  /// acabar: lido dali, o sinal piscaria longe de casa.
  SyncError? _error;
  bool _disk = false;

  void _keepResult() {
    if (widget.sync.busy) return;
    _error = widget.sync.error;
    _disk = widget.sync.diskFailed;
  }

  bool get _going =>
      widget.sync.step == SyncStep.bringing || _asked && widget.sync.busy;

  @override
  void initState() {
    super.initState();
    _keepResult();
    widget.sync.addListener(_onSync);
    if (_going) _turn.forward();
  }

  @override
  void dispose() {
    widget.sync.removeListener(_onSync);
    _turn.dispose();
    super.dispose();
  }

  void _onSync() {
    _keepResult();
    if (_going && !_turn.isAnimating) _turn.forward(from: 0);
  }

  /// Um acerto dura um instante: a volta começada vai até o fim.
  void _onTurn(AnimationStatus s) {
    if (s != AnimationStatus.completed) return;
    if (_going) {
      unawaited(_turn.forward(from: 0));
    } else {
      setState(() {});
    }
  }

  /// O que não passa sozinho: a tela do computador diz o que fazer.
  bool get _trouble =>
      _disk ||
      const {
        SyncError.impostor,
        SyncError.refused,
        SyncError.version,
      }.contains(_error);

  Future<void> _tap() async {
    final sync = widget.sync;
    if (_trouble) {
      await Navigator.of(context).push(computerRoute(sync));
      return;
    }
    if (sync.busy) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    _asked = true;
    await sync.sync(asked: false);
    _asked = false;
    if (!mounted) return;
    // Deu certo: o visto já diz.
    final problem = sync.error == SyncError.unreachable
        ? l10n.syncAway(lastSyncText(l10n, sync.computer?.lastSync))
        : syncProblem(l10n, sync);
    if (problem == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(problem)));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.sync, widget.pending]),
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      final colors = Theme.of(context).colorScheme;
      final state = widget.pending.stateOf(widget.folder, widget.doc);
      final turning = _going || _turn.isAnimating;
      final (icon, color, label) = turning
          ? (Icons.sync, colors.primary, l10n.computerSyncing)
          : _trouble
          ? (
              Icons.sync_problem,
              colors.error,
              _disk ? l10n.syncDisk : syncErrorText(l10n, _error!),
            )
          // Fora de casa é normal: sem a cor de erro.
          : _error == SyncError.unreachable
          ? (
              Icons.sync_disabled,
              colors.onSurfaceVariant,
              l10n.syncAway(lastSyncText(l10n, widget.sync.computer?.lastSync)),
            )
          : state == DocState.there
          ? (Icons.check, colors.onSurfaceVariant, l10n.docThere)
          : (
              Icons.sync,
              colors.onSurfaceVariant,
              docStateText(l10n, state) ?? l10n.docThere,
            );
      final mark = Icon(icon, size: 18, color: color);
      return IconButton(
        tooltip: label,
        onPressed: () => unawaited(_tap()),
        icon: !turning || MediaQuery.disableAnimationsOf(context)
            ? mark
            // As setas do desenho apontam para a esquerda: gira para lá.
            : RotationTransition(turns: ReverseAnimation(_turn), child: mark),
      );
    },
  );
}
