// A barra de escrever, em cima do teclado (D-149): só o que se usa digitando,
// com a letra de cada um em vez de um ícone. Estilo e Inserir ficam na barra de
// cima (`WriteActions`) e abrem um painel no lugar do teclado (D-147): o campo
// continua aberto, com o foco.
import 'package:flutter/material.dart';
import 'package:psito_quill_book/paragraphs.dart';

import '../../l10n/gen/app_localizations.dart';
import '../theme.dart';
import 'format_panel.dart';
import 'page_editor.dart';

class WriteTools extends StatefulWidget {
  const WriteTools({
    super.key,
    required this.editor,
    required this.book,
    this.onSplit,
    this.onNewChapter,
  });
  final PageEditor editor;
  final StyleBook book;

  /// Só num capítulo do manuscrito.
  final VoidCallback? onSplit, onNewChapter;

  @override
  State<WriteTools> createState() => _WriteToolsState();
}

class _WriteToolsState extends State<WriteTools> {
  PageEditor get _editor => widget.editor;
  late var _target = FieldFormat(_editor);

  @override
  void didUpdateWidget(WriteTools old) {
    super.didUpdateWidget(old);
    if (old.editor != _editor) _target = FieldFormat(_editor);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_editor, _editor.tools]),
    builder: (context, _) {
      final colors = Theme.of(context).colorScheme;
      final panel = _editor.panel;
      return DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.outlineVariant)),
        ),
        child: Material(
          color: floatingColor(colors),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(height: 52, child: _bar(AppLocalizations.of(context))),
                if (panel != null) ...[
                  const Divider(height: 1),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: (MediaQuery.sizeOf(context).height * 0.42)
                          .clamp(160, 340),
                    ),
                    child: switch (panel) {
                      WritePanel.format => FormatPanel(
                        target: _target,
                        book: widget.book,
                      ),
                      WritePanel.insert => _insert(
                        AppLocalizations.of(context),
                      ),
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _bar(AppLocalizations l10n) {
    final f = _editor.field;
    // Uma letra no lugar do ícone, com a cor que o botão daria a ele.
    Widget letter(
      String text,
      String label,
      double width, {
      TextStyle style = const TextStyle(fontSize: 18),
      bool? on,
      required VoidCallback run,
    }) => IconButton(
      tooltip: label,
      isSelected: on,
      onPressed: f == null ? null : run,
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        minimumSize: Size(width, 48),
        padding: const EdgeInsets.symmetric(horizontal: 6),
      ),
      icon: Builder(
        builder: (context) => Text(
          text,
          maxLines: 1,
          style: style.copyWith(height: 1, color: IconTheme.of(context).color),
        ),
      ),
    );
    return Row(
      children: [
        const SizedBox(width: 4),
        // Com a letra muito grande, os botões rolam; fechar fica à mão.
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              // Folgados: aqui se toca sem olhar.
              final w = (box.maxWidth / (_editor.canRedo ? 6 : 5)).clamp(
                48.0,
                60.0,
              );
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    SizedBox(
                      width: w,
                      child: IconButton(
                        tooltip: l10n.writeUndo,
                        onPressed: _editor.canUndo ? _editor.undo : null,
                        icon: const Icon(Icons.undo),
                      ),
                    ),
                    // Só depois de desfazer: a barra é estreita.
                    if (_editor.canRedo)
                      SizedBox(
                        width: w,
                        child: IconButton(
                          tooltip: l10n.writeRedo,
                          onPressed: _editor.redo,
                          icon: const Icon(Icons.redo),
                        ),
                      ),
                    letter('—', l10n.writeDash, w, run: _editor.insertDash),
                    letter(
                      '“ ”',
                      l10n.writeQuotes,
                      w,
                      run: _editor.insertQuotes,
                    ),
                    letter(
                      'B',
                      l10n.writeBold,
                      w,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                      on: f?.isOn(ParaRun.boldFlag) ?? false,
                      run: () => _editor.toggle(ParaRun.boldFlag),
                    ),
                    letter(
                      'I',
                      l10n.writeItalic,
                      w,
                      style: const TextStyle(
                        fontFamily: titleFont,
                        fontSize: 19,
                        fontStyle: FontStyle.italic,
                      ),
                      on: f?.isOn(ParaRun.italicFlag) ?? false,
                      run: () => _editor.toggle(ParaRun.italicFlag),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        IconButton(
          tooltip: l10n.writeHideKeyboard,
          onPressed: _editor.close,
          icon: const Icon(Icons.keyboard_arrow_down),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _insert(AppLocalizations l10n) {
    Widget row(IconData icon, String title, String about, VoidCallback run) =>
        ListTile(
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(about),
          onTap: run,
        );
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        row(
          Icons.more_horiz,
          l10n.sceneNew,
          l10n.sceneNewNote,
          _editor.insertScene,
        ),
        if (widget.onSplit case final run?)
          row(Icons.content_cut, l10n.chapterSplit, l10n.chapterSplitNote, run),
        if (widget.onNewChapter case final run?)
          row(
            Icons.post_add,
            l10n.chapterNewAfter,
            l10n.chapterNewAfterNote,
            run,
          ),
      ],
    );
  }
}

/// Estilo e Inserir, na barra de cima ao escrever.
class WriteActions extends StatelessWidget {
  const WriteActions({super.key, required this.editor});
  final PageEditor editor;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: editor,
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      Widget button(IconData icon, String label, WritePanel p) => IconButton(
        tooltip: label,
        isSelected: editor.panel == p,
        onPressed: editor.field == null ? null : () => editor.togglePanel(p),
        icon: Icon(icon),
      );
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(Icons.text_format, l10n.writeStyleShort, WritePanel.format),
          button(Icons.add, l10n.writeInsert, WritePanel.insert),
        ],
      );
    },
  );
}
