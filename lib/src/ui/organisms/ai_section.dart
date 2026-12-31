// As Preferências da integração com IA (D-155): o aviso, que nunca sai da
// tela, a chave, os livros liberados, como conectar e o que foi lido.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../ai/ai_broker.dart' show AiDeed, AiGrant;
import '../../ai/ai_service.dart';
import '../../document/review.dart' show aiProgramName;
import '../../sync/phone_service.dart' show sharedBookName;
import '../atoms/w_button.dart';
import '../atoms/w_checkbox.dart';
import '../atoms/w_label.dart';
import '../atoms/w_switch.dart';
import '../molecules/w_dialog.dart';
import '../tokens/tokens.dart';

/// O programa que a IA abre: vai no bundle, ao lado das bibliotecas.
String mcpExecutable() =>
    '${File(Platform.resolvedExecutable).parent.path}/lib/psito-quill-mcp';

/// O comando que põe o Quill no Claude Code, para o terminal.
String claudeCodeCommand(String program) =>
    "claude mcp add --scope user psito-quill -- '${program.replaceAll("'", r"'\''")}'";

/// O trecho que os programas com um arquivo de configuração usam.
String mcpConfig(String program) => const JsonEncoder.withIndent('  ').convert({
  'mcpServers': {
    'psito-quill': {'command': program, 'args': const <String>[]},
  },
});

class AiSection extends StatelessWidget {
  const AiSection({
    super.key,
    required this.service,
    this.openBookDir,
    this.onCopy,
  });

  final AiService service;
  final String? openBookDir;

  /// Escreve um texto na área de transferência.
  final ValueChanged<String>? onCopy;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Warning(),
          SizedBox(height: t.space.lg),
          _switch(
            context,
            l10n.aiSwitch,
            service.enabled,
            (v) => unawaited(_turn(context, v)),
          ),
          SizedBox(height: t.space.xs),
          WLabel(l10n.aiSwitchNote, role: WLabelRole.meta, maxLines: 4),
          if (service.state == AiState.failed) ...[
            SizedBox(height: t.space.sm),
            WLabel(l10n.aiFailed, tone: WLabelTone.danger, maxLines: 3),
          ],
          if (service.enabled) ...[
            SizedBox(height: t.space.lg),
            ..._books(context, l10n, t),
            SizedBox(height: t.space.lg),
            ..._connect(l10n, t),
            SizedBox(height: t.space.lg),
            ..._session(l10n, t),
          ],
        ],
      ),
    );
  }

  Future<void> _turn(BuildContext context, bool on) async {
    if (!on || service.understood) return service.setEnabled(on);
    final sure = await showWDialog<bool>(
      context,
      builder: (_) => const _TurnOnDialog(),
    );
    if (sure ?? false) await service.setEnabled(true, understood: true);
  }

  /// Deixar sugerir pergunta a cada vez: vale só até fechar o Quill.
  Future<void> _allow(BuildContext context, String dir, bool on) async {
    if (!on) return service.setCanSuggest(dir, false);
    final l10n = AppLocalizations.of(context);
    final sure = await showWDialog<bool>(
      context,
      builder: (context) => WDialog(
        title: l10n.aiSuggestTitle(sharedBookName(dir)),
        width: 480,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, line) in [
              l10n.aiSuggestBody,
              l10n.aiSuggestBook,
              l10n.aiSuggestBefore,
              l10n.aiSuggestPhone,
            ].indexed) ...[
              if (i > 0) SizedBox(height: QuillTokens.of(context).space.md),
              WLabel(line, maxLines: 6),
            ],
          ],
        ),
        actions: [
          WDialogAction(l10n.dialogCancel, () => Navigator.pop(context)),
          WDialogAction(
            l10n.aiSuggestAllow,
            () => Navigator.pop(context, true),
            kind: WDialogActionKind.primary,
          ),
        ],
      ),
    );
    if (sure ?? false) service.setCanSuggest(dir, true);
  }

  static Widget _switch(
    BuildContext context,
    String label,
    bool value,
    ValueChanged<bool> onChanged,
  ) => Row(
    children: [
      WSwitch(value: value, label: label, onChanged: onChanged),
      SizedBox(width: QuillTokens.of(context).space.md),
      Flexible(child: ExcludeSemantics(child: WLabel(label, maxLines: 2))),
    ],
  );

  List<Widget> _books(
    BuildContext context,
    AppLocalizations l10n,
    QuillTokens t,
  ) {
    // O livro aberto e os já liberados: tirar um não pede para abri-lo.
    final dirs = {?openBookDir, ...service.books};
    return [
      WLabel(l10n.aiBooks, tone: WLabelTone.muted),
      SizedBox(height: t.space.sm),
      if (dirs.isEmpty) WLabel(l10n.aiNoBooks),
      for (final d in dirs) ...[
        Padding(
          padding: EdgeInsets.only(bottom: t.space.xs),
          child: _switch(
            context,
            sharedBookName(d),
            service.canRead(d),
            (v) => service.setCanRead(d, v),
          ),
        ),
        // Cada uma pede a leitura, e é outra licença (D-157, D-165).
        if (service.canRead(d))
          for (final (grant, label, note) in [
            (
              AiGrant.suggest,
              l10n.aiSuggest(sharedBookName(d)),
              l10n.aiSuggestNote,
            ),
            (AiGrant.plan, l10n.aiPlan(sharedBookName(d)), l10n.aiPlanNote),
            (
              AiGrant.drafts,
              l10n.aiDrafts(sharedBookName(d)),
              l10n.aiDraftsNote,
            ),
          ])
            Padding(
              padding: EdgeInsets.only(left: t.space.xl, bottom: t.space.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _switch(
                    context,
                    label,
                    service.can(grant, d),
                    (v) => grant == AiGrant.suggest
                        ? unawaited(_allow(context, d, v))
                        : service.setCan(grant, d, v),
                  ),
                  WLabel(note, role: WLabelRole.meta, maxLines: 4),
                ],
              ),
            ),
      ],
      SizedBox(height: t.space.xs),
      WLabel(l10n.aiBooksNote, role: WLabelRole.meta, maxLines: 5),
    ];
  }

  List<Widget> _connect(AppLocalizations l10n, QuillTokens t) => [
    WLabel(l10n.aiConnect, tone: WLabelTone.muted),
    SizedBox(height: t.space.xs),
    WLabel(l10n.aiConnectNote, role: WLabelRole.meta, maxLines: 4),
    SizedBox(height: t.space.sm),
    Wrap(
      spacing: t.space.sm,
      runSpacing: t.space.xs,
      children: [
        for (final (label, text) in [
          (l10n.aiCopyCommand, claudeCodeCommand(mcpExecutable())),
          (l10n.aiCopyConfig, mcpConfig(mcpExecutable())),
        ])
          WTextButton(
            label: label,
            onPressed: onCopy == null ? null : () => onCopy!(text),
          ),
      ],
    ),
  ];

  List<Widget> _session(AppLocalizations l10n, QuillTokens t) {
    final time = DateFormat.Hm(l10n.localeName);
    return [
      WLabel(l10n.aiSession, tone: WLabelTone.muted),
      SizedBox(height: t.space.xs),
      WLabel(l10n.aiSessionNote, role: WLabelRole.meta, maxLines: 2),
      SizedBox(height: t.space.sm),
      if (service.events.isEmpty) WLabel(l10n.aiNothing),
      for (final e in service.events.take(20))
        Padding(
          padding: EdgeInsets.only(bottom: t.space.xs),
          child: WLabel('${time.format(e.at)}  ${_said(l10n, e)}', maxLines: 2),
        ),
    ];
  }

  static String _said(AppLocalizations l10n, AiEvent e) {
    final who = e.program.isEmpty ? l10n.aiUnknown : aiProgramName(e.program);
    return switch (e.deed) {
      AiDeed.list => l10n.aiDidList(who),
      AiDeed.chapter => l10n.aiDidChapter(who, e.where),
      AiDeed.search => l10n.aiDidSearch(who),
      AiDeed.selection => l10n.aiDidSelection(who, e.where),
      AiDeed.decisions => l10n.aiDidDecisions(who),
      AiDeed.suggest => l10n.aiDidSuggest(who, e.count, e.where),
      AiDeed.comment => l10n.aiDidComment(who, e.count, e.where),
      AiDeed.comments =>
        e.where.isEmpty
            ? l10n.aiDidCommentsAll(who)
            : l10n.aiDidComments(who, e.where),
      AiDeed.reply => l10n.aiDidReply(who, e.where),
      AiDeed.resolve => l10n.aiDidResolve(who, e.where),
      AiDeed.withdraw => l10n.aiDidWithdraw(who, e.count, e.where),
      AiDeed.structure => l10n.aiDidStructure(who),
      AiDeed.beats => l10n.aiDidBeats(who),
      AiDeed.notes =>
        e.where.isEmpty ? l10n.aiDidNotes(who) : l10n.aiDidNote(who, e.where),
      AiDeed.drafts =>
        e.where.isEmpty ? l10n.aiDidDrafts(who) : l10n.aiDidDraft(who, e.where),
      AiDeed.diagnosis => l10n.aiDidDiagnosis(who),
      AiDeed.versions => l10n.aiDidVersions(who, e.where),
      AiDeed.proposals => l10n.aiDidProposals(who),
      AiDeed.propose => l10n.aiDidPropose(who),
      AiDeed.unpropose => l10n.aiDidUnpropose(who),
    };
  }
}

/// O aviso: um quadro com as cores de atenção, com o ícone e o texto.
class _Warning extends StatelessWidget {
  const _Warning();

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context), c = t.colors;
    final l10n = AppLocalizations.of(context);
    final body = t.font.body.copyWith(color: c.onDangerContainer);
    return Semantics(
      container: true,
      child: Container(
        padding: EdgeInsets.all(t.space.lg),
        decoration: BoxDecoration(
          color: c.dangerContainer,
          border: Border.all(color: c.danger),
          borderRadius: BorderRadius.circular(t.radius.panel),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Symbols.warning_rounded, color: c.onDangerContainer),
            SizedBox(width: t.space.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.aiWarnTitle,
                    style: t.font.title.copyWith(color: c.onDangerContainer),
                  ),
                  SizedBox(height: t.space.sm),
                  Text(l10n.aiWarnBody, style: body),
                  for (final line in [
                    l10n.aiWarnWhere,
                    l10n.aiWarnGone,
                    l10n.aiWarnLocal,
                    l10n.aiWarnFiles,
                    l10n.aiWarnErrs,
                  ])
                    Padding(
                      padding: EdgeInsets.only(top: t.space.sm),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ExcludeSemantics(child: Text('•  ', style: body)),
                          Expanded(child: Text(line, style: body)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A primeira vez: sem marcar que entendeu, o botão não liga.
class _TurnOnDialog extends StatefulWidget {
  const _TurnOnDialog();
  @override
  State<_TurnOnDialog> createState() => _TurnOnDialogState();
}

class _TurnOnDialogState extends State<_TurnOnDialog> {
  bool _understood = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), t = QuillTokens.of(context);
    return WDialog(
      title: l10n.aiTurnOnTitle,
      width: 480,
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Warning(),
            SizedBox(height: t.space.lg),
            WCheckbox(
              value: _understood,
              label: l10n.aiUnderstood,
              maxLines: 2,
              onChanged: (v) => setState(() => _understood = v),
            ),
          ],
        ),
      ),
      actions: [
        WDialogAction(l10n.dialogCancel, () => Navigator.pop(context)),
        WDialogAction(
          l10n.aiTurnOn,
          _understood ? () => Navigator.pop(context, true) : null,
          kind: WDialogActionKind.primary,
        ),
      ],
    );
  }
}
