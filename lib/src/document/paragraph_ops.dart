// As trocas de parágrafos que a macro `AplicarParagrafos` recebe (D-133), no
// próprio argumento (o Basic do Quill não abre arquivo): separadas por `|`, só
// em ASCII, com os textos em hexadecimal.
import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/merge.dart';
import 'package:psito_quill_book/paragraphs.dart';

import '../kit/lok/quill_macros.dart' show basicHex;

/// [computer] são os parágrafos de antes: o estilo só vai numa troca se
/// mudou.
String paragraphOps(List<ParaOp> ops, List<Para> computer) {
  final out = <String>[];
  // O alinhamento: vazio fica como está; "e" volta ao do estilo.
  String runs(Para p, {ParaAlign? was}) => [
    ';',
    if (p.align != was)
      switch (p.align) {
        null => '',
        ParaAlign.style => 'e',
        ParaAlign.start => '0',
        ParaAlign.end => '1',
        ParaAlign.justify => '2',
        ParaAlign.center => '3',
      },
    for (final r in p.runs) ';${r.flags.toRadixString(16)}:${basicHex(r.text)}',
  ].join();
  for (final o in ops) {
    if (o.kind != ParaOpKind.replace) continue;
    final was = computer[o.at], same = o.para!.style == was.style;
    final style = same ? '' : o.para!.style;
    // Trocar de estilo já tira o alinhamento posto à mão.
    out.add(
      'T;${o.at};${basicHex(style)}'
      '${runs(o.para!, was: same ? was.align : ParaAlign.style)}',
    );
  }
  // Os que mudam a ordem vêm de trás para a frente: cada um só mexe no que já
  // passou. No mesmo índice, os novos entram antes de ele sair.
  final moves = [
    for (final (i, o) in ops.indexed)
      if (o.kind != ParaOpKind.replace) (i, o),
  ];
  moves.sort((a, b) {
    final at = b.$2.at.compareTo(a.$2.at);
    if (at != 0) return at;
    final kind = a.$2.kind.index.compareTo(b.$2.kind.index);
    return kind != 0 ? kind : b.$1.compareTo(a.$1);
  });
  for (final (_, o) in moves) {
    out.add(
      o.kind == ParaOpKind.delete
          ? 'D;${o.at}'
          : 'I;${o.at};${basicHex(o.para!.style)}${runs(o.para!)}',
    );
  }
  return out.join('|');
}

/// As linhas da macro `Comentarios` (D-142): os textos vão em hexadecimal, e a
/// data só com os números.
String commentOps(List<CommentChange> changes) => [
  // Mudar ou apagar um vem depois do resto: os outros o acham pelo texto.
  for (final c in [
    ...changes.where((c) => !c.action.isNew),
    ...changes.where((c) => c.action == CommentAction.edit),
    ...changes.where((c) => c.action == CommentAction.remove),
  ])
    [
      switch (c.action) {
        CommentAction.reply => 'R',
        CommentAction.resolve => 'S',
        CommentAction.reopen => 'A',
        CommentAction.edit => 'E',
        CommentAction.remove => 'X',
        // Esse é a macro `Comentar`.
        CommentAction.create => '',
      },
      basicHex(c.at.author),
      c.at.date.replaceAll(RegExp(r'\D'), ''),
      basicHex(c.at.text),
      basicHex(c.text),
      c.when.replaceAll(RegExp(r'\D'), ''),
    ].join(';'),
].join('|');
