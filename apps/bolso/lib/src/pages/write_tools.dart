// A barra de escrever, em cima do teclado: desfazer, formatar, as marcas, o
// travessão e o que se põe no texto. Formatar e Inserir abrem um painel no lugar
// do teclado (D-147): o campo continua aberto, com o foco.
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

  void _toggle(WritePanel p) =>
      _editor.panel == p ? _editor.showKeyboard() : _editor.showPanel(p);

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
    Widget mark(IconData icon, String label, int flag) => IconButton(
      tooltip: label,
      isSelected: f?.isOn(flag) ?? false,
      onPressed: f == null ? null : () => _editor.toggle(flag),
      icon: Icon(icon),
    );
    return Row(
      children: [
        const SizedBox(width: 4),
        // Numa tela estreita, os botões rolam; fechar fica sempre à mão.
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                IconButton(
                  tooltip: l10n.writeUndo,
                  onPressed: _editor.canUndo ? _editor.undo : null,
                  icon: const Icon(Icons.undo),
                ),
                // Só depois de desfazer: a barra é estreita.
                if (_editor.canRedo)
                  IconButton(
                    tooltip: l10n.writeRedo,
                    onPressed: _editor.redo,
                    icon: const Icon(Icons.redo),
                  ),
                IconButton(
                  tooltip: l10n.writeFormat,
                  isSelected: _editor.panel == WritePanel.format,
                  onPressed: f == null
                      ? null
                      : () => _toggle(WritePanel.format),
                  icon: const Icon(Icons.text_format),
                ),
                mark(Icons.format_bold, l10n.writeBold, ParaRun.boldFlag),
                mark(Icons.format_italic, l10n.writeItalic, ParaRun.italicFlag),
                IconButton(
                  tooltip: l10n.writeDash,
                  onPressed: f == null ? null : _editor.insertDash,
                  icon: const Icon(Icons.horizontal_rule),
                ),
                IconButton(
                  tooltip: l10n.writeInsert,
                  isSelected: _editor.panel == WritePanel.insert,
                  onPressed: f == null
                      ? null
                      : () => _toggle(WritePanel.insert),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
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
