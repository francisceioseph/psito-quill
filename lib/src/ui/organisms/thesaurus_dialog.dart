// "Sinônimos…" (Fase 5, D-124): os sentidos da palavra em grupos, um campo
// para procurar outra, e "Trocar". A troca é da pessoa: escolher só marca.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../document/thesaurus.dart';
import '../atoms/w_button.dart';
import '../atoms/w_chip.dart';
import '../atoms/w_label.dart';
import '../atoms/w_text_field.dart';
import '../molecules/w_dialog.dart';
import '../tokens/tokens.dart';

/// Quem responde os sinônimos de uma palavra.
typedef SynonymLookup = Future<ThesaurusAnswer> Function(String word);

/// O sinônimo escolhido, ou null. [word] vazia: a pessoa escreve a palavra, e
/// não há o que trocar.
Future<String?> showThesaurusDialog(
  BuildContext context, {
  required String word,
  required SynonymLookup lookup,
}) => showWDialog<String>(
  context,
  builder: (_) => _ThesaurusDialog(word: word, lookup: lookup),
);

class _ThesaurusDialog extends StatefulWidget {
  const _ThesaurusDialog({required this.word, required this.lookup});

  final String word;
  final SynonymLookup lookup;

  @override
  State<_ThesaurusDialog> createState() => _ThesaurusDialogState();
}

class _ThesaurusDialogState extends State<_ThesaurusDialog> {
  late final _query = TextEditingController(text: widget.word);
  String _asked = '';
  ThesaurusAnswer? _answer;
  String? _chosen;

  @override
  void initState() {
    super.initState();
    if (widget.word.isNotEmpty) unawaited(_search());
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final word = _query.text.trim();
    if (word.isEmpty) return;
    setState(() {
      _asked = word;
      _answer = null;
      _chosen = null;
    });
    final answer = await widget.lookup(word);
    // A última pergunta vale.
    if (!mounted || word != _asked) return;
    setState(() => _answer = answer);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final chosen = _chosen;
    return WDialog(
      title: l10n.thesaurusTitle,
      width: 460,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: WTextField(
                  label: l10n.thesaurusField,
                  controller: _query,
                  autofocus: true,
                  onSubmitted: (_) => unawaited(_search()),
                ),
              ),
              SizedBox(width: t.space.sm),
              WTextButton(
                label: l10n.thesaurusSearch,
                onPressed: () => unawaited(_search()),
              ),
            ],
          ),
          SizedBox(height: t.space.md),
          SizedBox(height: 300, child: _body(l10n, t)),
        ],
      ),
      actions: [
        WDialogAction(l10n.dialogCancel, () => Navigator.of(context).pop()),
        WDialogAction(
          l10n.thesaurusReplace,
          chosen == null || widget.word.isEmpty
              ? null
              : () => Navigator.of(context).pop(chosen),
          kind: WDialogActionKind.primary,
        ),
      ],
    );
  }

  Widget _body(AppLocalizations l10n, QuillTokens t) => switch (_answer) {
    null => const SizedBox.shrink(),
    SynonymsNotFound() => _message(l10n.thesaurusNotFound(_asked)),
    ThesaurusMissing() => _message(l10n.thesaurusMissing),
    ThesaurusUnreadable() => _message(l10n.thesaurusUnreadable),
    SynonymsFound(:final form, :final senses) => ListView(
      children: [
        if (form.toLowerCase() != _asked.toLowerCase())
          Padding(
            padding: EdgeInsets.only(bottom: t.space.md),
            child: _message(l10n.thesaurusOtherForm(_asked, form)),
          ),
        for (final s in senses) ...[
          WLabel(s.title, role: WLabelRole.group),
          SizedBox(height: t.space.xs),
          Wrap(
            spacing: t.space.xs,
            runSpacing: t.space.xs,
            children: [
              for (final w in s.words)
                WChip(
                  label: w,
                  selected: w == _chosen,
                  onPressed: () => setState(() => _chosen = w),
                ),
            ],
          ),
          SizedBox(height: t.space.md),
        ],
      ],
    ),
  };

  Widget _message(String text) => Semantics(
    liveRegion: true,
    child: WLabel(text, tone: WLabelTone.muted, maxLines: 5),
  );
}
