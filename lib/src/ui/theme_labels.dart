// As famílias e os modos na ordem das preferências e do menu Tema, com o nome.
import '../../l10n/gen/app_localizations.dart';
import 'tokens/themes/families.dart';

List<(String, String)> themeFamilyChoices(AppLocalizations l10n) => [
  ('moderno', l10n.themeModern),
  ('sepia', l10n.themeSepia),
  ('altoContraste', l10n.themeHighContrast),
  ('classico97', l10n.themeClassico),
];

List<(QuillThemeMode, String)> themeModeChoices(AppLocalizations l10n) => [
  (QuillThemeMode.claro, l10n.themeClaro),
  (QuillThemeMode.escuro, l10n.themeEscuro),
  (QuillThemeMode.sistema, l10n.themeSystem),
];
