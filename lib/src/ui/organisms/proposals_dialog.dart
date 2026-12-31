// "Propostas da IA" (D-165): o que ela quer mudar no livro, com o motivo, o
// antes e o depois, e a decisão da pessoa. Uma proposta entra inteira ou não
// entra, e a última coisa que se decide é daqui: a IA não aceita nada.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../ai/ai_proposals.dart';
import '../../book/beats.dart' show beatProgress;
import '../../book/book.dart';
import '../../book/structure_plan.dart';
import '../../document/review.dart' show aiProgramName;
import '../../document/structure_apply.dart' show ApplyProblem;
import '../atoms/w_button.dart';
import '../atoms/w_label.dart';
import '../molecules/expandable_text.dart';
import '../molecules/review_card.dart' show reviewWhen;
import '../molecules/w_dialog.dart';
import '../tokens/tokens.dart';
import 'notes_panel.dart' show noteKindLabel;

Future<void> showProposalsDialog(BuildContext context, AiProposals box) =>
    showWDialog<void>(context, builder: (_) => ProposalsDialog(box: box));

class ProposalsDialog extends StatefulWidget {
  const ProposalsDialog({super.key, required this.box});
  final AiProposals box;

  @override
  State<ProposalsDialog> createState() => _ProposalsDialogState();
}

class _ProposalsDialogState extends State<ProposalsDialog> {
  /// A que o Quill está fazendo ou desfazendo agora.
  String? _working;
  final _said = <String, String>{};

  Future<void> _run(Proposal p, Future<String?> Function() work) async {
    setState(() {
      _working = p.id;
      _said.remove(p.id);
    });
    final String? wrong;
    try {
      wrong = await work();
    } finally {
      if (mounted) setState(() => _working = null);
    }
    if (mounted && wrong != null) setState(() => _said[p.id] = wrong!);
  }

  Future<String?> _accept(Proposal p) async {
    final l10n = AppLocalizations.of(context);
    final no = await widget.box.accept(p);
    return no == null
        ? null
        : switch (no.problem) {
            ApplyProblem.busy => l10n.proposalBusy,
            ApplyProblem.cancelled => l10n.proposalCancelled,
            ApplyProblem.stale => l10n.proposalStale,
            ApplyProblem.tracked => l10n.proposalTracked(no.title),
            ApplyProblem.failed => l10n.proposalFailed,
          };
  }

  Future<String?> _undo(Proposal p) async {
    final l10n = AppLocalizations.of(context);
    return await widget.box.undo(p) ? null : l10n.proposalUndoFailed;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), t = QuillTokens.of(context);
    return WDialog(
      title: l10n.proposalsTitle,
      width: 680,
      content: ListenableBuilder(
        listenable: Listenable.merge([widget.box, widget.box.workspace.book]),
        builder: (context, _) {
          final all = widget.box.all;
          final waiting = [
            for (final p in all)
              if (p.state == ProposalState.waiting) p,
          ];
          final settled = [
            for (final p in all)
              if (p.state != ProposalState.waiting) p,
          ];
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.65,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (waiting.isEmpty) WLabel(l10n.proposalsNone, maxLines: 4),
                  for (final p in waiting) _card(p, l10n, t),
                  if (settled.isNotEmpty) ...[
                    SizedBox(height: t.space.lg),
                    WLabel(l10n.proposalsSettled, role: WLabelRole.group),
                    SizedBox(height: t.space.sm),
                    for (final p in settled.take(10)) _settled(p, l10n, t),
                  ],
                ],
              ),
            ),
          );
        },
      ),
      actions: [
        WDialogAction(l10n.dialogClose, () => Navigator.maybePop(context)),
      ],
    );
  }

  String _who(Proposal p, AppLocalizations l10n) =>
      '${p.program.isEmpty ? l10n.aiAuthorUnknown : l10n.aiAuthor(aiProgramName(p.program))}'
      ' · ${reviewWhen(context, p.at)}';

  String _title(Proposal p, AppLocalizations l10n) => switch (p.body) {
    StructureProposal() => l10n.proposalStructure,
    BeatsProposal(:final chapter) => switch (_nodeOf(chapter)) {
      final n? => l10n.proposalBeats(n.title),
      null => l10n.proposalBeatsBare,
    },
    NoteProposal(:final note) =>
      note == null ? l10n.proposalNoteNew : l10n.proposalNoteMore,
    null => switch (p.kind) {
      StructureProposal.name => l10n.proposalStructure,
      BeatsProposal.name => l10n.proposalBeatsBare,
      _ => l10n.proposalNoteNew,
    },
  };

  BookNode? _nodeOf(String id) => widget.box.workspace.book.book?.find(id)?.$1;

  Widget _card(Proposal p, AppLocalizations l10n, QuillTokens t) {
    final working = _working == p.id;
    final body = _body(p, l10n, t);
    return Semantics(
      container: true,
      child: Container(
        margin: EdgeInsets.only(bottom: t.space.md),
        padding: EdgeInsets.all(t.space.lg),
        decoration: BoxDecoration(
          border: Border.all(color: t.colors.outlineVariant),
          borderRadius: BorderRadius.circular(t.radius.panel),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(_title(p, l10n), style: t.font.title),
            ),
            WLabel(_who(p, l10n), role: WLabelRole.meta),
            SizedBox(height: t.space.sm),
            ExpandableText(p.why, maxLines: 4),
            SizedBox(height: t.space.md),
            ...body ??
                [
                  WLabel(
                    l10n.proposalStale,
                    tone: WLabelTone.danger,
                    maxLines: 4,
                  ),
                ],
            if (_said[p.id] case final said?) ...[
              SizedBox(height: t.space.sm),
              Semantics(
                liveRegion: true,
                child: WLabel(said, tone: WLabelTone.danger, maxLines: 4),
              ),
            ],
            SizedBox(height: t.space.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (working)
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: WLabel(
                        l10n.proposalWorking,
                        role: WLabelRole.meta,
                      ),
                    ),
                  ),
                WTextButton(
                  label: l10n.proposalRefuse,
                  onPressed: _working != null
                      ? null
                      : () => widget.box.refuse(p),
                ),
                SizedBox(width: t.space.sm),
                WTextButton(
                  label: l10n.proposalAccept,
                  tone: WTone.filled,
                  onPressed: _working != null || body == null
                      ? null
                      : () => unawaited(_run(p, () => _accept(p))),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _settled(Proposal p, AppLocalizations l10n, QuillTokens t) => Padding(
    padding: EdgeInsets.only(bottom: t.space.sm),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WLabel(
                '${switch (p.state) {
                  ProposalState.accepted => l10n.proposalAccepted,
                  ProposalState.refused => l10n.proposalRefused,
                  ProposalState.withdrawn => l10n.proposalWithdrawn,
                  _ => l10n.proposalUndone,
                }} · ${_title(p, l10n)}',
              ),
              WLabel(p.why, role: WLabelRole.meta, maxLines: 2),
              if (_said[p.id] case final said?)
                WLabel(said, tone: WLabelTone.danger, maxLines: 3),
            ],
          ),
        ),
        if (widget.box.canUndo(p))
          WTextButton(
            label: l10n.proposalUndo,
            icon: Symbols.undo_rounded,
            onPressed: _working != null
                ? null
                : () => unawaited(_run(p, () => _undo(p))),
          ),
      ],
    ),
  );

  /// null: não vale mais.
  List<Widget>? _body(Proposal p, AppLocalizations l10n, QuillTokens t) {
    final book = widget.box.workspace.book.book;
    if (book == null) return null;
    switch (p.body) {
      case final StructureProposal b:
        final Planned plan;
        var n = 0;
        try {
          plan = planBook(book, b.steps, newId: (_) => 'novo-${++n}');
        } on PlanRefused {
          return null;
        }
        return [
          for (final line in _works(book, plan, l10n))
            Padding(
              padding: EdgeInsets.only(bottom: t.space.xs),
              child: WLabel('• $line', maxLines: 3),
            ),
          SizedBox(height: t.space.sm),
          TreeChanges(rows: treeDiff(book, plan.book)),
          SizedBox(height: t.space.sm),
          WLabel(l10n.proposalSafe, role: WLabelRole.meta, maxLines: 3),
        ];
      case final BeatsProposal b:
        final node = _nodeOf(b.chapter);
        if (node == null || b.over(node.beats) == null) return null;
        return [
          if (beatProgress(node) != null) ...[
            WLabel(
              b.replaces == null
                  ? l10n.proposalBeatsAdd
                  : l10n.proposalBeatsReplace,
              role: WLabelRole.meta,
            ),
            SizedBox(height: t.space.xs),
          ],
          for (final beat in b.beats) WLabel('• $beat', maxLines: 6),
        ];
      case final NoteProposal b:
        final note = b.note == null
            ? null
            : book.notes.where((n) => n.id == b.note).firstOrNull;
        if (b.note != null && note == null) return null;
        return [
          WLabel(
            '${note?.name ?? b.title} · ${noteKindLabel(l10n, note?.kind ?? b.type)}',
          ),
          if (b.aliases.isNotEmpty)
            WLabel(
              l10n.proposalAliases(b.aliases.join(', ')),
              role: WLabelRole.meta,
              maxLines: 2,
            ),
          if (b.text.trim().isNotEmpty) ...[
            SizedBox(height: t.space.sm),
            ExpandableText(b.text.trim(), maxLines: 12),
          ],
        ];
      case null:
        return null;
    }
  }

  static List<String> _works(Book was, Planned plan, AppLocalizations l10n) {
    String title(String id) =>
        plan.book.findAny(id)?.title ?? was.findAny(id)?.title ?? '';
    return [
      for (final w in plan.work)
        switch (w) {
          CreateWork(:final id) => switch (plan.book
              .findAny(id)
              ?.beats
              .length) {
            null || 0 => l10n.proposalCreate(title(id)),
            final n => l10n.proposalCreateBeats(title(id), n),
          },
          SplitWork(:final id, :final fresh, :final step) => l10n.proposalSplit(
            title(id),
            title(fresh),
            step.opening,
          ),
          MergeWork(:final id, :final gone) => l10n.proposalMerge(
            was.findAny(gone)?.title ?? title(gone),
            title(id),
          ),
          DraftWork(:final id) => l10n.proposalDraft(title(id)),
        },
    ];
  }
}

/// O antes e o depois lado a lado. O que não muda se resume numa linha, com uma
/// vizinha de cada lado para situar.
class TreeChanges extends StatelessWidget {
  const TreeChanges({super.key, required this.rows});
  final List<TreeRow> rows;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), t = QuillTokens.of(context);
    bool same(int i) => rows[i].was != null && rows[i].now != null;
    final near = [
      for (var i = 0; i < rows.length; i++)
        !same(i) ||
            (i > 0 && !same(i - 1)) ||
            (i + 1 < rows.length && !same(i + 1)),
    ];
    final out = <Widget>[
      ExcludeSemantics(
        child: Row(
          children: [
            for (final s in [l10n.proposalBefore, l10n.proposalAfter])
              Expanded(child: WLabel(s, role: WLabelRole.group)),
          ],
        ),
      ),
      SizedBox(height: t.space.xs),
    ];
    for (var i = 0; i < rows.length;) {
      if (near[i]) {
        out.add(_row(rows[i], l10n, t));
        i++;
        continue;
      }
      var k = i;
      while (k < rows.length && !near[k]) {
        k++;
      }
      out.add(
        Padding(
          padding: EdgeInsets.symmetric(vertical: t.space.xs),
          child: WLabel(l10n.proposalSame(k - i), role: WLabelRole.meta),
        ),
      );
      i = k;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: out,
    );
  }

  Widget _row(TreeRow r, AppLocalizations l10n, QuillTokens t) {
    final c = t.colors, same = r.was != null && r.now != null;
    String said(TreeLine l) => l.number == null
        ? l10n.proposalPart(l.title)
        : '${l.number}. ${l.title}';
    Widget cell(TreeLine? l, Color color, String sign) => Expanded(
      child: l == null
          ? const SizedBox.shrink()
          : Container(
              padding: EdgeInsets.fromLTRB(
                l.part == null ? t.space.sm : t.space.lg,
                t.space.xs,
                t.space.sm,
                t.space.xs,
              ),
              // A cor só acompanha o sinal, que diz o mesmo sem ela.
              color: same ? null : color.withValues(alpha: 0.12),
              child: WLabel(
                same ? said(l) : '$sign ${said(l)}',
                tone: same ? WLabelTone.muted : WLabelTone.normal,
                maxLines: 2,
              ),
            ),
    );
    final label = same
        ? said(r.now!)
        : r.was != null
        ? l10n.proposalRowGone(said(r.was!))
        : l10n.proposalRowFresh(said(r.now!));
    return Semantics(
      container: true,
      label: label,
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          cell(r.was, c.changeDelete, '−'),
          SizedBox(width: t.space.sm),
          cell(r.now, c.changeInsert, '+'),
        ],
      ),
    );
  }
}
