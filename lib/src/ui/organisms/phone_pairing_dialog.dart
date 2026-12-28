// Levar o livro ao telefone (D-129, D-130): o QR, a conferência do número e o
// fim, na mesma janela. Fechá-la recolhe o código e recusa quem espera.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../sync/phone_service.dart';
import '../atoms/w_label.dart';
import '../molecules/w_dialog.dart';
import '../tokens/themes/themes.dart';
import '../tokens/tokens.dart';

/// "Parear um telefone…", nas Preferências. Sem nenhum livro escolhido, o
/// livro aberto ([openBookDir]) vai: parear e não receber nada não serve.
Future<void> showPhonePairing(
  BuildContext context,
  PhoneService service, {
  String? openBookDir,
}) => _show(
  context,
  service,
  service.sharedBooks.isEmpty ? openBookDir : null,
  straight: true,
);

/// "Levar para o telefone…": liga o serviço, escolhe o livro de [bookDir] e
/// mostra o QR; com um telefone já pareado, diz que o livro vai para ele.
Future<void> showTakeToPhone(
  BuildContext context,
  PhoneService service,
  String bookDir,
) => _show(context, service, bookDir, straight: false);

Future<void> _show(
  BuildContext context,
  PhoneService service,
  String? bookDir, {
  required bool straight,
}) => showWDialog<void>(
  context,
  // Um clique fora não recusa o telefone sem querer.
  barrierDismissible: false,
  builder: (_) => _PairingDialog(service, bookDir, straight),
);

class _PairingDialog extends StatefulWidget {
  const _PairingDialog(this.service, this.bookDir, this.straight);
  final PhoneService service;

  /// O livro que passa a ir; null: os já escolhidos.
  final String? bookDir;

  /// Vai direto ao QR, mesmo com um telefone pareado.
  final bool straight;

  @override
  State<_PairingDialog> createState() => _PairingDialogState();
}

enum _Step { loading, already, scan, expired, noNetwork, failed, done }

class _PairingDialogState extends State<_PairingDialog> {
  _Step _step = _Step.loading;
  QrImage? _qr;
  Timer? _expiry;

  /// Os telefones de antes: um a mais é o que acabou de parear.
  late final int _before;
  PairedPhone? _paired;
  bool _asked = false;

  /// O que esta janela mudou: sem telefone nenhum no fim, volta ao que era.
  bool _turnedOn = false, _shared = false;

  PhoneService get service => widget.service;

  @override
  void initState() {
    super.initState();
    _before = service.phones.length;
    // Depois do primeiro quadro: ligar avisa quem ouve o serviço, e a tela de
    // trás não se refaz no meio da montagem desta.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      service.addListener(_onService);
      unawaited(_prepare());
    });
  }

  @override
  void dispose() {
    _expiry?.cancel();
    service.removeListener(_onService);
    final s = service, off = _turnedOn, unshare = _shared;
    // Fora do dispose: quem ouve o serviço não se refaz no meio dele.
    scheduleMicrotask(() {
      s.cancelPairing();
      if (s.phones.isNotEmpty) return;
      if (unshare) s.share(widget.bookDir!, false);
      if (off) unawaited(s.setEnabled(false));
    });
    super.dispose();
  }

  Future<void> _prepare() async {
    if (service.state != PhoneServiceState.on) {
      if (service.enabled) {
        await service.resume();
      } else {
        _turnedOn = true;
        await service.setEnabled(true);
      }
      if (!mounted) return;
      if (service.state != PhoneServiceState.on) {
        setState(() => _step = _Step.failed);
        return;
      }
    }
    if (widget.bookDir case final dir? when !service.isShared(dir)) {
      _shared = true;
      service.share(dir, true);
    }
    if (!widget.straight && service.phones.isNotEmpty) {
      setState(() => _step = _Step.already);
      return;
    }
    await _offer();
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
      _paired = service.phones.last;
    } else if (service.request != null) {
      _asked = true;
    } else if (_asked) {
      // Recusado ou sem resposta: aquele código já foi usado.
      _step = _Step.expired;
    }
  });

  /// "Dustland", ou os nomes dos livros que vão.
  String get _books => switch (widget.bookDir) {
    final dir? => sharedBookName(dir),
    null => service.sharedBooks.map((b) => sharedBookName(b.dir)).join(', '),
  };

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
    final books = _books;
    final closing = _step == _Step.done || _step == _Step.already;
    return WDialog(
      title: switch (_step) {
        _Step.done => l10n.phonePairDone(_paired!.name),
        _ when books.isEmpty => l10n.phonePairTitle,
        _ => l10n.phoneTakeTitle(books),
      },
      width: 400,
      content: switch (_step) {
        _Step.loading => const SizedBox(height: _qrSize),
        // Numa janela baixa, os avisos embaixo do QR rolam.
        _Step.scan => SingleChildScrollView(
          child: Column(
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
              if (_turnedOn) ...[
                SizedBox(height: t.space.xs),
                WLabel(
                  l10n.phoneTakeOnNote,
                  role: WLabelRole.meta,
                  maxLines: 4,
                ),
              ],
            ],
          ),
        ),
        _Step.expired => WLabel(l10n.phonePairExpired, maxLines: 2),
        _Step.noNetwork => WLabel(l10n.phonePairNoNetwork, maxLines: 2),
        _Step.failed => WLabel(
          l10n.phoneFailed,
          tone: WLabelTone.danger,
          maxLines: 4,
        ),
        _Step.already => WLabel(
          l10n.phoneTakeAlready(
            books,
            service.phones.map((p) => p.name).join(', '),
          ),
          maxLines: 5,
        ),
        _Step.done => Semantics(
          liveRegion: true,
          child: WLabel(
            books.isEmpty
                ? l10n.phonePairNoBooks
                : _paired!.lastSync == null
                ? l10n.phonePairDoneBody(books)
                : l10n.phonePairArrived(books),
            maxLines: 4,
          ),
        ),
      },
      actions: [
        if (_step == _Step.already)
          WDialogAction(l10n.phoneTakeAnother, () => unawaited(_offer())),
        if (closing)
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
