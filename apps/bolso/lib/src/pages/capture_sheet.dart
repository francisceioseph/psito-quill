// Guardar uma ideia em dois toques (D-140): o texto, e para onde vai. O título
// sai das primeiras palavras. Fechar sem guardar não perde nada: a ideia volta
// na próxima vez.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/paragraphs.dart';

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';
import 'book_tiles.dart';
import 'page_text.dart';
import 'reader_page.dart';

enum IdeaKind { draft, note, beat }

/// O nome de um texto que não ganhou um: a primeira linha, em palavras
/// inteiras.
String titleOf(String text) {
  final line = text.trim().split('\n').first.trim();
  if (line.length <= 40) return line;
  final cut = line.substring(0, 40), space = cut.lastIndexOf(' ');
  return '${(space < 12 ? cut : cut.substring(0, space)).trimRight()}…';
}

/// O link do widget e do atalho do ícone.
const captureLink = 'psitoquill://anotar';

/// Abre a folha para o livro da pasta [dir], e o aviso de onde a ideia ficou
/// leva a ela.
Future<void> captureIdea(
  BuildContext context, {
  required Library library,
  required String dir,
  required ScaffoldMessengerState messenger,
  required Future<void> Function(Route<void>) push,
  IdeaKind kind = IdeaKind.draft,
}) async {
  final book = library.open(dir);
  if (book == null) return;
  final l10n = AppLocalizations.of(context);
  final last = library.lastRead(dir);
  // Uma batida entra no capítulo em que se estava.
  final chapter = last == null ? null : book.find(last)?.$1;
  final done = await showModalBottomSheet<(String, ReadingDoc?)>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) =>
        _CaptureSheet(library: library, dir: dir, chapter: chapter, kind: kind),
  );
  if (done == null) return;
  final (said, doc) = done;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(said),
        // Com um botão, ele ficaria para sempre, por cima do que vem depois.
        persist: false,
        action: doc == null
            ? null
            : SnackBarAction(
                label: l10n.ideaOpen,
                onPressed: () => unawaited(
                  push(
                    MaterialPageRoute(
                      builder: (_) => ReaderPage(
                        library: library,
                        book: library.open(dir) ?? book,
                        dir: dir,
                        doc: doc,
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
}

class _CaptureSheet extends StatefulWidget {
  const _CaptureSheet({
    required this.library,
    required this.dir,
    required this.chapter,
    required this.kind,
  });
  final Library library;
  final String dir;
  final BookNode? chapter;
  final IdeaKind kind;

  @override
  State<_CaptureSheet> createState() => _CaptureSheetState();
}

class _CaptureSheetState extends State<_CaptureSheet> {
  late final _text = TextEditingController(text: widget.library.jot);
  late IdeaKind _kind = widget.kind;
  NoteKind _noteKind = NoteKind.character;
  late final AppLifecycleListener _life;
  late final Timer _keyboard;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onHide: _keep);
    // Aberta pelo widget, a janela ainda não tem o foco quando o campo pede o
    // teclado, e o Android ignora o pedido: pede-se de novo.
    _keyboard = Timer(const Duration(milliseconds: 600), () {
      if (View.of(context).viewInsets.bottom == 0) {
        unawaited(
          SystemChannels.textInput.invokeMethod<void>('TextInput.show'),
        );
      }
    });
  }

  void _keep() => widget.library.keepJot(_text.text.trim());

  @override
  void dispose() {
    _keep();
    _keyboard.cancel();
    _life.dispose();
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final l10n = AppLocalizations.of(context);
    final text = _text.text.trim();
    if (text.isEmpty) return;
    final folder = nameOf(widget.dir), pending = widget.library.pending;
    final title = titleOf(text);
    final (String, ReadingDoc?) said;
    if (_kind == IdeaKind.beat) {
      final node = widget.chapter!, before = pending.planOf(folder, node);
      pending.putPlan(
        folder,
        node.id,
        before,
        before.copyWith(
          beats: [
            ...before.beats,
            (
              id: newBeatId(),
              text: text.replaceAll(RegExp(r'\s*\n\s*'), ' '),
              done: false,
            ),
          ],
        ),
      );
      said = (l10n.ideaInBeats(node.title), null);
    } else {
      final note = _kind == IdeaKind.note;
      final id = pending.addIdea(folder, title, [
        for (final line in text.split('\n'))
          if (line.trim().isNotEmpty)
            Para('Text body', [ParaRun(line.trimRight())]),
      ], kind: note ? _noteKind : null);
      said = (
        note ? l10n.ideaInNotes : l10n.ideaInDrafts,
        ReadingDoc.fresh(id, title),
      );
    }
    _text.clear();
    Navigator.pop(context, said);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final small = TextStyle(fontSize: 13, color: colors.onSurfaceVariant);
    final chapter = widget.chapter;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.ideaFresh, style: small),
              TextField(
                key: const Key('ideia'),
                controller: _text,
                autofocus: true,
                minLines: 3,
                maxLines: 8,
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(fontSize: 17, height: 1.55),
                decoration: InputDecoration(
                  hintText: l10n.ideaHint,
                  border: InputBorder.none,
                ),
              ),
              if (_kind == IdeaKind.beat)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(l10n.ideaBeatHow(chapter!.title), style: small),
                ),
              if (_kind == IdeaKind.note)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final k in NoteKind.values)
                        ChoiceChip(
                          label: Text(kindLabel(l10n, k)),
                          selected: k == _noteKind,
                          onSelected: (_) => setState(() => _noteKind = k),
                        ),
                    ],
                  ),
                ),
              // Para onde vai e guardar, na mesma linha, em cima do teclado.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Wrap(
                    children: [
                      _place(IdeaKind.draft, l10n.ideaDraft),
                      _place(IdeaKind.note, l10n.ideaNote),
                      if (chapter != null) _place(IdeaKind.beat, l10n.ideaBeat),
                    ],
                  ),
                  ValueListenableBuilder(
                    valueListenable: _text,
                    builder: (context, v, _) => FilledButton(
                      onPressed: v.text.trim().isEmpty ? null : _save,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(64, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                      ),
                      child: Text(l10n.ideaKeep),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Para onde a ideia vai: a escolhida tem fundo.
  Widget _place(IdeaKind kind, String label) {
    final colors = Theme.of(context).colorScheme, on = kind == _kind;
    return Semantics(
      selected: on,
      inMutuallyExclusiveGroup: true,
      child: TextButton(
        onPressed: () => setState(() => _kind = kind),
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 44),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          backgroundColor: on ? colors.primaryContainer : null,
          foregroundColor: on ? colors.onPrimaryContainer : colors.onSurface,
        ),
        child: Text(label),
      ),
    );
  }
}
