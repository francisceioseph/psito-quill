// Buscar no livro inteiro (D-140): a aba do livro, e por cima da leitura.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:psito_quill_book/book.dart';

import '../../l10n/gen/app_localizations.dart';
import '../finder.dart';
import '../library.dart';
import 'page_text.dart';
import 'plan_sheet.dart';

class SearchView extends StatefulWidget {
  const SearchView({
    super.key,
    required this.library,
    required this.dir,
    required this.book,
    required this.onOpen,
  });
  final Library library;
  final String dir;
  final Book book;

  /// Abre um documento no parágrafo do achado.
  final void Function(ReadingDoc doc, {int? at}) onOpen;

  @override
  State<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<SearchView> {
  final _query = TextEditingController();
  late BookFinder _finder;
  FindResult? _result;

  @override
  void initState() {
    super.initState();
    _start();
    widget.library.pending.addListener(_again);
  }

  @override
  void didUpdateWidget(SearchView old) {
    super.didUpdateWidget(old);
    if (!identical(old.book, widget.book)) _again();
  }

  @override
  void dispose() {
    widget.library.pending.removeListener(_again);
    _finder.close();
    _query.dispose();
    super.dispose();
  }

  void _start() =>
      _finder = BookFinder(findDocs(widget.library, widget.dir, widget.book));

  /// O livro ou o que se escreveu mudou: lê de novo.
  void _again() {
    _finder.close();
    _start();
    unawaited(_find());
  }

  Future<void> _find() async {
    final q = _query.text;
    if (q.trim().length < 2) {
      if (_result != null) setState(() => _result = null);
      return;
    }
    final r = await _finder.find(q);
    if (r != null && mounted && _query.text == q) setState(() => _result = r);
  }

  void _open(FindHit hit) {
    final doc = _finder.docs[hit.doc], book = widget.book;
    FocusScope.of(context).unfocus();
    final node = book.findAny(doc.id);
    if (node != null &&
        (hit.where == FindWhere.beat || hit.where == FindWhere.synopsis)) {
      unawaited(
        showPlanSheet(
          context,
          library: widget.library,
          dir: widget.dir,
          node: node,
        ),
      );
      return;
    }
    final note = book.notes.where((n) => n.id == doc.id).firstOrNull;
    widget.onOpen(
      node != null
          ? (book.find(node.id) == null
                ? ReadingDoc.loose(node)
                : ReadingDoc.chapter(node))
          : note != null
          ? ReadingDoc.note(note)
          : ReadingDoc.fresh(doc.id, doc.title),
      at: hit.where == FindWhere.text ? hit.para : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final r = _result;
    return Column(
      children: [
        Expanded(
          child: r == null
              ? const SizedBox.shrink()
              : ListView.builder(
                  // O mais perto do dedo é o campo; a lista começa em cima.
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: r.hits.length + 1,
                  itemBuilder: (context, i) => i == 0
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              r.total > r.hits.length
                                  ? l10n.findMany(r.hits.length, r.total)
                                  : l10n.findCount(r.total),
                            ),
                          ),
                        )
                      : _hit(context, l10n, r.hits[i - 1]),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            key: const Key('buscar'),
            controller: _query,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: (_) => unawaited(_find()),
            decoration: InputDecoration(
              hintText: l10n.findHint,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: ValueListenableBuilder(
                valueListenable: _query,
                builder: (context, v, _) => v.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        tooltip: l10n.findClear,
                        onPressed: () {
                          _query.clear();
                          unawaited(_find());
                        },
                        icon: const Icon(Icons.close),
                      ),
              ),
              filled: true,
              border: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(28)),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _hit(BuildContext context, AppLocalizations l10n, FindHit h) {
    final theme = Theme.of(context), doc = _finder.docs[h.doc];
    final where = switch (h.where) {
      FindWhere.title => l10n.findInTitle,
      FindWhere.synopsis => l10n.synopsis,
      FindWhere.beat => l10n.ideaBeat,
      FindWhere.text => null,
    };
    return ListTile(
      onTap: () => _open(h),
      title: Text(where == null ? doc.title : '${doc.title} · $where'),
      subtitle: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: h.text.substring(0, h.start)),
            TextSpan(
              text: h.text.substring(h.start, h.end),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
                backgroundColor: theme.colorScheme.secondaryContainer,
              ),
            ),
            TextSpan(text: h.text.substring(h.end)),
          ],
        ),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// A busca por cima da leitura.
class SearchPage extends StatelessWidget {
  const SearchPage({
    super.key,
    required this.library,
    required this.dir,
    required this.book,
    required this.onOpen,
  });
  final Library library;
  final String dir;
  final Book book;
  final void Function(ReadingDoc doc, {int? at}) onOpen;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(AppLocalizations.of(context).find)),
    body: SafeArea(
      top: false,
      child: SearchView(library: library, dir: dir, book: book, onOpen: onOpen),
    ),
  );
}
