// O cartão da Revisão (D-142, D-149, D-161): flutua embaixo, com o trecho à
// vista em cima. Uma sugestão se aceita, se rejeita ou se muda antes; uma
// conversa se responde, se resolve, se muda e se apaga. Decidir passa à próxima.
// Tudo se vê na hora e vai na próxima sincronização.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/review.dart';

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';
import '../pending.dart';
import '../theme.dart';
import 'parts.dart';
import 'review_session.dart';
import 'when_text.dart';

/// O ícone, o nome e a cor de cada coisa por rever.
(IconData, String, Color) faceOf(
  ReviewEntry e,
  AppLocalizations l10n,
  ColorScheme colors,
) {
  final c = ReviewColors.of(colors);
  return switch (e) {
    TalkEntry() => (Icons.chat_bubble_outline, l10n.reviewComment, c.comment),
    SuggestionEntry(:final suggestion) => switch (suggestion.item.kind) {
      ReviewKind.insert => (Icons.add, l10n.reviewInsert, c.insert),
      ReviewKind.delete => (Icons.remove, l10n.reviewDelete, c.delete),
      ReviewKind.swap => (Icons.swap_horiz, l10n.reviewSwap, c.swap),
      ReviewKind.move => (Icons.swap_vert, l10n.reviewMove, c.format),
      ReviewKind.format => (Icons.text_format, l10n.reviewFormat, c.format),
      ReviewKind.other => (Icons.edit_note, l10n.reviewOther, c.format),
    },
  };
}

/// Quem fez, quando e em que lote.
String whoDid(BookSuggestion s, AppLocalizations l10n) => [
  if (s.item.author.isNotEmpty) reviewAuthor(s.item.author),
  if (s.item.date case final at?) whenText(l10n, at),
  if (s.item.lot.isNotEmpty) s.item.lot,
].join(' · ');

/// O texto de uma alteração numa linha só; o de uma quebra se diz.
String shownText(String text, AppLocalizations l10n) =>
    text.isEmpty || text.trim().isNotEmpty || !text.contains('\n')
    ? text.trim()
    : l10n.reviewLineBreak;

/// A superfície do cartão, que cresce até a metade da tela.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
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
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Os botões do cartão: os da pílula e, no canto, os ícones.
class _Actions extends StatelessWidget {
  const _Actions({required this.main, this.icons = const []});
  final List<Widget> main, icons;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: main,
        ),
        if (icons.isNotEmpty)
          Row(mainAxisSize: MainAxisSize.min, children: icons),
      ],
    ),
  );
}

/// O campo de uma resposta, de um comentário ou do texto de uma sugestão.
class _Form extends StatelessWidget {
  const _Form({
    required this.title,
    required this.quote,
    required this.hint,
    required this.action,
    required this.text,
    required this.onSave,
    required this.onCancel,
    this.book = false,
  });
  final String title, quote, hint, action;
  final TextEditingController text;
  final VoidCallback onSave, onCancel;

  /// O texto é do livro: a letra dele, numa linha só de parágrafo, e o que sai
  /// riscado em cima.
  final bool book;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Text(
          title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        if (quote.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              quote,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: bookTitleStyle(colors, 15).copyWith(
                color: book
                    ? ReviewColors.of(colors).delete
                    : colors.onSurfaceVariant,
                decoration: book ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('resposta'),
          controller: text,
          autofocus: true,
          minLines: 1,
          maxLines: 5,
          textCapitalization: book
              ? TextCapitalization.none
              : TextCapitalization.sentences,
          // Uma sugestão não abre um parágrafo.
          inputFormatters: [
            if (book) FilteringTextInputFormatter.singleLineFormatter,
          ],
          style: book ? bookTitleStyle(colors, 17) : null,
          decoration: InputDecoration(
            hintText: hint,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        _Actions(
          main: [
            FilledButton(onPressed: onSave, child: Text(action)),
            TextButton(
              onPressed: onCancel,
              child: Text(AppLocalizations.of(context).cancel),
            ),
          ],
        ),
      ],
    );
  }
}

/// Escrever um comentário novo no trecho [quote].
class NewCommentCard extends StatefulWidget {
  const NewCommentCard({
    super.key,
    required this.quote,
    required this.onSave,
    required this.onCancel,
  });
  final String quote;
  final ValueChanged<String> onSave;
  final VoidCallback onCancel;

  @override
  State<NewCommentCard> createState() => _NewCommentCardState();
}

class _NewCommentCardState extends State<NewCommentCard> {
  final _text = TextEditingController();
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _Sheet(
      children: [
        _Form(
          title: l10n.commentNew,
          quote: '“${widget.quote}”',
          hint: l10n.commentHint,
          action: l10n.commentDo,
          text: _text,
          onSave: () {
            final said = _text.text.trim();
            if (said.isNotEmpty) widget.onSave(said);
          },
          onCancel: widget.onCancel,
        ),
      ],
    );
  }
}

class ReviewCard extends StatefulWidget {
  const ReviewCard({
    super.key,
    required this.library,
    required this.session,
    required this.entry,
    required this.onGo,
    required this.onList,
  });
  final Library library;
  final ReviewSession session;
  final ReviewEntry entry;

  /// Vai a outra da fila, com o texto dela à vista.
  final ValueChanged<ReviewEntry> onGo;
  final VoidCallback onList;

  @override
  State<ReviewCard> createState() => _ReviewCardState();
}

enum _Writing { reply, comment, suggestion }

class _ReviewCardState extends State<ReviewCard> {
  _Writing? _writing;
  final _text = TextEditingController();

  ReviewSession get _s => widget.session;
  Pending get _pending => _s.pending;
  CommentKey get _root => (widget.entry as TalkEntry).thread.origin;

  @override
  void dispose() {
    // Fechar no meio de uma resposta não a perde.
    if (_writing == _Writing.reply) {
      widget.library.keepReply(_root, _text.text.trim());
    }
    _text.dispose();
    super.dispose();
  }

  void _write(_Writing what, String text) {
    _text.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() => _writing = what);
  }

  void _cancel() {
    if (_writing == _Writing.reply) {
      widget.library.keepReply(_root, _text.text.trim());
    }
    setState(() => _writing = null);
  }

  /// O que o computador sabe fazer, e se o livro é dele.
  bool get _linked => widget.library.isLinked(_s.folder);
  bool _can(String what) =>
      _linked && (widget.library.desk?.can(what) ?? false);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _Sheet(
      children: switch (widget.entry) {
        final SuggestionEntry e when _writing != null => [_editing(l10n, e)],
        final TalkEntry e when _writing != null => [_answering(l10n, e)],
        final SuggestionEntry e => [_head(l10n), ..._suggestion(l10n, e)],
        final TalkEntry e => [_head(l10n), ..._talk(l10n, e)],
      },
    );
  }

  /// O tipo, e a vez dela na fila.
  Widget _head(AppLocalizations l10n) {
    final colors = Theme.of(context).colorScheme;
    final (icon, name, color) = faceOf(widget.entry, l10n, colors);
    final left = _s.left;
    final at = left.indexWhere((e) => e.id == widget.entry.id);
    VoidCallback? go(int by) => left.length < 2 || at < 0
        ? null
        : () => widget.onGo(left[(at + by) % left.length]);
    final many = at >= 0 && left.length > 1;
    // Com a letra grande, a vez desce para a linha de baixo.
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                name,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (many)
              IconButton(
                tooltip: l10n.reviewBefore,
                onPressed: go(-1),
                icon: const Icon(Icons.chevron_left),
              ),
            Flexible(
              child: TextButton(
                onPressed: widget.onList,
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  foregroundColor: colors.onSurfaceVariant,
                ),
                child: Text(
                  at < 0
                      ? l10n.reviewSeeList
                      : l10n.reviewOf(at + 1, left.length),
                  semanticsLabel: at < 0
                      ? null
                      : '${l10n.reviewOf(at + 1, left.length)}. '
                            '${l10n.reviewSeeList}',
                ),
              ),
            ),
            if (many)
              IconButton(
                tooltip: l10n.reviewNext,
                onPressed: go(1),
                icon: const Icon(Icons.chevron_right),
              ),
          ],
        ),
      ],
    );
  }

  // --------------------------------------------------------- a sugestão --

  List<Widget> _suggestion(AppLocalizations l10n, SuggestionEntry e) {
    final colors = Theme.of(context).colorScheme;
    final soft = TextStyle(fontSize: 13, color: colors.onSurfaceVariant);
    final r = e.suggestion.item, book = bookTitleStyle(colors, 17);
    final can = _can('revisao');
    return [
      if (r.removed.isNotEmpty)
        Text(
          shownText(r.removed, l10n),
          style: book.copyWith(
            color: ReviewColors.of(colors).delete,
            decoration: TextDecoration.lineThrough,
          ),
        ),
      if (r.added.isNotEmpty) Text(shownText(r.added, l10n), style: book),
      const SizedBox(height: 8),
      if (r.comment.isNotEmpty)
        Text(r.comment, style: const TextStyle(fontSize: 15, height: 1.4)),
      Text(whoDid(e.suggestion, l10n), style: soft),
      if (!can && _linked)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(l10n.reviewOldComputer),
        ),
      if (can)
        _Actions(
          main: [
            FilledButton(
              onPressed: () =>
                  _s.verdict([e], Verdict.accept, l10n.reviewAccepted),
              child: Text(l10n.reviewAccept),
            ),
            FilledButton.tonal(
              onPressed: () =>
                  _s.verdict([e], Verdict.reject, l10n.reviewRejected),
              child: Text(l10n.reviewReject),
            ),
          ],
          icons: [
            if (e.suggestion.editable)
              IconButton(
                tooltip: l10n.reviewEdit,
                onPressed: () => _write(_Writing.suggestion, r.added.trim()),
                icon: const Icon(Icons.edit_outlined),
              ),
          ],
        ),
    ];
  }

  Widget _editing(AppLocalizations l10n, SuggestionEntry e) {
    final added = e.suggestion.item.added.replaceAll('\n', '');
    return _Form(
      title: l10n.reviewEdit,
      quote: e.suggestion.item.removed.trim(),
      hint: '',
      action: l10n.reviewAcceptThis,
      text: _text,
      book: true,
      onCancel: _cancel,
      onSave: () {
        final now = _text.text.trim(), was = added.trim();
        if (now.isEmpty) return;
        if (now == was) {
          return _s.verdict([e], Verdict.accept, l10n.reviewAccepted);
        }
        // Os espaços das pontas são do texto em volta.
        _s.verdict(
          [e],
          Verdict.edit,
          l10n.reviewAcceptedEdited,
          text: added.replaceFirst(was, now),
        );
      },
    );
  }

  // --------------------------------------------------------- a conversa --

  /// O comentário nasceu aqui, e o computador ainda não o tem.
  CommentChange? _born(BookThread t) => _pending
      .commentsIn(_s.folder, _s.doc)
      .where((c) => c.action == CommentAction.create && commentDone(t, c))
      .firstOrNull;

  void _change(BookThread t, CommentAction action, [String text = '']) =>
      _pending.putComment(_s.folder, _s.doc, t, action, text: text);

  List<Widget> _talk(AppLocalizations l10n, TalkEntry e) {
    final colors = Theme.of(context).colorScheme, t = e.thread;
    final born = _born(t), can = _can('comentarios'), more = _can('revisao');
    // A caminho do computador, ele espera a volta.
    final waits =
        born != null &&
        _pending.replyId(_s.folder, _s.doc, born.when, born.text).isEmpty;
    return [
      // Sem lugar no texto, o trecho se diz aqui.
      if (e.item == null && t.root.quote.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            t.root.quote,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
        ),
      _said(l10n, t.root.key, born: born != null),
      for (final r in t.replies)
        Padding(
          padding: const EdgeInsets.only(left: 16, top: 12),
          child: _said(l10n, r.key, reply: true),
        ),
      if (t.resolved)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            spacing: 8,
            children: [
              Icon(Icons.check_circle, size: 18, color: colors.primary),
              Expanded(child: Text(l10n.commentResolved)),
            ],
          ),
        ),
      if (!can && _linked)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(l10n.commentsOldComputer),
        ),
      if (can && !waits)
        _Actions(
          main: [
            if (born == null) ...[
              FilledButton(
                onPressed: () => t.resolved
                    ? _s.decide(
                        l10n.commentReopened,
                        () => _change(t, CommentAction.reopen),
                      )
                    : _s.decide(
                        l10n.commentResolvedDone,
                        () => _change(t, CommentAction.resolve),
                      ),
                child: Text(
                  t.resolved ? l10n.commentReopen : l10n.commentResolve,
                ),
              ),
              TextButton(
                onPressed: () =>
                    _write(_Writing.reply, widget.library.replyOf(_root)),
                child: Text(l10n.commentReply),
              ),
            ],
          ],
          icons: [
            if (more) ...[
              IconButton(
                tooltip: l10n.commentEdit,
                onPressed: () => _write(_Writing.comment, t.root.key.text),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: l10n.commentRemove,
                onPressed: () => _s.decide(
                  l10n.commentRemoved,
                  () => born == null
                      ? _change(t, CommentAction.remove)
                      : _pending.dropComment(_s.folder, born.id),
                ),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ],
        ),
    ];
  }

  Widget _answering(AppLocalizations l10n, TalkEntry e) {
    final t = e.thread, reply = _writing == _Writing.reply;
    return _Form(
      title: reply ? l10n.commentReply : l10n.commentEdit,
      quote: reply
          ? t.root.key.text
          : t.root.quote.isEmpty
          ? ''
          : '“${t.root.quote}”',
      hint: reply ? l10n.commentReplyHint : '',
      action: reply ? l10n.commentReply : l10n.commentSave,
      text: _text,
      onCancel: _cancel,
      onSave: () {
        final said = _text.text.trim();
        if (said.isEmpty) return;
        if (reply) {
          _change(t, CommentAction.reply, said);
          widget.library.keepReply(_root, '');
        } else if (_born(t) case final born?) {
          _pending.rewriteComment(_s.folder, born.id, said);
          setState(() => _writing = null);
          // Um que ainda não foi é o texto dele.
          return _s.follow((author: '', date: born.when, text: said));
        } else if (said != t.root.key.text) {
          _change(t, CommentAction.edit, said);
        }
        setState(() => _writing = null);
      },
    );
  }

  Widget _said(
    AppLocalizations l10n,
    CommentKey k, {
    bool born = false,
    bool reply = false,
  }) {
    final colors = Theme.of(context).colorScheme;
    final at = DateTime.tryParse(k.date);
    // Sem autor é a resposta daqui, que ainda não foi.
    final mine = born || reply && k.author.isEmpty && at != null
        ? _pending.replyId(_s.folder, _s.doc, k.date, k.text)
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
              if (k.author.isNotEmpty) reviewAuthor(k.author),
              if (at != null) whenText(l10n, at),
            ],
          ].join(' · '),
          style: TextStyle(fontSize: 13, color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 2),
        Text(k.text, style: const TextStyle(fontSize: 16, height: 1.5)),
        if (reply && mine != null && mine.isNotEmpty)
          TextButton(
            onPressed: () => _pending.dropComment(_s.folder, mine),
            child: Text(l10n.commentDelete),
          ),
      ],
    );
  }
}

/// O fim da fila: o que se decidiu, e o próximo capítulo com algo por rever.
class ReviewDoneCard extends StatelessWidget {
  const ReviewDoneCard({
    super.key,
    required this.session,
    required this.chapter,
    required this.next,
    required this.onNext,
    required this.onRead,
    required this.onList,
  });
  final ReviewSession session;
  final bool chapter;

  /// "Noite de vento · 5"; null: não há outro.
  final String? next;
  final VoidCallback onNext, onRead, onList;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final n = session.sum;
    final sum = [
      if (n.yes > 0) l10n.reviewSumYes(n.yes),
      if (n.no > 0) l10n.reviewSumNo(n.no),
      if (n.resolved > 0) l10n.reviewSumResolved(n.resolved),
      if (n.removed > 0) l10n.reviewSumRemoved(n.removed),
    ].join(', ');
    return _Sheet(
      children: [
        const SizedBox(height: 10),
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(
            chapter ? l10n.reviewDone : l10n.reviewDoneNote,
            style: bookTitleStyle(colors, 24),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          sum.isEmpty ? l10n.reviewNothingLeft : l10n.reviewGoesNext(sum),
          style: TextStyle(
            fontSize: 15,
            height: 1.45,
            color: colors.onSurfaceVariant,
          ),
        ),
        _Actions(
          main: [
            if (next case final title?)
              FilledButton(onPressed: onNext, child: Text(title)),
            next == null
                ? FilledButton(onPressed: onRead, child: Text(l10n.reviewRead))
                : TextButton(onPressed: onRead, child: Text(l10n.reviewRead)),
            // As conversas resolvidas continuam lá.
            if (session.resolved.isNotEmpty)
              TextButton(onPressed: onList, child: Text(l10n.reviewSeeList)),
          ],
        ),
      ],
    );
  }
}

/// "Aceita · Desfazer", embaixo da barra: o cartão ocupa o lugar de um aviso
/// comum.
class UndoPill extends StatelessWidget {
  const UndoPill({super.key, required this.say, required this.onUndo});
  final String say;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Material(
        color: colors.onSurface,
        borderRadius: BorderRadius.circular(24),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 18),
            Flexible(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  say,
                  style: TextStyle(fontSize: 14, color: colors.surface),
                ),
              ),
            ),
            TextButton(
              onPressed: onUndo,
              style: TextButton.styleFrom(
                foregroundColor: colors.surface,
                minimumSize: const Size(48, 48),
              ),
              child: Text(AppLocalizations.of(context).writeUndo),
            ),
          ],
        ),
      ),
    );
  }
}
