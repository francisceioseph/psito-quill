import 'package:flutter/widgets.dart';

import '../tokens/tokens.dart';

enum WLabelTone { normal, muted, danger }

/// Sobre o fundo de destaque (a linha escolhida, o aviso): o texto e o ícone
/// usam a cor `onSecondaryContainer`, que no Clássico é o branco sobre o
/// azul-marinho (D-110).
class OnAccent extends InheritedWidget {
  const OnAccent({super.key, required super.child});

  /// A cor do texto ou do ícone aqui: [normal] fora do destaque.
  static Color ink(BuildContext context, Color normal) =>
      context.getInheritedWidgetOfExactType<OnAccent>() == null
      ? normal
      : QuillTokens.of(context).colors.onSecondaryContainer;

  @override
  bool updateShouldNotify(OnAccent old) => false;
}

/// O papel do texto (Design Tokens, D-104): quem escreve diz o que o texto é,
/// e o tema diz o tamanho. Assim um papel muda sem arrastar os outros.
enum WLabelRole {
  /// O texto do painel: um nome, um título, uma ocorrência (`body`).
  text,

  /// O apoio: uma contagem, uma data, o autor (`bodySmall`, na cor apagada).
  meta,

  /// O nome de um grupo de controles: "Cor da fonte", "Recuos" (`group`).
  group,
}

/// Texto da interface (não do documento), com o tipo e a cor do tema.
class WLabel extends StatelessWidget {
  const WLabel(
    this.text, {
    super.key,
    this.tone,
    this.role = WLabelRole.text,
    this.heading = false,
    this.maxLines = 1,
  });

  final String text;

  /// null: a cor do papel (apagada no [WLabelRole.meta] e no
  /// [WLabelRole.group]).
  final WLabelTone? tone;
  final WLabelRole role;

  /// Título de seção (maior e mais forte).
  final bool heading;

  /// null: o texto inteiro.
  final int? maxLines;

  /// O texto passa de [lines] linhas nesta largura.
  bool overflows(BuildContext context, double width, int lines) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(_style(context)),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: lines,
    )..layout(maxWidth: width);
    final over = painter.didExceedMaxLines;
    painter.dispose();
    return over;
  }

  TextStyle _style(BuildContext context) {
    final t = QuillTokens.of(context);

    final byRole = role == WLabelRole.text
        ? WLabelTone.normal
        : WLabelTone.muted;
    final color = switch (tone ?? byRole) {
      WLabelTone.normal => OnAccent.ink(context, t.colors.onSurface),
      WLabelTone.muted => OnAccent.ink(context, t.colors.onSurfaceVariant),
      WLabelTone.danger => t.colors.danger,
    };

    final TextStyle style = heading
        ? t.font.title
        : switch (role) {
            WLabelRole.text => t.font.body,
            WLabelRole.meta => t.font.bodySmall,
            WLabelRole.group => t.font.group,
          };

    return style.copyWith(
      color: color,
      fontWeight: heading ? FontWeight.w600 : null,
      fontFamily: t.font.family,
    );
  }

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: maxLines,
    overflow: maxLines == null ? null : TextOverflow.ellipsis,
    style: _style(context),
  );
}
