// Os emojis do Inserir: o `assets/emoji/emoji.tsv` (gerado por
// `tool/gen_emoji.py` do Unicode e do CLDR; local, sem rede). O arquivo só é
// lido enquanto o seletor está aberto: o app não guarda a lista.
import 'package:flutter/widgets.dart' show IconData;
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';

/// A fonte dos emojis: sem ela, o Flutter escolhe uma fonte de texto (a
/// DejaVu, a Noto Symbols) que desenha só alguns, em preto e branco.
const emojiFont = 'Noto Color Emoji';

class Emoji {
  const Emoji(this.char, this.pt, this.en, [this.light]);
  final String char, pt, en;

  /// A variante de pele clara, de onde sai o tom escolhido.
  final String? light;

  String name(bool portuguese) => portuguese ? pt : en;

  /// O emoji no [tone] (0: sem tom; 1 a 5: do claro ao escuro).
  String withTone(int tone) {
    final base = light;
    if (tone == 0 || base == null) return char;
    return base.replaceAll('\u{1F3FB}', String.fromCharCode(0x1F3FA + tone));
  }
}

class EmojiGroup {
  const EmojiGroup(this.id, this.items);
  final String id;
  final List<Emoji> items;
}

/// Lê o arquivo: linhas "@Grupo" e "emoji, pt, en e a variante", com tabs.
List<EmojiGroup> parseEmoji(String tsv) {
  final groups = <EmojiGroup>[];
  var items = <Emoji>[];
  for (final line in tsv.split('\n')) {
    if (line.isEmpty) continue;
    if (line.startsWith('@')) {
      items = <Emoji>[];
      groups.add(EmojiGroup(line.substring(1), items));
      continue;
    }
    final f = line.split('\t');
    if (f.length < 3 || groups.isEmpty) continue;
    items.add(Emoji(f[0], f[1], f[2], f.length > 3 ? f[3] : null));
  }
  return groups;
}

/// O ícone e o nome de cada grupo (os ids são os do Unicode).
IconData emojiGroupIcon(String id) => switch (id) {
  'Smileys & Emotion' => Symbols.mood_rounded,
  'People & Body' => Symbols.waving_hand_rounded,
  'Animals & Nature' => Symbols.pets_rounded,
  'Food & Drink' => Symbols.restaurant_rounded,
  'Travel & Places' => Symbols.flight_rounded,
  'Activities' => Symbols.sports_soccer_rounded,
  'Objects' => Symbols.lightbulb_rounded,
  'Symbols' => Symbols.emoji_symbols_rounded,
  'Flags' => Symbols.flag_rounded,
  _ => Symbols.schedule_rounded, // os usados por último
};

String emojiGroupName(AppLocalizations l10n, String id) => switch (id) {
  'Smileys & Emotion' => l10n.emojiGroupSmileys,
  'People & Body' => l10n.emojiGroupPeople,
  'Animals & Nature' => l10n.emojiGroupAnimals,
  'Food & Drink' => l10n.emojiGroupFood,
  'Travel & Places' => l10n.emojiGroupTravel,
  'Activities' => l10n.emojiGroupActivities,
  'Objects' => l10n.emojiGroupObjects,
  'Symbols' => l10n.emojiGroupSymbols,
  'Flags' => l10n.emojiGroupFlags,
  _ => l10n.emojiGroupRecent,
};
