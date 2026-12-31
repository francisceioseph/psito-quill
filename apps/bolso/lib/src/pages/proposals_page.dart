// "Propostas da IA" (D-166): o que ela quer mudar no livro, com o motivo e o que
// muda, e a resposta da pessoa. Quem aplica é o computador, com a conferência
// dele; aqui a resposta espera, e até ir dá para voltar atrás.
import 'package:flutter/material.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/proposals.dart';
import 'package:psito_quill_book/review.dart' show aiProgramName;
import 'package:psito_quill_book/structure_plan.dart';
import 'package:psito_quill_sync/packet.dart' show ProposalOutcome;

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';
import '../proposals.dart';
import '../theme.dart';
import 'parts.dart';
import 'when_text.dart';

/// No alto do livro, enquanto há o que decidir ou uma resposta por ir.
class ProposalsTile extends StatelessWidget {
  const ProposalsTile({super.key, required this.library, required this.dir});
  final Library library;
  final String dir;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library.proposals,
    builder: (context, _) {
      final folder = nameOf(dir), all = library.proposals.of(folder);
      if (all.isEmpty) return const SizedBox.shrink();
      final l10n = AppLocalizations.of(context);
      final colors = Theme.of(context).colorScheme;
      final left = all
          .where((p) => library.proposals.answerOf(folder, p.id) == null)
          .length;
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
        child: Floating(
          radius: 20,
          child: ListTile(
            contentPadding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
            leading: Icon(Icons.auto_awesome_outlined, color: colors.primary),
            title: Text(
              left > 0
                  ? l10n.proposalsLeft(left)
                  : l10n.proposalsGoing(all.length),
            ),
            subtitle: left > 0 ? Text(l10n.proposalsAbout) : null,
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ProposalsPage(library: library, dir: dir),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class ProposalsPage extends StatefulWidget {
  const ProposalsPage({super.key, required this.library, required this.dir});
  final Library library;
  final String dir;

  @override
  State<ProposalsPage> createState() => _ProposalsPageState();
}

class _ProposalsPageState extends State<ProposalsPage> {
  String get _folder => nameOf(widget.dir);
  int get _current => widget.library.versions[_folder] ?? 0;
  late int _version;
  late Book? _book;

  @override
  void initState() {
    super.initState();
    _version = _current;
    _book = widget.library.open(widget.dir);
    widget.library.addListener(_onLibrary);
  }

  @override
  void dispose() {
    widget.library.removeListener(_onLibrary);
    super.dispose();
  }

  /// O livro mudou: o antes e o depois são sobre o de agora.
  void _onLibrary() {
    if (_version == _current) return;
    setState(() {
      _version = _current;
      _book = widget.library.open(widget.dir);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), box = widget.library.proposals;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.proposals)),
      body: ListenableBuilder(
        listenable: box,
        builder: (context, _) {
          final all = box.of(_folder), book = _book;
          if (all.isEmpty || book == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  book == null ? l10n.bookUnreadable : l10n.proposalsNone,
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.builder(
            padding: EdgeInsets.fromLTRB(
              24,
              8,
              24,
              MediaQuery.paddingOf(context).bottom + 24,
            ),
            itemCount: all.length,
            itemBuilder: (context, i) => Padding(
              key: ValueKey(all[i].id),
              padding: const EdgeInsets.only(bottom: 20),
              child: _Card(box: box, folder: _folder, book: book, p: all[i]),
            ),
          );
        },
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.box,
    required this.folder,
    required this.book,
    required this.p,
  });
  final Proposals box;
  final String folder;
  final Book book;
  final Proposal p;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 14, color: colors.onSurfaceVariant);
    final body = _body(l10n, colors, muted);
    final yes = box.answerOf(folder, p.id), said = box.saidOf(folder, p.id);
    final program = aiProgramName(p.program);
    final news = switch ((yes, said?.outcome)) {
      (_?, ProposalOutcome.closed) => l10n.proposalClosed,
      (true, _) => l10n.proposalAccepted,
      (false, _) => l10n.proposalRefused,
      (null, ProposalOutcome.stale) => l10n.proposalStale,
      (null, ProposalOutcome.tracked) => l10n.proposalTracked(said!.title),
      (null, ProposalOutcome.failed) => l10n.proposalFailed,
      _ when body == null => l10n.proposalStale,
      _ => null,
    };
    return Semantics(
      container: true,
      child: Floating(
        radius: 20,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(_title(l10n), style: bookTitleStyle(colors, 20)),
              ),
              const SizedBox(height: 2),
              Text(
                '${program.isEmpty ? l10n.proposalAi : l10n.proposalAiName(program)}'
                ' · ${whenText(l10n, p.at)}',
                style: muted,
              ),
              if (p.why.isNotEmpty) ...[
                const SizedBox(height: 10),
                _Long(p.why, lines: 4),
              ],
              if (body != null) ...[const SizedBox(height: 14), ...body],
              if (news != null) ...[
                const SizedBox(height: 14),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    news,
                    style: TextStyle(
                      height: 1.4,
                      color: yes == null ? colors.error : colors.onSurface,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  if (yes != null)
                    TextButton(
                      onPressed: () => box.answer(folder, p.id, null),
                      child: Text(l10n.proposalUndo),
                    )
                  else ...[
                    TextButton(
                      onPressed: () => box.answer(folder, p.id, false),
                      child: Text(l10n.proposalRefuse),
                    ),
                    FilledButton(
                      onPressed: body == null
                          ? null
                          : () => box.answer(folder, p.id, true),
                      child: Text(l10n.proposalAccept),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _title(AppLocalizations l10n) => switch (p.body) {
    BeatsProposal(:final chapter) => switch (book.find(chapter)) {
      (final n, _) => l10n.proposalBeats(n.title),
      null => l10n.proposalBeatsBare,
    },
    NoteProposal(:final note) =>
      note == null ? l10n.proposalNoteNew : l10n.proposalNoteMore,
    _ => l10n.proposalStructure,
  };

  /// O que muda; null: não vale mais no livro de agora.
  List<Widget>? _body(
    AppLocalizations l10n,
    ColorScheme colors,
    TextStyle muted,
  ) {
    Widget item(String s) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ExcludeSemantics(child: Text('•  ')),
          Expanded(child: Text(s, style: const TextStyle(height: 1.4))),
        ],
      ),
    );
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
          for (final line in _works(plan, l10n)) item(line),
          const SizedBox(height: 8),
          Text(
            l10n.proposalTree,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          TreeChanges(rows: treeDiff(book, plan.book)),
          if (plan.work.any((w) => w is! CreateWork)) ...[
            const SizedBox(height: 10),
            Text(l10n.proposalSafe, style: muted),
          ],
        ];
      case final BeatsProposal b:
        final node = book.find(b.chapter)?.$1;
        if (node == null || node.isPart || b.over(node.beats) == null) {
          return null;
        }
        return [
          if (node.beats.isNotEmpty) ...[
            Text(
              b.replaces == null
                  ? l10n.proposalBeatsAdd
                  : l10n.proposalBeatsReplace,
              style: muted,
            ),
            const SizedBox(height: 6),
          ],
          for (final beat in b.beats) item(beat),
        ];
      case final NoteProposal b:
        final note = book.notes.where((n) => n.id == b.note).firstOrNull;
        if (b.note != null && note == null) return null;
        return [
          Text(
            '${note?.name ?? b.title} · ${_kind(l10n, note?.kind ?? b.type)}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (b.aliases.isNotEmpty)
            Text(l10n.proposalAliases(b.aliases.join(', ')), style: muted),
          if (b.text.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            _Long(b.text.trim(), lines: 12),
          ],
        ];
      case null:
        return null;
    }
  }

  static String _kind(AppLocalizations l10n, NoteKind k) => switch (k) {
    NoteKind.character => l10n.proposalKindCharacter,
    NoteKind.place => l10n.proposalKindPlace,
    NoteKind.faction => l10n.proposalKindFaction,
    NoteKind.term => l10n.proposalKindTerm,
    NoteKind.timeline => l10n.kindTimeline,
  };

  List<String> _works(Planned plan, AppLocalizations l10n) {
    String title(String id) =>
        plan.book.findAny(id)?.title ?? book.findAny(id)?.title ?? '';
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
            book.findAny(gone)?.title ?? title(gone),
            title(id),
          ),
          DraftWork(:final id) => l10n.proposalDraft(title(id)),
        },
    ];
  }
}

/// A árvore com o que sai e o que entra, numa coluna só. O que não muda se
/// resume numa linha, com uma vizinha de cada lado para situar.
class TreeChanges extends StatelessWidget {
  const TreeChanges({super.key, required this.rows});
  final List<TreeRow> rows;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 14, color: colors.onSurfaceVariant);
    bool same(int i) => rows[i].was != null && rows[i].now != null;
    bool near(int i) =>
        !same(i) ||
        (i > 0 && !same(i - 1)) ||
        (i + 1 < rows.length && !same(i + 1));
    final out = <Widget>[];
    for (var i = 0; i < rows.length;) {
      if (near(i)) {
        out.add(_row(rows[i], l10n, colors));
        i++;
        continue;
      }
      var k = i;
      while (k < rows.length && !near(k)) {
        k++;
      }
      out.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(l10n.proposalSame(k - i), style: muted),
        ),
      );
      i = k;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: out,
    );
  }

  static Widget _row(TreeRow r, AppLocalizations l10n, ColorScheme colors) {
    final review = ReviewColors.of(colors);
    final line = r.now ?? r.was!, gone = r.now == null, fresh = r.was == null;
    final said = line.number == null
        ? line.title
        : '${line.number}. ${line.title}';
    return Semantics(
      container: true,
      label: gone
          ? l10n.proposalGone(said)
          : fresh
          ? l10n.proposalFresh(said)
          : said,
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: 2),
        padding: EdgeInsets.fromLTRB(line.part == null ? 8 : 24, 5, 8, 5),
        decoration: BoxDecoration(
          color: gone
              ? review.deleteWash
              : fresh
              ? review.insertWash
              : null,
          borderRadius: BorderRadius.circular(6),
        ),
        // O sinal diz o mesmo que a cor.
        child: Text(
          '${gone
              ? '−  '
              : fresh
              ? '+  '
              : ''}$said',
          style: TextStyle(
            fontSize: 14,
            height: 1.4,
            fontWeight: line.number == null ? FontWeight.w600 : null,
            color: gone
                ? review.delete
                : fresh
                ? review.insert
                : colors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// Um texto longo, que abre inteiro num toque.
class _Long extends StatefulWidget {
  const _Long(this.text, {required this.lines});
  final String text;
  final int lines;

  @override
  State<_Long> createState() => _LongState();
}

class _LongState extends State<_Long> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = DefaultTextStyle.of(context).style
        .merge(const TextStyle(height: 1.45));
    return LayoutBuilder(
      builder: (context, box) {
        final measure = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: widget.lines,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: box.maxWidth);
        final long = measure.didExceedMaxLines;
        measure.dispose();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.text,
              style: style,
              maxLines: _open ? null : widget.lines,
              overflow: _open ? null : TextOverflow.ellipsis,
            ),
            if (long)
              TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => setState(() => _open = !_open),
                child: Text(_open ? l10n.proposalLess : l10n.proposalMore),
              ),
          ],
        );
      },
    );
  }
}
