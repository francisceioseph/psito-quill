// As preferências, nos bastidores do Arquivo (D-064, D-067): Geral,
// Aparência, Acessibilidade, Privacidade, Acesso rápido e Atalhos (D-093:
// escolher os do acesso rápido e o atalho de cada comando). Só a seção aberta
// é construída.
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../ai/ai_service.dart';
import '../../commands/command_registry.dart';
import '../../diagnostics/diagnostic_log.dart';
import '../../files/file_dialogs.dart';
import '../../files/open_folder.dart';
import '../../plugins/plugin_manager.dart';
import '../../settings/settings.dart';
import '../../sync/phone_service.dart';
import '../atoms/w_button.dart';
import '../atoms/w_dropdown.dart';
import '../atoms/w_label.dart';
import '../atoms/w_segmented.dart';
import '../atoms/w_switch.dart';
import '../atoms/w_text_field.dart';
import '../theme_labels.dart';
import '../tokens/themes/families.dart';
import '../tokens/tokens.dart';
import 'ai_section.dart';
import 'plugins_view.dart';
import 'phone_section.dart';
import 'shortcut_dialog.dart';

enum PreferencesSection {
  general,
  appearance,
  accessibility,
  privacy,
  phone,
  ai,
  quickAccess,
  shortcuts,
  plugins,
}

class PreferencesView extends StatefulWidget {
  const PreferencesView({
    super.key,
    required this.settings,
    this.commands,
    this.plugins,
    this.dialogs,
    this.phone,
    this.ai,
    this.openBookDir,
    this.onCopy,
    this.initial = PreferencesSection.general,
  });

  final Settings settings;

  /// Os comandos, para o acesso rápido e os atalhos; sem eles, só o jogo.
  final CommandRegistry? commands;

  /// Os plugins e a janela de escolher a pasta; sem eles, a seção não aparece.
  final PluginManager? plugins;
  final FileDialogs? dialogs;

  /// O acerto com o telefone (D-129); null: a seção não aparece.
  final PhoneService? phone;

  /// A integração com IA (D-155); null: a seção não aparece.
  final AiService? ai;
  final String? openBookDir;
  final ValueChanged<String>? onCopy;
  final PreferencesSection initial;

  @override
  State<PreferencesView> createState() => _PreferencesViewState();
}

class _PreferencesViewState extends State<PreferencesView> {
  late PreferencesSection _section = widget.initial;
  late final _author = TextEditingController(text: widget.settings.authorName);
  late final _systemName = systemUserName();
  final _filter = TextEditingController();

  @override
  void dispose() {
    _author.dispose();
    _filter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final s = widget.settings;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WSegmented<PreferencesSection>(
            label: l10n.preferencesTitle,
            // Com nove abas, partes iguais cortariam "Atalhos de teclado".
            byLabel: true,
            segments: [
              WSegment(PreferencesSection.general, l10n.prefGeneral),
              WSegment(PreferencesSection.appearance, l10n.prefAppearance),
              WSegment(
                PreferencesSection.accessibility,
                l10n.prefAccessibility,
              ),
              WSegment(PreferencesSection.privacy, l10n.prefPrivacy),
              if (widget.phone != null)
                WSegment(PreferencesSection.phone, l10n.prefPhone),
              if (widget.ai != null)
                WSegment(PreferencesSection.ai, l10n.prefAi),
              if (widget.commands != null)
                WSegment(PreferencesSection.quickAccess, l10n.prefQuickAccess),
              WSegment(PreferencesSection.shortcuts, l10n.prefShortcuts),
              if (widget.plugins != null)
                WSegment(PreferencesSection.plugins, l10n.menuPlugins),
            ],
            selected: _section,
            onChanged: (v) => setState(() => _section = v),
          ),
          SizedBox(height: t.space.lg),
          ...switch (_section) {
            PreferencesSection.general => _general(l10n, s),
            PreferencesSection.appearance => _appearance(l10n, s),
            PreferencesSection.accessibility => _accessibility(l10n, s),
            PreferencesSection.privacy => _privacy(l10n, s),
            PreferencesSection.phone => [
              if (widget.phone case final p?)
                PhoneSection(
                  service: p,
                  openBookDir: widget.openBookDir,
                  onCopy: widget.onCopy,
                ),
            ],
            PreferencesSection.ai => [
              if (widget.ai case final ai?)
                AiSection(
                  service: ai,
                  openBookDir: widget.openBookDir,
                  onCopy: widget.onCopy,
                ),
            ],
            PreferencesSection.quickAccess => _quickAccess(l10n, s),
            PreferencesSection.shortcuts => _shortcuts(l10n, s),
            PreferencesSection.plugins => [
              PluginsView(plugins: widget.plugins!, dialogs: widget.dialogs!),
            ],
          },
        ],
      ),
    );
  }

  List<Widget> _general(AppLocalizations l10n, Settings s) => [
    _Row(
      label: l10n.prefStart,
      child: _choices(
        l10n.prefStart,
        [(true, l10n.prefStartScreen), (false, l10n.prefStartBlank)],
        s.startScreen,
        (v) => s.startScreen = v,
      ),
    ),
    _Row(
      label: l10n.prefZoomOnOpen,
      child: _choices(
        l10n.prefZoomOnOpen,
        [
          ('100', l10n.zoomPercent(100)),
          ('largura', l10n.commandFitWidth),
          ('pagina', l10n.commandFitPage),
        ],
        s.zoomOnOpen,
        (v) => s.zoomOnOpen = v,
      ),
    ),
    _Row(
      label: l10n.prefAuthorName,
      note: l10n.prefAuthorNameNote(_systemName),
      child: WTextField(
        label: l10n.prefAuthorName,
        hint: _systemName,
        controller: _author,
        width: 320,
        onChanged: (v) => s.authorName = v,
      ),
    ),
    _switch(
      l10n.prefAutosave,
      s.autosave,
      (v) => s.autosave = v,
      note: l10n.prefAutosaveNote,
    ),
    _switch(
      l10n.prefAutoSnapshots,
      s.autoSnapshots,
      (v) => s.autoSnapshots = v,
      note: l10n.prefAutoSnapshotsNote,
    ),
    // A ortografia (D-093): vai no perfil do motor, que só lê ao ligar.
    _switch(
      l10n.prefSpellIgnoreUpper,
      s.spellIgnoreUpper,
      (v) => s.spellIgnoreUpper = v,
    ),
    _switch(
      l10n.prefSpellIgnoreDigits,
      s.spellIgnoreDigits,
      (v) => s.spellIgnoreDigits = v,
      note: l10n.prefSpellRulesNote,
    ),
    // O colar (M3, D-101): o padrão mantém a formatação.
    _switch(
      l10n.prefPasteKeepsFormat,
      s.pasteKeepsFormat,
      (v) => s.pasteKeepsFormat = v,
      note: l10n.prefPasteKeepsFormatNote,
    ),
    // O Tab que recua (M5, D-102).
    _switch(
      l10n.prefTabIndents,
      s.tabIndents,
      (v) => s.tabIndents = v,
      note: l10n.prefTabIndentsNote,
    ),
    // Os sons da máquina de escrever (D-095).
    _switch(
      l10n.prefTypewriterSound,
      s.typewriterSound,
      (v) => s.typewriterSound = v,
      note: l10n.prefTypewriterSoundNote,
    ),
    if (s.typewriterSound)
      _Row(
        label: l10n.prefTypewriterVolume,
        child: _choices(
          l10n.prefTypewriterVolume,
          [
            (0.3, l10n.prefVolumeLow),
            (0.6, l10n.prefVolumeMedium),
            (1.0, l10n.prefVolumeHigh),
          ],
          s.typewriterVolume,
          (v) => s.typewriterVolume = v,
        ),
      ),
  ];

  List<Widget> _appearance(AppLocalizations l10n, Settings s) => [
    _Row(
      label: l10n.prefTheme,
      child: Wrap(
        spacing: QuillTokens.of(context).space.sm,
        runSpacing: QuillTokens.of(context).space.sm,
        children: [
          for (final (id, label) in themeFamilyChoices(l10n))
            WTextButton(
              label: label,
              selected: s.themeFamily == id,
              onPressed: () => s.themeFamily = id,
            ),
        ],
      ),
    ),
    _Row(
      label: l10n.themeMode,
      child: WSegmented<QuillThemeMode>(
        label: l10n.themeMode,
        segments: [
          for (final (mode, label) in themeModeChoices(l10n))
            WSegment(mode, label),
        ],
        selected: s.themeMode,
        onChanged: (m) => s.themeMode = m,
      ),
    ),
  ];

  List<Widget> _accessibility(AppLocalizations l10n, Settings s) => [
    _Row(
      label: l10n.prefUiScale,
      note: l10n.prefUiScaleNote,
      child: WDropdown<double>(
        label: l10n.prefUiScale,
        text: l10n.zoomPercent((s.uiScale * 100).round()),
        items: [
          for (final v in uiScaleSteps)
            WDropdownItem(v, l10n.zoomPercent((v * 100).round())),
        ],
        onSelected: (v) => s.uiScale = v,
      ),
    ),
    _switch(l10n.prefComfortable, s.comfortable, (v) => s.comfortable = v),
    _Row(
      label: l10n.prefCaretWidth,
      child: _choices(
        l10n.prefCaretWidth,
        [
          for (final v in const [1, 2, 3]) (v, l10n.prefCaretPx(v)),
        ],
        s.caretWidth,
        (v) => s.caretWidth = v,
      ),
    ),
    _switch(l10n.prefCaretBlink, s.caretBlink, (v) => s.caretBlink = v),
    _switch(
      l10n.prefReduceMotion,
      s.reduceMotion,
      (v) => s.reduceMotion = v,
      note: l10n.prefReduceMotionNote,
    ),
    _Row(
      label: l10n.prefSpellColor,
      note: l10n.prefSpellColorNote,
      child: _choices(
        l10n.prefSpellColor,
        [
          ('vermelho', l10n.colorRed),
          ('azul', l10n.colorBlue),
          ('laranja', l10n.colorOrange),
        ],
        s.spellColor,
        (v) => s.spellColor = v,
      ),
    ),
    _switch(
      l10n.prefScreenReaderDoc,
      s.screenReaderDoc,
      (v) => s.screenReaderDoc = v,
      note: l10n.prefScreenReaderDocNote,
    ),
  ];

  List<Widget> _privacy(AppLocalizations l10n, Settings s) => [
    _switch(l10n.prefKeepRecents, s.keepRecents, (v) => s.keepRecents = v),
    _switch(l10n.prefDiagnostics, s.diagnosticLog, (v) {
      _marked = false;
      s.diagnosticLog = v;
    }, note: l10n.prefDiagnosticsNote),
    ..._diagnosticActions(l10n),
    WLabel(l10n.prefPrivacyNote, tone: WLabelTone.muted, maxLines: 3),
  ];

  /// Guardar a sessão de agora mesmo sem um erro, abrir a pasta e apagar.
  bool _marked = false;
  List<Widget> _diagnosticActions(AppLocalizations l10n) {
    final log = diagnostics;
    final dir = log?.dir ?? diagnosticsDir();
    final kept = DiagnosticLog.hasKept(dir);
    if (log == null && !kept) return const [];
    final t = QuillTokens.of(context);
    return [
      Wrap(
        spacing: t.space.sm,
        runSpacing: t.space.sm,
        children: [
          if (log != null)
            WTextButton(
              label: _marked
                  ? l10n.prefDiagnosticsMarked
                  : l10n.prefDiagnosticsMark,
              onPressed: _marked
                  ? null
                  : () => setState(() {
                      log.event(DiagEvent.marked);
                      _marked = true;
                    }),
            ),
          WTextButton(
            label: l10n.prefDiagnosticsFolder,
            onPressed: () => openFolder(dir.path),
          ),
          if (kept)
            WTextButton(
              label: l10n.prefDiagnosticsDelete,
              onPressed: () => setState(() => DiagnosticLog.deleteKept(dir)),
            ),
        ],
      ),
      SizedBox(height: t.space.lg),
    ];
  }

  /// Os comandos que dá para pôr no acesso rápido e nos atalhos, pelo nome.
  List<Command> _sorted(CommandRegistry commands) =>
      [...commands.all]..sort((a, b) => a.label.compareTo(b.label));

  List<Widget> _quickAccess(AppLocalizations l10n, Settings s) {
    final commands = widget.commands!;
    final t = QuillTokens.of(context);
    final list = [
      for (final id in s.quickAccess)
        if (commands[id] != null) id,
    ];
    void save(List<String> v) => s.quickAccess = v;
    return [
      WLabel(l10n.prefQuickAccessNote, role: WLabelRole.meta, maxLines: 3),
      SizedBox(height: t.space.md),
      for (final (i, id) in list.indexed)
        Padding(
          padding: EdgeInsets.only(bottom: t.space.xs),
          child: Row(
            children: [
              Icon(
                commands[id]!.icon,
                size: t.density.icon,
                color: t.colors.onSurfaceVariant,
              ),
              SizedBox(width: t.space.sm),
              Expanded(child: WLabel(commands[id]!.label, maxLines: 1)),
              WButton(
                icon: Symbols.arrow_upward_rounded,
                label: l10n.prefQuickAccessUp(commands[id]!.label),
                onPressed: i == 0
                    ? null
                    : () => save(
                        [...list]
                          ..removeAt(i)
                          ..insert(i - 1, id),
                      ),
              ),
              WButton(
                icon: Symbols.arrow_downward_rounded,
                label: l10n.prefQuickAccessDown(commands[id]!.label),
                onPressed: i == list.length - 1
                    ? null
                    : () => save(
                        [...list]
                          ..removeAt(i)
                          ..insert(i + 1, id),
                      ),
              ),
              WButton(
                icon: Symbols.close_rounded,
                label: l10n.prefQuickAccessRemove(commands[id]!.label),
                onPressed: () => save([...list]..removeAt(i)),
              ),
            ],
          ),
        ),
      SizedBox(height: t.space.md),
      Row(
        children: [
          // 320 é o máximo: com a interface ampliada, o menu encolhe e o
          // botão continua na tela (B1, D-104).
          Flexible(
            child: WDropdown<String>(
              label: l10n.prefQuickAccessAdd,
              text: l10n.prefQuickAccessAdd,
              width: 320,
              items: [
                for (final c in _sorted(commands))
                  if (!list.contains(c.id)) WDropdownItem(c.id, c.label),
              ],
              onSelected: list.length >= 12
                  ? null
                  : (id) => save([...list, id]),
            ),
          ),
          SizedBox(width: t.space.sm),
          WTextButton(
            label: l10n.prefQuickAccessDefault,
            pill: false,
            onPressed: listEquals(list, Settings.defaultQuickAccess)
                ? null
                : () => save(Settings.defaultQuickAccess),
          ),
        ],
      ),
    ];
  }

  List<Widget> _shortcuts(AppLocalizations l10n, Settings s) {
    final commands = widget.commands;
    final t = QuillTokens.of(context);
    final q = _filter.text.trim().toLowerCase();
    final shown = commands == null
        ? const <Command>[]
        : [
            for (final c in _sorted(commands))
              if (q.isEmpty ||
                  c.label.toLowerCase().contains(q) ||
                  (commands.shortcutLabelOf(c.id) ?? '').toLowerCase().contains(
                    q,
                  ))
                c,
          ];
    Future<void> change(String id) async {
      final choice = await showShortcutDialog(
        context,
        commands: commands!,
        id: id,
      );
      if (choice == null || !mounted) return;
      s.customShortcuts = applyShortcutChoice(
        commands,
        s.customShortcuts,
        id,
        choice,
      );
    }

    return [
      _Row(
        label: l10n.prefShortcuts,
        child: _choices(
          l10n.prefShortcuts,
          [
            (ShortcutScheme.wordPt, l10n.schemeWordPt),
            (ShortcutScheme.wordEn, l10n.schemeWordEn),
          ],
          s.shortcuts,
          (v) => s.shortcuts = v,
        ),
      ),
      if (commands != null) ...[
        WLabel(l10n.prefShortcutsNote, role: WLabelRole.meta, maxLines: 3),
        SizedBox(height: t.space.sm),
        Row(
          children: [
            // 320 é o máximo: com a interface ampliada, o campo encolhe e o
            // botão continua na tela (B1, D-104).
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: WTextField(
                  label: l10n.prefShortcutsFilter,
                  controller: _filter,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ),
            SizedBox(width: t.space.sm),
            WTextButton(
              label: l10n.prefShortcutsResetAll,
              pill: false,
              onPressed: s.customShortcuts.isEmpty
                  ? null
                  : () => s.customShortcuts = const {},
            ),
          ],
        ),
        SizedBox(height: t.space.sm),
        for (final c in shown)
          MergeSemantics(
            child: Row(
              children: [
                Expanded(child: WLabel(c.label, maxLines: 1)),
                SizedBox(
                  width: 160,
                  child: WLabel(
                    commands.shortcutLabelOf(c.id) ?? '—',
                    tone: s.customShortcuts.containsKey(c.id)
                        ? WLabelTone.normal
                        : WLabelTone.muted,
                  ),
                ),
                WTextButton(
                  label: l10n.prefShortcutChange,
                  pill: false,
                  onPressed: () => change(c.id),
                ),
              ],
            ),
          ),
      ],
    ];
  }

  Widget _choices<T>(
    String label,
    List<(T, String)> options,
    T selected,
    ValueChanged<T> onChanged,
  ) => Wrap(
    spacing: QuillTokens.of(context).space.sm,
    runSpacing: QuillTokens.of(context).space.sm,
    children: [
      for (final (v, text) in options)
        Semantics(
          inMutuallyExclusiveGroup: true,
          child: WTextButton(
            label: text,
            selected: v == selected,
            onPressed: () => onChanged(v),
          ),
        ),
    ],
  );

  Widget _switch(
    String label,
    bool value,
    ValueChanged<bool> onChanged, {
    String? note,
  }) => _Row(
    label: label,
    note: note,
    inline: true,
    child: WSwitch(value: value, label: label, onChanged: onChanged),
  );
}

/// Uma preferência: o nome em cima (ou ao lado de um interruptor), o
/// controle e, se houver, uma nota.
class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.child,
    this.note,
    this.inline = false,
  });

  final String label;
  final Widget child;
  final String? note;
  final bool inline;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: t.space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (inline)
            Row(
              children: [
                child,
                SizedBox(width: t.space.md),
                Flexible(
                  child: ExcludeSemantics(child: WLabel(label, maxLines: 2)),
                ),
              ],
            )
          else ...[
            ExcludeSemantics(child: WLabel(label, tone: WLabelTone.muted)),
            SizedBox(height: t.space.sm),
            Semantics(label: label, container: true, child: child),
          ],
          if (note case final n?) ...[
            SizedBox(height: t.space.xs),
            WLabel(n, role: WLabelRole.meta, maxLines: 3),
          ],
        ],
      ),
    );
  }
}
