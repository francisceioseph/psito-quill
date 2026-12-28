// As opções de colar ao lado do cursor (M3, D-101): um botão pequeno, como o
// do Word, que abre "Manter a formatação", "Mesclar a formatação" (D-151) e
// "Só o texto", com a forma atual marcada. Só existe enquanto o controlador tem o último colar (o
// `lastPaste`): some com a primeira ação da pessoa sem nada aqui saber
// disso. Lê só os tokens; o botão é o átomo WButton (nome e dica), e as
// opções são rádios (o leitor de tela diz qual está marcada).
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../document/paste_plan.dart' show PasteForm;
import '../atoms/w_button.dart';
import '../tokens/tokens.dart';

class WPasteOptions extends StatefulWidget {
  const WPasteOptions({
    super.key,
    required this.form,
    required this.canMerge,
    required this.onChoose,
    required this.openRequests,
    this.onClosed,
  });

  /// Como o colar entrou: a marcada.
  final PasteForm form;

  /// A área tem o que mesclar; sem isso, a opção não aparece.
  final bool canMerge;

  /// A pessoa escolheu outra forma.
  final ValueChanged<PasteForm> onChoose;

  /// Muda quando o teclado pede o menu aberto (o Ctrl sozinho, o comando
  /// `editar.opcoesDeColar`): a vista não guarda o menu, só conta os pedidos.
  final int openRequests;

  /// O menu fechou (o foco volta ao documento).
  final VoidCallback? onClosed;

  @override
  State<WPasteOptions> createState() => _WPasteOptionsState();
}

class _WPasteOptionsState extends State<WPasteOptions> {
  final _menu = MenuController();
  final _first = FocusNode(debugLabel: 'opcoes-de-colar');

  @override
  void initState() {
    super.initState();
    // Ao aparecer, o leitor de tela diz que há a escolha e como chegar a ela.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      SemanticsService.sendAnnouncement(
        View.of(context),
        AppLocalizations.of(context).pasteOptionsAnnounce,
        Directionality.of(context),
      );
    });
  }

  @override
  void didUpdateWidget(WPasteOptions old) {
    super.didUpdateWidget(old);
    // O pedido chega num build da vista: o menu abre depois do quadro.
    if (widget.openRequests != old.openRequests) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _open();
      });
    }
  }

  @override
  void dispose() {
    _first.dispose();
    super.dispose();
  }

  /// Abre pelo teclado: o foco vai à primeira opção, e as setas e o Enter
  /// escolhem.
  void _open() {
    _menu.open();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _first.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    Widget option(PasteForm form, String label, {FocusNode? focus}) =>
        RadioMenuButton<PasteForm>(
          value: form,
          groupValue: widget.form,
          focusNode: focus,
          onChanged: (v) {
            _menu.close();
            if (v != null && v != widget.form) widget.onChoose(v);
          },
          child: Text(
            label,
            style: t.font.body.copyWith(
              color: t.colors.onSurface,
              fontFamily: t.font.family,
            ),
          ),
        );
    return MenuAnchor(
      controller: _menu,
      onClose: widget.onClosed,
      menuChildren: [
        option(PasteForm.keep, l10n.pasteKeepFormat, focus: _first),
        if (widget.canMerge) option(PasteForm.merge, l10n.pasteMergeFormat),
        option(PasteForm.text, l10n.pasteTextOnly),
      ],
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(t.radius.control),
          border: Border.all(color: t.colors.outlineVariant),
        ),
        child: WButton(
          icon: Symbols.content_paste_rounded,
          label: l10n.pasteOptions,
          tooltip: '${l10n.pasteOptions} (Ctrl)',
          onPressed: () => _menu.isOpen ? _menu.close() : _open(),
        ),
      ),
    );
  }
}
