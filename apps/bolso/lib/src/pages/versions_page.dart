// As versões de um texto (D-142, D-149), numa tela só: em cima, a lista que o
// computador guarda; embaixo, o que muda na escolhida, e o pedido de volta. Quem
// troca o texto é o computador.
import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_sync/client.dart' show SyncError, SyncException;
import 'package:psito_quill_sync/packet.dart' show DocVersion;

import '../../l10n/gen/app_localizations.dart';
import '../library.dart';
import '../theme.dart';
import '../version_diff.dart';
import 'computer_page.dart' show syncErrorText;
import 'when_text.dart';

class VersionsPage extends StatefulWidget {
  const VersionsPage({
    super.key,
    required this.library,
    required this.folder,
    required this.doc,
    required this.title,
    required this.now,
  });
  final Library library;
  final String folder, doc, title;

  /// O texto de agora.
  final List<Para> now;

  @override
  State<VersionsPage> createState() => _VersionsPageState();
}

class _VersionsPageState extends State<VersionsPage> {
  List<DocVersion>? _all;
  DocVersion? _chosen;
  SyncError? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final all = await widget.library.desk!.versions(
        widget.folder,
        widget.doc,
      );
      // A mais nova já vem aberta.
      if (mounted) {
        setState(() {
          _all = all;
          _chosen = all.firstOrNull;
        });
      }
    } on SyncException catch (e) {
      if (mounted) setState(() => _error = e.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final all = _all;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.versionsOf(widget.title))),
      body: SafeArea(
        child: _error != null
            ? _Problem(_error!, onRetry: _load)
            : all == null
            ? const Center(child: CircularProgressIndicator())
            : all.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(l10n.versionsNone, textAlign: TextAlign.center),
                ),
              )
            : Column(
                children: [
                  ConstrainedBox(
                    // Umas três linhas e meia: o resto rola.
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * 0.28,
                    ),
                    child: ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      itemCount: all.length,
                      itemBuilder: (context, i) => _row(l10n, all[i]),
                    ),
                  ),
                  const Divider(height: 1, indent: 24, endIndent: 24),
                  Expanded(
                    child: _VersionView(
                      key: ValueKey(_chosen!.file),
                      library: widget.library,
                      folder: widget.folder,
                      doc: widget.doc,
                      version: _chosen!,
                      now: widget.now,
                      // A leitura já mostra o texto trocado.
                      onRestored: () => Navigator.pop(context, true),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _row(AppLocalizations l10n, DocVersion v) {
    final colors = Theme.of(context).colorScheme;
    final on = v.file == _chosen?.file;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: on,
        child: Material(
          color: on ? floatingColor(colors) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _chosen = v),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 60),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      whenText(l10n, v.at),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                    Text(
                      [
                        if (v.name.isNotEmpty) v.name else l10n.versionAuto,
                        if (v.words > 0) l10n.words(v.words),
                      ].join(' · '),
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Problem extends StatelessWidget {
  const _Problem(this.error, {required this.onRetry});
  final SyncError error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            Text(
              error == SyncError.broken || error == SyncError.changed
                  ? l10n.versionGone
                  : syncErrorText(l10n, error),
              textAlign: TextAlign.center,
            ),
            FilledButton(onPressed: onRetry, child: Text(l10n.versionRetry)),
          ],
        ),
      ),
    );
  }
}

class _VersionView extends StatefulWidget {
  const _VersionView({
    super.key,
    required this.library,
    required this.folder,
    required this.doc,
    required this.version,
    required this.now,
    required this.onRestored,
  });
  final Library library;
  final String folder, doc;
  final DocVersion version;
  final List<Para> now;
  final VoidCallback onRestored;

  @override
  State<_VersionView> createState() => _VersionViewState();
}

/// Uma linha da comparação: um parágrafo, ou um trecho igual dobrado.
typedef _Row = ({DiffPara? para, int from, int count});

class _VersionViewState extends State<_VersionView> {
  List<DiffPara>? _paras;
  final _unfolded = <int>{};
  SyncError? _error;
  bool _working = false;

  /// Quantos iguais seguidos se dobram, fora os vizinhos do que mudou.
  static const _fold = 3;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final bytes = await widget.library.desk!.version(
        widget.folder,
        widget.doc,
        widget.version.file,
      );
      final now = widget.now;
      final paras = await _compare(now, bytes);
      if (!mounted) return;
      setState(() {
        _paras = paras;
        if (paras == null) _error = SyncError.broken;
      });
    } on SyncException catch (e) {
      if (mounted) setState(() => _error = e.error);
    }
  }

  /// Fora do estado: o que o isolate leva não pode trazer a tela junto.
  static Future<List<DiffPara>?> _compare(List<Para> now, Uint8List odt) =>
      Isolate.run(() {
        final old = readParagraphsOf(odt);
        return old == null ? null : diffVersion(now, old.paras);
      });

  List<_Row> _rows(List<DiffPara> all) {
    final out = <_Row>[];
    for (var i = 0; i < all.length;) {
      var k = i;
      while (k < all.length && isSame(all[k])) {
        k++;
      }
      // O parágrafo ao lado do que mudou fica, para dizer onde é.
      final from = i == 0 ? 0 : i + 1, to = k == all.length ? k : k - 1;
      if (to - from >= _fold && !_unfolded.contains(i)) {
        if (from > i) out.add((para: all[i], from: i, count: 0));
        out.add((para: null, from: i, count: to - from));
        if (to < k) out.add((para: all[to], from: to, count: 0));
      } else {
        for (var x = i; x < k; x++) {
          out.add((para: all[x], from: x, count: 0));
        }
      }
      if (k < all.length) out.add((para: all[k], from: k, count: 0));
      i = k + 1;
    }
    return out;
  }

  Future<void> _restore() async {
    final l10n = AppLocalizations.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.versionRestoreAsk),
        content: Text(l10n.versionRestoreHow),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.versionRestoreYes),
          ),
        ],
      ),
    );
    if (!(sure ?? false) || !mounted) return;
    setState(() => _working = true);
    final say = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    try {
      await widget.library.desk!.restore(
        widget.folder,
        widget.doc,
        widget.version.file,
      );
      say.showSnackBar(SnackBar(content: Text(l10n.versionRestored)));
      if (mounted) widget.onRestored();
    } on SyncException catch (e) {
      say.showSnackBar(
        SnackBar(
          content: Text(
            e.error == SyncError.busy
                ? l10n.versionBusy
                : syncErrorText(l10n, e.error),
          ),
        ),
      );
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context), paras = _paras;
    final same = paras != null && paras.every(isSame);
    final rows = paras == null ? const <_Row>[] : _rows(paras);
    if (_error != null) return _Problem(_error!, onRetry: _load);
    if (paras == null) return const Center(child: CircularProgressIndicator());
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(28, 16, 28, 16),
            itemCount: rows.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: same ? Text(l10n.versionSame) : _legend(context),
                );
              }
              final r = rows[i - 1];
              if (r.para == null) {
                return Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _unfolded.add(r.from)),
                    icon: const Icon(Icons.unfold_more),
                    label: Text(l10n.versionFolded(r.count)),
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text.rich(
                  TextSpan(
                    children: [
                      for (final p in r.para!)
                        TextSpan(
                          text: p.text,
                          style: _styleOf(theme.colorScheme, p.kind),
                        ),
                    ],
                  ),
                  style: readingStyle(
                    theme.colorScheme,
                    widget.library.textStep,
                  ),
                ),
              );
            },
          ),
        ),
        if (!same)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                if (_working) const LinearProgressIndicator(),
                FilledButton(
                  onPressed: _working ? null : _restore,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: Text(l10n.versionRestore),
                ),
                Text(
                  l10n.versionRestoreHow,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// Não só pela cor: o que sai é riscado, e o que volta é sublinhado.
  static TextStyle? _styleOf(ColorScheme colors, DiffKind kind) =>
      switch (kind) {
        DiffKind.same => null,
        DiffKind.now => TextStyle(
          color: colors.error,
          decoration: TextDecoration.lineThrough,
        ),
        DiffKind.version => TextStyle(
          color: colors.onSecondaryContainer,
          backgroundColor: colors.secondaryContainer,
          decoration: TextDecoration.underline,
        ),
      };

  Widget _legend(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: l10n.versionLegendBack,
            style: _styleOf(theme.colorScheme, DiffKind.version),
          ),
          const TextSpan(text: '   '),
          TextSpan(
            text: l10n.versionLegendGone,
            style: _styleOf(theme.colorScheme, DiffKind.now),
          ),
        ],
      ),
      style: theme.textTheme.bodyMedium,
    );
  }
}
