// O esqueleto dos diálogos (C9.6, D-106). Template Method: o WDialog fixa o
// título, os botões, o Enter e o foco; cada diálogo dá só o conteúdo e as
// ações. O Esc desiste, também nas janelas que o clique fora não fecha (D-119),
// e um PopScope em volta continua valendo: ele diz quando não se pode sair.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../atoms/w_button.dart';
import '../tokens/tokens.dart';

/// - normal: desistir e as ações secundárias;
/// - primary: a ação que o Enter roda;
/// - danger: a que apaga ou descarta. Tem o destaque da principal, mas nem o
///   Enter nem o foco inicial a alcançam: quem apaga, escolhe.
enum WDialogActionKind { normal, primary, danger }

/// Um botão de diálogo. [onPressed] null: desligado.
class WDialogAction {
  const WDialogAction(
    this.label,
    this.onPressed, {
    this.kind = WDialogActionKind.normal,
  });
  final String label;
  final VoidCallback? onPressed;
  final WDialogActionKind kind;
}

class WDialog extends StatefulWidget {
  const WDialog({
    super.key,
    required this.title,
    required this.content,
    required this.actions,
    this.width,
    this.semanticLabel,
  });

  final String title;
  final Widget content;

  /// Na ordem da tela: a principal por último.
  final List<WDialogAction> actions;

  /// A largura do conteúdo; null: a que ele pedir.
  final double? width;
  final String? semanticLabel;

  @override
  State<WDialog> createState() => _WDialogState();
}

class _WDialogState extends State<WDialog> {
  // Onde o foco descansa quando o diálogo não tem campo nem ação principal
  // ligada: sem foco aqui dentro, o Enter não chegaria ao diálogo.
  final _rest = FocusNode(skipTraversal: true, debugLabel: 'WDialog');

  final _primaryNode = FocusNode(debugLabel: 'WDialog.primary');

  @override
  void initState() {
    super.initState();
    // Um campo com autofocus só o pede depois do primeiro quadro, e um botão
    // com autofocus passaria na frente dele. Por isso o diálogo pede o dele
    // por último, numa microtarefa: o pedido só vale se ninguém pegou o foco.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => scheduleMicrotask(_takeFocus),
    );
  }

  void _takeFocus() {
    if (!mounted) return;
    FocusScope.of(context).autofocus(_primary == null ? _rest : _primaryNode);
  }

  @override
  void dispose() {
    _primaryNode.dispose();
    _rest.dispose();
    super.dispose();
  }

  VoidCallback? get _primary {
    for (final a in widget.actions) {
      if (a.kind == WDialogActionKind.primary) return a.onPressed;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final width = widget.width;
    return Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.enter, includeRepeats: false):
            _SubmitIntent(),
        SingleActivator(LogicalKeyboardKey.numpadEnter, includeRepeats: false):
            _SubmitIntent(),
        SingleActivator(LogicalKeyboardKey.escape, includeRepeats: false):
            _CancelIntent(),
      },
      child: Actions(
        actions: {
          _SubmitIntent: _SubmitAction(_primary),
          _CancelIntent: CallbackAction<_CancelIntent>(
            onInvoke: (_) => Navigator.maybePop(context),
          ),
        },
        child: Focus(
          focusNode: _rest,
          includeSemantics: false,
          child: AlertDialog(
            semanticLabel: widget.semanticLabel,
            title: Text(
              widget.title,
              style: t.font.title.copyWith(
                color: t.colors.onSurface,
                fontFamily: t.font.family,
              ),
            ),
            content: width == null
                ? widget.content
                : SizedBox(width: width, child: widget.content),
            actions: [for (final a in widget.actions) _button(a)],
          ),
        ),
      ),
    );
  }

  Widget _button(WDialogAction a) => WTextButton(
    label: a.label,
    onPressed: a.onPressed,
    tone: a.kind == WDialogActionKind.normal ? WTone.normal : WTone.filled,
    focusNode: a.kind == WDialogActionKind.primary ? _primaryNode : null,
  );
}

class _CancelIntent extends Intent {
  const _CancelIntent();
}

class _SubmitIntent extends Intent {
  const _SubmitIntent();
}

/// O Enter do diálogo. Desligado, a tecla segue o caminho dela.
class _SubmitAction extends Action<_SubmitIntent> {
  _SubmitAction(this.submit);
  final VoidCallback? submit;

  @override
  bool isEnabled(_SubmitIntent intent) => submit != null && _enterIsFree();

  @override
  void invoke(_SubmitIntent intent) => submit!();

  /// O Enter não é de ninguém mais: nem de um botão focado (que ele aperta),
  /// nem de um campo de várias linhas, nem de um campo com o próprio Enter.
  static bool _enterIsFree() {
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused == null) return true;
    final field = focused.findAncestorStateOfType<EditableTextState>()?.widget;
    if (field != null) {
      return field.maxLines == 1 && field.onSubmitted == null;
    }
    return Actions.maybeFind<ActivateIntent>(focused) == null;
  }
}

/// O showDialog dos [WDialog].
Future<T?> showWDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) => showDialog<T>(
  context: context,
  barrierDismissible: barrierDismissible,
  builder: builder,
);
