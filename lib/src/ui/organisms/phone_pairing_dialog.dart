// "Parear um telefone" (D-129): o QR, a conferência do número e o fim, na
// mesma janela. Fechá-la recolhe o código e recusa quem espera.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../sync/phone_service.dart';
import '../atoms/w_label.dart';
import '../molecules/w_dialog.dart';
import '../tokens/themes/themes.dart';
import '../tokens/tokens.dart';

Future<void> showPhonePairing(BuildContext context, PhoneService service) =>
    showWDialog<void>(
      context,
      // Um clique fora não recusa o telefone sem querer.
      barrierDismissible: false,
      builder: (_) => _PairingDialog(service),
    );

class _PairingDialog extends StatefulWidget {
  const _PairingDialog(this.service);
  final PhoneService service;

  @override
  State<_PairingDialog> createState() => _PairingDialogState();
}

enum _Step { loading, scan, expired, noNetwork, done }

class _PairingDialogState extends State<_PairingDialog> {
  _Step _step = _Step.loading;
  QrImage? _qr;
  Timer? _expiry;

  /// Os telefones de antes: um a mais é o que acabou de parear.
  late final _before = widget.service.phones.length;
  String _paired = '';
  bool _asked = false;

  PhoneService get service => widget.service;

  @override
  void initState() {
    super.initState();
    _before;
    service.addListener(_onService);
    unawaited(_offer());
  }

  @override
  void dispose() {
    _expiry?.cancel();
    service.removeListener(_onService);
    // Fora do dispose: quem ouve o serviço não se refaz no meio dele.
    scheduleMicrotask(service.cancelPairing);
    super.dispose();
  }

  Future<void> _offer() async {
    final link = await service.beginPairing();
    if (!mounted) return;
    _expiry?.cancel();
    setState(() {
      _asked = false;
      if (link == null) {
        _step = _Step.noNetwork;
        return;
      }
      _step = _Step.scan;
      _qr = QrImage(
        QrCode.fromData(
          data: '$link',
          errorCorrectLevel: QrErrorCorrectLevel.L,
        ),
      );
      _expiry = Timer(PhoneService.offerLife, () {
        if (service.request == null) setState(() => _step = _Step.expired);
      });
    });
  }

  void _onService() => setState(() {
    if (service.phones.length > _before) {
      _expiry?.cancel();
      _step = _Step.done;
      _paired = service.phones.last.name;
    } else if (service.request != null) {
      _asked = true;
    } else if (_asked) {
      // Recusado ou sem resposta: aquele código já foi usado.
      _step = _Step.expired;
    }
  });

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final l10n = AppLocalizations.of(context);
    void close() => Navigator.pop(context);
    final request = service.request;
    if (request != null) {
      return WDialog(
        title: l10n.phonePairRequest(request.name),
        width: 400,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            WLabel(l10n.phonePairNumber, maxLines: 2),
            SizedBox(height: t.space.lg),
            WLabel(request.number, heading: true),
          ],
        ),
        actions: [
          // Nenhuma é a do Enter: aceitar um telefone é uma escolha.
          WDialogAction(
            l10n.phonePairRefuse,
            () => service.answerRequest(false),
          ),
          WDialogAction(
            l10n.phonePairAccept,
            () => service.answerRequest(true),
          ),
        ],
      );
    }
    final noBooks = service.sharedBooks.isEmpty;
    return WDialog(
      title: _step == _Step.done
          ? l10n.phonePairDone(_paired)
          : l10n.phonePairTitle,
      width: 400,
      content: switch (_step) {
        _Step.loading => const SizedBox(height: _qrSize),
        _Step.scan => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            WLabel(l10n.phonePairScan, maxLines: 3),
            SizedBox(height: t.space.lg),
            Semantics(
              image: true,
              label: l10n.phonePairQr,
              child: CustomPaint(
                size: const Size.square(_qrSize),
                painter: _QrPainter(_qr!),
              ),
            ),
            SizedBox(height: t.space.lg),
            WLabel(l10n.phonePairLife, role: WLabelRole.meta, maxLines: 2),
          ],
        ),
        _Step.expired => WLabel(l10n.phonePairExpired, maxLines: 2),
        _Step.noNetwork => WLabel(l10n.phonePairNoNetwork, maxLines: 2),
        _Step.done => WLabel(
          noBooks ? l10n.phonePairNoBooks : l10n.phonePairDoneBody,
          maxLines: 3,
        ),
      },
      actions: [
        if (_step == _Step.done)
          WDialogAction(
            l10n.dialogClose,
            close,
            kind: WDialogActionKind.primary,
          )
        else
          WDialogAction(l10n.dialogCancel, close),
        if (_step == _Step.expired || _step == _Step.noNetwork)
          WDialogAction(
            l10n.phonePairAgain,
            () => unawaited(_offer()),
            kind: WDialogActionKind.primary,
          ),
      ],
    );
  }

  static const _qrSize = 280.0;
}

/// Sempre escuro sobre claro, em qualquer tema: muitas câmeras não leem um QR
/// invertido. As cores são as do papel do tema Claro.
class _QrPainter extends CustomPainter {
  const _QrPainter(this.qr);
  final QrImage qr;

  /// A margem clara que o padrão do QR pede, em módulos.
  static const _quiet = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final n = qr.moduleCount;
    final m = size.width / (n + 2 * _quiet);
    canvas.drawRect(Offset.zero & size, Paint()..color = claro.colors.paper);
    final ink = Path();
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (qr.isDark(r, c)) {
          ink.addRect(Rect.fromLTWH((c + _quiet) * m, (r + _quiet) * m, m, m));
        }
      }
    }
    canvas.drawPath(ink, Paint()..color = claro.colors.paperInk);
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.qr != qr;
}
