// Os nomes que o autor lê para as cores do documento, e as listas prontas de
// cores. A cor é do documento (RGB do motor), não do tema.
import '../../l10n/gen/app_localizations.dart';
import '../document/doc_colors.dart';

String colorName(AppLocalizations l10n, DocColorName n) => switch (n) {
  DocColorName.black => l10n.colorBlack,
  DocColorName.gray => l10n.colorGray,
  DocColorName.red => l10n.colorRed,
  DocColorName.orange => l10n.colorOrange,
  DocColorName.yellow => l10n.colorYellow,
  DocColorName.green => l10n.colorGreen,
  DocColorName.blue => l10n.colorBlue,
  DocColorName.purple => l10n.colorPurple,
};

/// As cores da página: claras, para o texto continuar legível.
List<(String, int)> pageColorChoices(AppLocalizations l10n) => [
  for (final (i, name) in [
    l10n.pageColorCream,
    l10n.pageColorGray,
    l10n.pageColorBlue,
    l10n.pageColorGreen,
    l10n.pageColorYellow,
  ].indexed)
    (name, pageColorValues[i]),
];
