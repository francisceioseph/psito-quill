// Os caracteres especiais (D-076): os do português e da tipografia.
// Os nomes ficam nos .arb (a busca procura neles).
import '../../../l10n/gen/app_localizations.dart';

/// Sem acento e sem maiúsculas, para "reticencias" achar "reticências".
String foldAccents(String s) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const to = 'aaaaaeeeeiiiiooooouuuuc';
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = from.indexOf(ch);
    b.write(i < 0 ? ch : to[i]);
  }
  return b.toString();
}

/// O caractere e o nome dele na língua da interface.
List<(String, String)> specialCharacters(AppLocalizations l10n) => [
  ('—', l10n.charEmDash),
  ('–', l10n.charEnDash),
  ('…', l10n.charEllipsis),
  ('“', l10n.charLeftDoubleQuote),
  ('”', l10n.charRightDoubleQuote),
  ('‘', l10n.charLeftSingleQuote),
  ('’', l10n.charRightSingleQuote),
  ('«', l10n.charLeftGuillemet),
  ('»', l10n.charRightGuillemet),
  ('\u{a0}', l10n.charNoBreakSpace),
  ('\u{202f}', l10n.charNarrowNoBreakSpace),
  ('\u{ad}', l10n.charSoftHyphen),
  ('\u{2011}', l10n.charNoBreakHyphen),
  ('⁂', l10n.charAsterism),
  ('❦', l10n.charFleuron),
  ('§', l10n.charSection),
  ('¶', l10n.charPilcrow),
  ('†', l10n.charDagger),
  ('‡', l10n.charDoubleDagger),
  ('•', l10n.charBullet),
  ('·', l10n.charMiddleDot),
  ('°', l10n.charDegree),
  ('ª', l10n.charOrdinalA),
  ('º', l10n.charOrdinalO),
  ('©', l10n.charCopyright),
  ('®', l10n.charRegistered),
  ('™', l10n.charTrademark),
  ('×', l10n.charTimes),
  ('÷', l10n.charDivide),
  ('±', l10n.charPlusMinus),
  ('≈', l10n.charApprox),
  ('≠', l10n.charNotEqual),
  ('≤', l10n.charLessEqual),
  ('≥', l10n.charGreaterEqual),
  ('½', l10n.charHalf),
  ('¼', l10n.charQuarter),
  ('¾', l10n.charThreeQuarters),
  ('€', l10n.charEuro),
  ('£', l10n.charPound),
  ('¥', l10n.charYen),
  ('→', l10n.charArrowRight),
  ('←', l10n.charArrowLeft),
  ('★', l10n.charStar),
  ('′', l10n.charPrime),
  ('″', l10n.charDoublePrime),
];
