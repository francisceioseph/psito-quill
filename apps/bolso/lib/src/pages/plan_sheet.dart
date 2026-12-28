// O plano do capítulo, por cima da leitura: a sinopse, o status e as batidas.
// Num livro do computador pareado, tudo se muda aqui (D-132); numa cópia
// solta, só se lê.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/merge.dart';

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';
import '../theme.dart';
import 'parts.dart';

Future<void> showPlanSheet(
  BuildContext context, {
  required Library library,
  required String dir,
  required BookNode node,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (context) => _PlanSheet(library: library, dir: dir, node: node),
);

/// `[[Ana Ruiz]]` → "Ana Ruiz".
String withoutBrackets(String text) =>
    text.replaceAllMapped(RegExp(r'\[\[([^\]]+)\]\]'), (m) => m[1]!);

String statusLabel(AppLocalizations l10n, ChapterStatus s) => switch (s) {
  ChapterStatus.draft => l10n.statusDraft,
  ChapterStatus.revision => l10n.statusRevision,
  ChapterStatus.done => l10n.statusDone,
};

class _PlanSheet extends StatefulWidget {
  const _PlanSheet({
    required this.library,
    required this.dir,
    required this.node,
  });
  final Library library;
  final String dir;
  final BookNode node;

  @override
  State<_PlanSheet> createState() => _PlanSheetState();
}

class _PlanSheetState extends State<_PlanSheet> {
  late final String _folder = nameOf(widget.dir);
  late final bool _canWrite = widget.library.isLinked(_folder);
  late final NodePlan _before = widget.library.pending.planOf(
    _folder,
    widget.node,
  );
  late NodePlan _plan = _before;
  late final _synopsis = TextEditingController(text: _plan.synopsis);
  final _fresh = TextEditingController();
  final _freshFocus = FocusNode();

  /// A batida com o campo aberto.
  String? _editing;
  final _beat = TextEditingController();
  Timer? _save;
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    widget.library.writerOpened();
    _life = AppLifecycleListener(onHide: _flush);
  }

  @override
  void dispose() {
    _closeBeat();
    _addFresh();
    _flush();
    _life.dispose();
    widget.library.writerClosed();
    _synopsis.dispose();
    _fresh.dispose();
    _freshFocus.dispose();
    _beat.dispose();
    super.dispose();
  }

  void _set(NodePlan plan) {
    _plan = plan;
    _save?.cancel();
    _save = Timer(const Duration(milliseconds: 400), _flush);
  }

  void _flush() {
    if (_save == null) return;
    _save!.cancel();
    _save = null;
    widget.library.pending.putPlan(_folder, widget.node.id, _before, _plan);
  }

  void _setBeats(List<PlanBeat> beats) => _set(_plan.copyWith(beats: beats));

  void _toggle(PlanBeat b) => setState(
    () => _setBeats([
      for (final x in _plan.beats)
        x.id == b.id ? (id: x.id, text: x.text, done: !x.done) : x,
    ]),
  );

  void _openBeat(PlanBeat b) => setState(() {
    _closeBeat();
    _editing = b.id;
    _beat.text = b.text;
  });

  /// O campo da batida volta à lista; vazio, ela fica como era.
  void _closeBeat() {
    final id = _editing, text = _beat.text.trim();
    _editing = null;
    if (id == null || text.isEmpty) return;
    if (_plan.beats.any((b) => b.id == id && b.text != text)) {
      _setBeats([
        for (final b in _plan.beats)
          b.id == id ? (id: id, text: text, done: b.done) : b,
      ]);
    }
  }

  void _addFresh() {
    final text = _fresh.text.trim();
    if (text.isEmpty) return;
    _fresh.clear();
    _setBeats([..._plan.beats, (id: newBeatId(), text: text, done: false)]);
  }

  void _move(int from, int to) => setState(() {
    final beats = [..._plan.beats];
    beats.insert(to, beats.removeAt(from));
    _setBeats(beats);
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final nothing = _plan.synopsis.isEmpty && _plan.beats.isEmpty;
    return SafeArea(
      child: Padding(
        // O teclado não cobre o campo.
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.8,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            children: [
              Semantics(
                header: true,
                child: Text(
                  widget.node.title,
                  style: bookTitleStyle(colors, 24),
                ),
              ),
              const SizedBox(height: 6),
              if (_canWrite) ...[
                TextField(
                  key: const Key('sinopse'),
                  controller: _synopsis,
                  maxLines: null,
                  textCapitalization: TextCapitalization.sentences,
                  style: text.bodyLarge,
                  // Sem moldura: é o texto do capítulo, e não um formulário.
                  decoration: InputDecoration(
                    hintText: l10n.synopsisHint,
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onChanged: (v) => _set(_plan.copyWith(synopsis: v)),
                ),
                const SizedBox(height: 10),
              ] else if (nothing)
                Text(l10n.noPlan)
              else if (_plan.synopsis.isNotEmpty) ...[
                Text(_plan.synopsis, style: text.bodyLarge),
                const SizedBox(height: 20),
              ],
              if (_canWrite)
                ReorderableListView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  onReorderItem: _move,
                  children: [
                    for (final (i, b) in _plan.beats.indexed)
                      _beatRow(context, l10n, i, b),
                  ],
                )
              else
                for (final b in _plan.beats) _beatRead(context, l10n, b),
              if (_canWrite) ...[
                TextField(
                  key: const Key('nova-batida'),
                  controller: _fresh,
                  focusNode: _freshFocus,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: l10n.beatNew,
                    hintStyle: TextStyle(color: colors.primary),
                    prefixIcon: Align(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: 1,
                      child: Icon(Icons.add, size: 22, color: colors.primary),
                    ),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    border: InputBorder.none,
                  ),
                  onSubmitted: (_) {
                    setState(_addFresh);
                    _freshFocus.requestFocus();
                  },
                ),
                const SizedBox(height: 16),
                PillChoice<ChapterStatus>(
                  options: {
                    for (final s in ChapterStatus.values)
                      s: statusLabel(l10n, s),
                  },
                  chosen: _plan.status,
                  onChoose: (s) =>
                      setState(() => _set(_plan.copyWith(status: s))),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Icon _check(BuildContext context, AppLocalizations l10n, PlanBeat b) {
    final colors = Theme.of(context).colorScheme;
    return Icon(
      b.done ? Icons.check_circle : Icons.radio_button_unchecked,
      size: 22,
      color: b.done ? colors.primary : colors.outline,
      semanticLabel: b.done ? l10n.beatDone : l10n.beatPending,
    );
  }

  Widget _beatRead(BuildContext context, AppLocalizations l10n, PlanBeat b) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _check(context, l10n, b),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                withoutBrackets(b.text),
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
          ],
        ),
      );

  Widget _beatRow(
    BuildContext context,
    AppLocalizations l10n,
    int i,
    PlanBeat b,
  ) {
    final style = Theme.of(context).textTheme.bodyLarge;
    return Row(
      key: ValueKey(b.id),
      children: [
        IconButton(
          tooltip: b.done ? l10n.beatUndo : l10n.beatDo,
          onPressed: () => _toggle(b),
          // A caixa fica na margem do texto.
          padding: EdgeInsets.zero,
          alignment: AlignmentDirectional.centerStart,
          icon: _check(context, l10n, b),
        ),
        Expanded(
          child: _editing == b.id
              ? TextField(
                  key: const Key('batida'),
                  controller: _beat,
                  autofocus: true,
                  maxLines: null,
                  textInputAction: TextInputAction.done,
                  textCapitalization: TextCapitalization.sentences,
                  style: style,
                  onSubmitted: (_) => setState(_closeBeat),
                  onTapOutside: (_) => setState(_closeBeat),
                )
              : InkWell(
                  onTap: () => _openBeat(b),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(withoutBrackets(b.text), style: style),
                  ),
                ),
        ),
        if (_editing == b.id)
          // Faz parte do campo: tocar nele não o fecha antes.
          TextFieldTapRegion(
            child: IconButton(
              tooltip: l10n.beatRemove,
              onPressed: () => setState(() {
                _editing = null;
                _setBeats([
                  for (final x in _plan.beats)
                    if (x.id != b.id) x,
                ]);
              }),
              icon: const Icon(Icons.delete_outline),
            ),
          )
        else
          ReorderableDragStartListener(
            index: i,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 0, 14),
              child: Icon(
                Icons.drag_handle,
                size: 20,
                color: Theme.of(context).colorScheme.outline,
                semanticLabel: l10n.beatMove,
              ),
            ),
          ),
      ],
    );
  }
}
