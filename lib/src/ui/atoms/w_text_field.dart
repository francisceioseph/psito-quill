// Átomo de campo de texto: busca, paleta, nome de estilo, medidas.
//
// Um TextField do Flutter (o IME, a seleção e o leitor de tela de graça),
// com as cores, o tipo e o desenho (moderno ou bisel afundado) dos tokens.
import 'package:flutter/material.dart';

import '../tokens/tokens.dart';

class WTextField extends StatelessWidget {
  const WTextField({
    super.key,
    required this.label,
    this.controller,
    this.focusNode,
    this.hint,
    this.width,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
    this.onEditingComplete,
    this.error = false,
    this.textAlign = TextAlign.start,
    this.lines = 1,
    this.maxLines,
    this.expands = false,
    this.enabled = true,
  });

  /// O nome para o leitor de tela ("Localizar").
  final String label;
  final TextEditingController? controller;
  final FocusNode? focusNode;

  /// O texto de fundo, com o campo vazio (o rótulo, se null).
  final String? hint;
  final double? width;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onEditingComplete;

  /// Contorno de erro (nada encontrado, nome repetido).
  final bool error;
  final TextAlign textAlign;

  /// Mais de uma linha (a sinopse do fichário): o campo cresce na altura.
  final int lines;

  /// Até onde ele cresce (null: quatro linhas além de [lines]).
  final int? maxLines;

  /// Ocupa a altura toda do pai (o texto de uma nota), rolando por dentro.
  final bool expands;

  /// false: só leitura (um documento que não se pode editar).
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final c = t.colors;
    final bevel = t.component == ComponentStyle.bevel;
    final edge = error ? c.danger : c.outlineVariant;

    final singleLine = lines == 1 && !expands;

    InputBorder border(Color color, double w) => bevel
        // Afundado: escuro em cima e à esquerda.
        ? OutlineInputBorder(
            borderRadius: BorderRadius.zero,
            borderSide: BorderSide(color: c.bevelDark, width: 2),
          )
        : OutlineInputBorder(
            borderRadius: BorderRadius.circular(t.radius.control),
            borderSide: BorderSide(color: color, width: w),
          );

    return SizedBox(
      width: width,
      child: TextField(
        enabled: enabled,
        expands: expands,
        minLines: expands ? null : lines,
        maxLines: expands ? null : (singleLine ? 1 : maxLines ?? lines + 4),
        textAlignVertical: expands ? TextAlignVertical.top : null,
        keyboardType: singleLine ? null : TextInputType.multiline,
        controller: controller,
        focusNode: focusNode,
        autofocus: autofocus,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        onEditingComplete: onEditingComplete,
        textAlign: textAlign,
        cursorColor: c.onSurface,
        style: t.font.body.copyWith(
          color: c.onSurface,
          fontFamily: t.font.family,
        ),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: bevel ? c.paper : c.surfaceLowest,
          hintText: hint ?? label,
          hintStyle: t.font.body.copyWith(
            color: c.onSurfaceVariant,
            fontFamily: t.font.family,
          ),
          contentPadding: EdgeInsets.symmetric(
            horizontal: t.space.md,
            vertical: t.space.sm + (bevel ? 5 : 2),
          ),
          enabledBorder: border(edge, 1),
          focusedBorder: border(error ? c.danger : c.focusRing, 2),
          border: border(edge, 1),
        ),
      ),
    );
  }
}
