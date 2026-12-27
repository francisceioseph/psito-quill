// Pede um título: o de um capítulo ou rascunho novo, ou outro para um que já há.
import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';

/// null: a pessoa desistiu.
Future<String?> askTitle(
  BuildContext context, {
  required String heading,
  required String action,
  String title = '',
}) => showDialog<String>(
  context: context,
  builder: (_) => _TitleDialog(heading, action, title),
);

class _TitleDialog extends StatefulWidget {
  const _TitleDialog(this.heading, this.action, this.title);
  final String heading, action, title;
  @override
  State<_TitleDialog> createState() => _TitleDialogState();
}

class _TitleDialogState extends State<_TitleDialog> {
  late final _title = TextEditingController(text: widget.title)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.title.length,
    );

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _done() {
    final t = _title.text.trim();
    if (t.isNotEmpty) Navigator.pop(context, t);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.heading),
      content: TextField(
        controller: _title,
        autofocus: true,
        maxLength: 80,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: l10n.draftTitle),
        onSubmitted: (_) => _done(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _done, child: Text(widget.action)),
      ],
    );
  }
}
