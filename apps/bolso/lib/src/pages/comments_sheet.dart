// As conversas de um texto (D-142): ler, responder, resolver e reabrir. O que
// se faz aqui se vê na hora e vai na próxima sincronização.
import 'package:flutter/material.dart';
import 'package:psito_quill_book/comments.dart';

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';
import 'when_text.dart';

/// [threads] são as da cópia; [only] escolhe as que se mostram. [onGo] leva ao
/// parágrafo de uma.
Future<void> showComments(
  BuildContext context, {
  required Library library,
  required String folder,
  required String doc,
  required List<BookThread> threads,
  Set<CommentKey>? only,
  void Function(BookThread)? onGo,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _CommentsSheet(
    library: library,
    folder: folder,
    doc: doc,
    threads: threads,
    only: only,
    onGo: onGo,
  ),
);

class _CommentsSheet extends StatefulWidget {
  const _CommentsSheet({
    required this.library,
    required this.folder,
    required this.doc,
    required this.threads,
    required this.only,
    required this.onGo,
  });
  final Library library;
  final String folder, doc;
  final List<BookThread> threads;
  final Set<CommentKey>? only;
  final void Function(BookThread)? onGo;

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  /// A conversa que se responde.
  CommentKey? _answering;
  final _text = TextEditingController();

  @override
  void dispose() {
    _keep();
    _text.dispose();
    super.dispose();
  }

  /// Fechar no meio de uma resposta não a perde.
  void _keep() {
    if (_answering case final k?) {
      widget.library.keepReply(k, _text.text.trim());
    }
  }

  void _answer(CommentKey k) {
    _keep();
    _text.text = widget.library.replyOf(k);
    setState(() => _answering = k);
  }

  void _send(BookThread t) {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    _change(t, CommentAction.reply, text);
    widget.library.keepReply(t.root.key, '');
    _text.clear();
    setState(() => _answering = null);
  }

  void _change(BookThread t, CommentAction action, [String text = '']) =>
      widget.library.pending.putComment(
        widget.folder,
        widget.doc,
        widget.threads.firstWhere((x) => x.root.key == t.root.key),
        action,
        text: text,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context), library = widget.library;
    final can =
        library.isLinked(widget.folder) &&
        (library.desk?.can('comentarios') ?? false);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ListenableBuilder(
        listenable: library.pending,
        builder: (context, _) {
          final all = [
            for (final t in library.pending.commentsOver(
              widget.folder,
              widget.doc,
              widget.threads,
            ))
              if (widget.only?.contains(t.root.key) ?? true) t,
          ];
          return ListView(
            shrinkWrap: true,
            // A folha vai até embaixo da barra do Android.
            padding: EdgeInsets.fromLTRB(
              24,
              0,
              24,
              24 + MediaQuery.viewPaddingOf(context).bottom,
            ),
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.commentCount(all.length),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (!can && library.isLinked(widget.folder))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(l10n.commentsOldComputer),
                ),
              for (final (i, t) in all.indexed) ...[
                if (i > 0)
                  const Divider(height: 33)
                else
                  const SizedBox(height: 16),
                _thread(context, l10n, t, can: can),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _thread(
    BuildContext context,
    AppLocalizations l10n,
    BookThread t, {
    required bool can,
  }) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final quote = t.root.quote, go = widget.onGo;
    final open = go == null || t.para < 0
        ? null
        : () {
            Navigator.pop(context);
            go(t);
          };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (quote.isNotEmpty || open != null)
          Semantics(
            button: open != null,
            hint: open == null ? null : l10n.commentGoHint,
            child: InkWell(
              onTap: open,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: open == null ? 0 : 48),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  heightFactor: 1,
                  child: Container(
                    padding: const EdgeInsets.only(left: 12),
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(width: 3, color: colors.tertiary),
                      ),
                    ),
                    child: Text(
                      quote.isEmpty ? l10n.commentGo : quote,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        _said(context, l10n, t.root.key),
        for (final r in t.replies)
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 12),
            child: _said(context, l10n, r.key),
          ),
        if (t.resolved)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              spacing: 8,
              children: [
                Icon(Icons.check_circle, size: 18, color: colors.primary),
                Text(l10n.commentResolved),
              ],
            ),
          ),
        if (can && _answering == t.root.key)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: TextField(
              key: const Key('resposta'),
              controller: _text,
              autofocus: true,
              minLines: 1,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.commentReply,
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: l10n.commentKeepReply,
                  onPressed: () => _send(t),
                  icon: const Icon(Icons.check),
                ),
              ),
            ),
          )
        else if (can)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: () => _change(
                    t,
                    t.resolved ? CommentAction.reopen : CommentAction.resolve,
                  ),
                  child: Text(
                    t.resolved ? l10n.commentReopen : l10n.commentResolve,
                  ),
                ),
                TextButton(
                  onPressed: () => _answer(t.root.key),
                  child: Text(l10n.commentReply),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _said(BuildContext context, AppLocalizations l10n, CommentKey k) {
    final theme = Theme.of(context), at = DateTime.tryParse(k.date);
    // Sem autor é a resposta daqui, que ainda não foi.
    final mine = k.author.isEmpty && at != null
        ? widget.library.pending.replyId(
            widget.folder,
            widget.doc,
            k.date,
            k.text,
          )
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          [
            if (mine != null) ...[
              l10n.commentYou,
              l10n.commentWaiting,
            ] else ...[
              if (k.author.isNotEmpty) k.author,
              if (at != null) whenText(l10n, at),
            ],
          ].join(' · '),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(k.text, style: theme.textTheme.bodyLarge),
        if (mine != null && mine.isNotEmpty)
          TextButton(
            onPressed: () =>
                widget.library.pending.dropComment(widget.folder, mine),
            child: Text(l10n.commentDelete),
          ),
      ],
    );
  }
}
