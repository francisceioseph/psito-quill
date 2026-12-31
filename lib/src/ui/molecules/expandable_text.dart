// Um texto que uma pessoa escreveu num cartão (um comentário, o motivo de uma
// sugestão): cortado, ganha um botão para ler o resto. Quem cabe não o tem.
import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../atoms/w_button.dart';
import '../atoms/w_label.dart';

class ExpandableText extends StatefulWidget {
  const ExpandableText(
    this.text, {
    super.key,
    required this.maxLines,
    this.role = WLabelRole.text,
    this.tone,
    this.spoken = false,
  });

  final String text;

  /// As linhas de quando está fechado.
  final int maxLines;
  final WLabelRole role;
  final WLabelTone? tone;

  /// O cartão já diz o texto inteiro ao leitor de tela: aqui só o botão fala.
  final bool spoken;

  @override
  State<ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<ExpandableText>
    with AutomaticKeepAliveClientMixin {
  bool _open = false;

  /// Aberto, ele fica na lista: fechar sozinho faria a rolagem pular.
  @override
  bool get wantKeepAlive => _open;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    final label = WLabel(
      widget.text,
      role: widget.role,
      tone: widget.tone,
      maxLines: _open ? null : widget.maxLines,
    );
    return LayoutBuilder(
      builder: (context, box) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(excluding: widget.spoken, child: label),
          if (label.overflows(context, box.maxWidth, widget.maxLines))
            WTextButton(
              icon: _open
                  ? Symbols.expand_less_rounded
                  : Symbols.expand_more_rounded,
              label: _open ? l10n.textLess : l10n.textMore,
              onPressed: () {
                setState(() => _open = !_open);
                updateKeepAlive();
              },
            ),
        ],
      ),
    );
  }
}
