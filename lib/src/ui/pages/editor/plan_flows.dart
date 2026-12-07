import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../l10n/gen/app_localizations.dart';
import '../../../book/book.dart';
import '../../../book/book_controller.dart';
import '../../../book/notes.dart';
import '../../../commands/commands_plan.dart';
import '../../../document/document_controller.dart';
import '../../../document/workspace.dart';
import 'flow_scope.dart';
import 'panels_controller.dart';

/// Os fluxos do livro planejado (Etapa 13): as batidas e o Roteiro (D-112).
/// É o receptor dos comandos de [PlanViewActions] (Extract Class: a página
/// já tem 700 linhas, e o que é do livro planejado mora aqui).
class PlanFlows implements PlanViewActions {
  PlanFlows({
    required this.workspace,
    required this.scope,
    required this.panels,
    required this.backToDocument,
  });

  final Workspace workspace;
  final FlowScope scope;
  final PanelsController panels;

  /// Devolve a tela à página, com o foco no texto.
  final VoidCallback backToDocument;

  DocumentController get _doc => workspace.doc;
  BookController get _books => workspace.book;

  /// O capítulo (ou rascunho) da tela, se é do livro: o das batidas.
  BookNode? get currentPlanNode {
    final path = _doc.path, dir = _books.dir, book = _books.book;
    if (path == null || dir == null || book == null) return null;
    for (final n in [...book.chapters, ...book.drafts]) {
      if (_books.pathOf(n) == path) return n;
    }
    return null;
  }

  @override
  void toggleBeats() => panels.toggleBeats();

  @override
  bool get beatsOpen => panels.beats;

  @override
  void toggleRoteiro() {
    panels.toggleRoteiro(bookOpen: _books.isOpen);
    if (!panels.roteiro) backToDocument();
  }

  @override
  bool get roteiroOpen => panels.roteiro && _books.isOpen;

  /// Abre o capítulo e volta do Roteiro para a página.
  void openFromRoteiro(BookNode chapter) {
    workspace.openChapter(chapter);
    panels.closeRoteiro();
    WidgetsBinding.instance.addPostFrameCallback((_) => backToDocument());
  }

  /// "Neste capítulo" (D-112): as notas citadas no texto do capítulo da
  /// tela, pela cópia da busca (a mesma do Localizar), num isolate. Pedido
  /// quando o painel abre; nada fica guardado.
  Future<List<BookNote>> notesInChapter() async {
    final notes = _books.book?.notes ?? const <BookNote>[];
    if (notes.isEmpty || !_doc.isOpen) return const [];
    final copy = await _doc.searchCopy();
    if (copy == null) return const [];
    final ids = await notesMentionedInFile(copy, flat: true, notes: notes);
    return [
      for (final n in notes)
        if (ids.contains(n.id)) n,
    ];
  }

  /// Abre a nota [note] numa aba (o corpo dela é um ODT, D-114).
  void openNote(BookNote note) => workspace.openNote(note);

  /// Uma batida saiu: o aviso com "Desfazer" (o Ctrl+Z é do motor).
  void beatRemoved(VoidCallback undo) {
    if (!scope.mounted()) return;
    final context = scope.context();
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(l10n.beatsRemoved),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(label: l10n.commandUndo, onPressed: undo),
      ),
    );
  }
}
