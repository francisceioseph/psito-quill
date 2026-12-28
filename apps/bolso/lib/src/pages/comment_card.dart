// O cartão de uma conversa do texto (D-142, D-149): flutua embaixo, com o
// trecho marcado à vista em cima, e as setas vão de uma à outra. O que se faz
// aqui se vê na hora e vai na próxima sincronização.
import 'package:flutter/material.dart';
import 'package:psito_quill_book/comments.dart';

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';
import '../pending.dart';
import 'parts.dart';
import 'when_text.dart';

class CommentCard extends StatefulWidget {
  const CommentCard({
    super.key,
    required this.library,
    required this.folder,
    required this.doc,
    required this.thread,
    required this.copy,
    this.onBefore,
    this.onNext,
  });
  final Library library;
  final String folder, doc;

  /// A conversa com o que se fez aqui, e a da cópia.
  final BookThread thread, copy;
  final VoidCallback? onBefore, onNext;

  @override
  State<CommentCard> createState() => _CommentCardState();
}

class _CommentCardState extends State<CommentCard> {
  bool _answering = false;
  final _text = TextEditingController();

  Pending get _pending => widget.library.pending;
  CommentKey get _root => widget.thread.root.key;

  @override
  void dispose() {
    // Fechar no meio de uma resposta não a perde.
    if (_answering) widget.library.keepReply(_root, _text.text.trim());
    _text.dispose();
    super.dispose();
  }

  void _answer() {
    _text.text = widget.library.replyOf(_root);
    setState(() => _answering = true);
  }

  void _send() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    _change(CommentAction.reply, text);
    widget.library.keepReply(_root, '');
    _text.clear();
    setState(() => _answering = false);
  }

  void _change(CommentAction action, [String text = '']) => _pending.putComment(
    widget.folder,
    widget.doc,
    widget.copy,
    action,
    text: text,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final library = widget.library, t = widget.thread;
    final linked = library.isLinked(widget.folder);
    final can = linked && (library.desk?.can('comentarios') ?? false);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        child: Floating(
          radius: 24,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.45,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Sem lugar no texto, o trecho se diz aqui.
                  if (t.para < 0 && t.root.quote.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        t.root.quote,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                    ),
                  _said(context, l10n, _root),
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
                          Icon(
                            Icons.check_circle,
                            size: 18,
                            color: colors.primary,
                          ),
                          Expanded(child: Text(l10n.commentResolved)),
                        ],
                      ),
                    ),
                  if (!can && linked)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(l10n.commentsOldComputer),
                    ),
                  if (can && _answering)
                    TextField(
                      key: const Key('resposta'),
                      controller: _text,
                      autofocus: true,
                      minLines: 1,
                      maxLines: 5,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: l10n.commentReply,
                        suffixIcon: IconButton(
                          tooltip: l10n.commentKeepReply,
                          onPressed: _send,
                          icon: const Icon(Icons.check),
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (can && !_answering)
                        Wrap(
                          spacing: 4,
                          children: [
                            FilledButton(
                              onPressed: () => _change(
                                t.resolved
                                    ? CommentAction.reopen
                                    : CommentAction.resolve,
                              ),
                              child: Text(
                                t.resolved
                                    ? l10n.commentReopen
                                    : l10n.commentResolve,
                              ),
                            ),
                            TextButton(
                              onPressed: _answer,
                              child: Text(l10n.commentReply),
                            ),
                          ],
                        )
                      else
                        const SizedBox.shrink(),
                      if (widget.onBefore != null || widget.onNext != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: l10n.commentBefore,
                              onPressed: widget.onBefore,
                              icon: const Icon(Icons.chevron_left),
                            ),
                            IconButton(
                              tooltip: l10n.commentNext,
                              onPressed: widget.onNext,
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _said(BuildContext context, AppLocalizations l10n, CommentKey k) {
    final theme = Theme.of(context), at = DateTime.tryParse(k.date);
    // Sem autor é a resposta daqui, que ainda não foi.
    final mine = k.author.isEmpty && at != null
        ? _pending.replyId(widget.folder, widget.doc, k.date, k.text)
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
            onPressed: () => _pending.dropComment(widget.folder, mine),
            child: Text(l10n.commentDelete),
          ),
      ],
    );
  }
}
