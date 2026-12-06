// O seletor de emojis (Inserir › Emoji…), no jeito do Emoji Mart: a busca, a
// barra de categorias, a grade com todos os emojis (uma lista só, que rola, e
// a categoria leva a ela), o tom de pele, os usados por último e, embaixo, o
// nome do que está sob o mouse ou o foco.
//
// O arquivo dos emojis é lido ao abrir e solto ao fechar (o app não guarda a
// lista). A grade é preguiçosa: só os visíveis são construídos.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../../l10n/gen/app_localizations.dart';
import '../../settings/settings.dart';
import '../atoms/w_button.dart';
import '../atoms/w_label.dart';
import '../atoms/w_text_field.dart';
import '../molecules/w_dialog.dart';
import '../tokens/tokens.dart';
import 'emoji_data.dart';
import 'special_characters.dart' show foldAccents;

/// O emoji escolhido (já no tom de pele); null se desistiu. Os usados por
/// último e o tom ficam nas preferências.
Future<String?> showEmojiPicker(BuildContext context, Settings settings) async {
  final chosen = await showWDialog<String>(
    context,
    builder: (_) => _EmojiDialog(settings),
  );
  if (chosen != null) settings.addEmojiRecent(chosen);
  return chosen;
}

const _cell = 38.0;
const _header = 28.0;
const _width = 560.0;

class _EmojiDialog extends StatefulWidget {
  const _EmojiDialog(this.settings);
  final Settings settings;

  @override
  State<_EmojiDialog> createState() => _EmojiDialogState();
}

class _EmojiDialogState extends State<_EmojiDialog> {
  final _query = TextEditingController();
  final _scroll = ScrollController();
  List<EmojiGroup> _groups = const [];
  bool _loaded = false;

  /// O que está sob o mouse ou o foco, para o rodapé.
  Emoji? _hover;

  /// A categoria à vista (a da barra).
  int _current = 0;

  @override
  void initState() {
    super.initState();
    rootBundle.loadString('assets/emoji/emoji.tsv').then((tsv) {
      if (mounted) {
        setState(() {
          _groups = parseEmoji(tsv);
          _loaded = true;
        });
      }
    });
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  int _tone() => widget.settings.emojiTone;

  /// Os usados por último, achados na lista (o que sumiu da lista sai).
  EmojiGroup _recents() {
    final byChar = {
      for (final g in _groups)
        for (final e in g.items) e.char: e,
    };
    final out = <Emoji>[];
    for (final r in widget.settings.emojiRecents) {
      // Um recente pode vir com tom: acha o emoji pelo base ou pela variante.
      final e =
          byChar[r] ??
          _groups
              .expand((g) => g.items)
              .where((e) => e.light != null)
              .firstWhere(
                (e) => List.generate(5, (i) => e.withTone(i + 1)).contains(r),
                orElse: () => const Emoji('', '', ''),
              );
      if (e.char.isNotEmpty) out.add(e);
    }
    return EmojiGroup('', out);
  }

  List<EmojiGroup> _sections() {
    final recents = _recents();
    return [if (recents.items.isNotEmpty) recents, ..._groups];
  }

  int _columns() => math.max(1, ((_width - 24) / _cell).floor());

  /// O deslocamento de cada seção na lista (o cabeçalho e as linhas).
  List<double> _offsets(List<EmojiGroup> sections) {
    final cols = _columns();
    var y = 0.0;
    final out = <double>[];
    for (final s in sections) {
      out.add(y);
      y += _header + (s.items.length / cols).ceil() * _cell;
    }
    return out;
  }

  void _onScroll() {
    if (_query.text.isNotEmpty || !_scroll.hasClients) return;
    final offsets = _offsets(_sections());
    var i = 0;
    for (var k = 0; k < offsets.length; k++) {
      if (offsets[k] <= _scroll.offset + 8) i = k;
    }
    if (i != _current) setState(() => _current = i);
  }

  void _goTo(int index) {
    _query.clear();
    final offsets = _offsets(_sections());
    setState(() => _current = index);
    // A busca some e a lista volta: o salto vem depois do quadro.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(offsets[index]);
    });
  }

  List<Emoji> _found(bool pt) {
    final q = foldAccents(_query.text.trim());
    return [
      for (final g in _groups)
        for (final e in g.items)
          if (foldAccents(e.pt).contains(q) || foldAccents(e.en).contains(q)) e,
    ];
  }

  void _pick(Emoji e) => Navigator.pop(context, e.withTone(_tone()));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = QuillTokens.of(context);
    final pt = l10n.localeName.startsWith('pt');
    final sections = _sections();
    final searching = _query.text.trim().isNotEmpty;
    final found = searching ? _found(pt) : const <Emoji>[];
    return WDialog(
      title: l10n.emojiTitle,
      content: SizedBox(
        width: _width,
        height: 440,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WTextField(
              label: l10n.emojiSearch,
              hint: l10n.emojiSearch,
              controller: _query,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) {
                if (found.isNotEmpty) _pick(found.first);
              },
            ),
            SizedBox(height: t.space.sm),
            Row(
              children: [
                for (final (i, s) in sections.indexed)
                  Padding(
                    padding: EdgeInsets.only(right: t.space.xs),
                    child: WControlSurface(
                      icon: emojiGroupIcon(s.id),
                      tooltip: emojiGroupName(l10n, s.id),
                      selected: !searching && _current == i,
                      onPressed: () => _goTo(i),
                      semantics: (child) => Semantics(
                        button: true,
                        selected: !searching && _current == i,
                        label: emojiGroupName(l10n, s.id),
                        excludeSemantics: true,
                        child: child,
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: t.space.sm),
            Expanded(
              child: !_loaded
                  ? const SizedBox.shrink()
                  : searching && found.isEmpty
                  ? Center(
                      child: WLabel(l10n.emojiEmpty, tone: WLabelTone.muted),
                    )
                  : _grid(
                      l10n,
                      t,
                      pt,
                      searching ? [EmojiGroup('?', found)] : sections,
                      searching,
                    ),
            ),
            SizedBox(height: t.space.sm),
            _footer(l10n, t, pt),
          ],
        ),
      ),
      actions: [WDialogAction(l10n.dialogCancel, () => Navigator.pop(context))],
    );
  }

  Widget _grid(
    AppLocalizations l10n,
    QuillTokens t,
    bool pt,
    List<EmojiGroup> sections,
    bool searching,
  ) {
    final cols = _columns();
    return CustomScrollView(
      controller: _scroll,
      slivers: [
        for (final s in sections) ...[
          SliverToBoxAdapter(
            child: SizedBox(
              height: _header,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: EdgeInsets.only(bottom: t.space.xs),
                  child: Semantics(
                    header: true,
                    child: WLabel(
                      searching
                          ? l10n.emojiGroupResults
                          : emojiGroupName(l10n, s.id),
                      role: WLabelRole.group,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              mainAxisExtent: _cell,
            ),
            itemCount: s.items.length,
            itemBuilder: (context, i) => _EmojiCell(
              emoji: s.items[i],
              tone: _tone(),
              name: s.items[i].name(pt),
              label: l10n.emojiInsert(s.items[i].name(pt)),
              onHover: (e) => setState(() => _hover = e),
              onPressed: _pick,
            ),
          ),
        ],
      ],
    );
  }

  /// O rodapé: o nome do emoji sob o mouse e os seis tons de pele.
  Widget _footer(AppLocalizations l10n, QuillTokens t, bool pt) {
    final hover = _hover;
    return SizedBox(
      height: _cell,
      child: Row(
        children: [
          Expanded(
            child: hover == null
                ? const SizedBox.shrink()
                : Row(
                    children: [
                      Text(
                        hover.withTone(_tone()),
                        style: t.font.glyph.copyWith(fontFamily: emojiFont),
                      ),
                      SizedBox(width: t.space.sm),
                      Expanded(child: WLabel(hover.name(pt), maxLines: 1)),
                    ],
                  ),
          ),
          Semantics(
            container: true,
            label: l10n.emojiGroupSkin,
            child: Row(
              children: [
                for (var tone = 0; tone <= 5; tone++)
                  Padding(
                    padding: EdgeInsets.only(left: t.space.xs),
                    child: WControlSurface(
                      width: _cell - 6,
                      height: _cell - 6,
                      tooltip: l10n.emojiGroupSkin,
                      selected: _tone() == tone,
                      onPressed: () {
                        widget.settings.emojiTone = tone;
                        setState(() {});
                      },
                      semantics: (child) => Semantics(
                        button: true,
                        selected: _tone() == tone,
                        label: '${l10n.emojiGroupSkin} $tone',
                        excludeSemantics: true,
                        child: child,
                      ),
                      child: Center(
                        child: Text(
                          const Emoji('👋', '', '', '👋🏻').withTone(tone),
                          style: t.font.glyph.copyWith(fontFamily: emojiFont),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Uma célula da grade. Passar o mouse ou o foco põe o nome no rodapé.
class _EmojiCell extends StatelessWidget {
  const _EmojiCell({
    required this.emoji,
    required this.tone,
    required this.name,
    required this.label,
    required this.onHover,
    required this.onPressed,
  });

  final Emoji emoji;
  final int tone;
  final String name, label;
  final ValueChanged<Emoji> onHover;
  final ValueChanged<Emoji> onPressed;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    return Center(
      child: MouseRegion(
        onEnter: (_) => onHover(emoji),
        child: Focus(
          onFocusChange: (f) {
            if (f) onHover(emoji);
          },
          canRequestFocus: false,
          child: WControlSurface(
            width: _cell - 4,
            height: _cell - 4,
            flat: true,
            tooltip: name,
            selected: false,
            onPressed: () => onPressed(emoji),
            semantics: (child) => Semantics(
              button: true,
              label: label,
              excludeSemantics: true,
              child: child,
            ),
            child: Center(
              child: Text(
                emoji.withTone(tone),
                style: t.font.glyph.copyWith(fontFamily: emojiFont),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
