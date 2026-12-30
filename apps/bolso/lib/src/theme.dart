// As cores e a letra do app: o único lugar com cor literal. São as do Claro e
// do Escuro do desktop (`lib/src/ui/tokens/themes/`); o telefone segue o modo
// do sistema.
import 'package:flutter/material.dart';

const _light = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF415F91),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFD6E3FF),
  onPrimaryContainer: Color(0xFF284777),
  secondary: Color(0xFF3E4759),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFDAE2F9),
  onSecondaryContainer: Color(0xFF3E4759),
  tertiary: Color(0xFF705575),
  onTertiary: Color(0xFFFFFFFF),
  error: Color(0xFFBA1A1A),
  onError: Color(0xFFFFFFFF),
  surface: Color(0xFFF9F9FF),
  onSurface: Color(0xFF191C20),
  onSurfaceVariant: Color(0xFF44474E),
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFF3F3FA),
  surfaceContainer: Color(0xFFEDEDF4),
  surfaceContainerHigh: Color(0xFFE7E8EE),
  surfaceContainerHighest: Color(0xFFE2E2E9),
  outline: Color(0xFF74777F),
  outlineVariant: Color(0xFFC4C6D0),
);

const _dark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFAAC7FF),
  onPrimary: Color(0xFF0A305F),
  primaryContainer: Color(0xFF284777),
  onPrimaryContainer: Color(0xFFD6E3FF),
  secondary: Color(0xFFDAE2F9),
  onSecondary: Color(0xFF3E4759),
  secondaryContainer: Color(0xFF3E4759),
  onSecondaryContainer: Color(0xFFDAE2F9),
  tertiary: Color(0xFFDDBCE0),
  onTertiary: Color(0xFF573E5C),
  error: Color(0xFFFFB4AB),
  onError: Color(0xFF93000A),
  surface: Color(0xFF111318),
  onSurface: Color(0xFFE2E2E9),
  onSurfaceVariant: Color(0xFFC4C6D0),
  surfaceContainerLowest: Color(0xFF0C0E13),
  surfaceContainerLow: Color(0xFF191C20),
  surfaceContainer: Color(0xFF1D2024),
  surfaceContainerHigh: Color(0xFF282A2F),
  surfaceContainerHighest: Color(0xFF33353A),
  outline: Color(0xFF8E9099),
  outlineVariant: Color(0xFF44474E),
);

/// Os rótulos de cor dos capítulos, na ordem do desktop.
const _labelsLight = [
  Color(0xFFD32F2F),
  Color(0xFFE07B00),
  Color(0xFF2E7D32),
  Color(0xFF1565C0),
  Color(0xFF7B1FA2),
];
const _labelsDark = [
  Color(0xFFEF9A9A),
  Color(0xFFFFCC80),
  Color(0xFFA5D6A7),
  Color(0xFF90CAF9),
  Color(0xFFCE93D8),
];

/// A cor do rótulo [label] de um capítulo; null sem rótulo.
Color? labelColor(ColorScheme scheme, int? label) {
  final all = scheme.brightness == Brightness.dark ? _labelsDark : _labelsLight;
  return label == null || label < 0 || label >= all.length ? null : all[label];
}

/// As cores da Revisão (D-161): as do desktop, com o fundo do que está aberto.
class ReviewColors {
  const ReviewColors._(
    this.insert,
    this.delete,
    this.swap,
    this.format,
    this.comment,
    this.insertWash,
    this.deleteWash,
    this.commentWash,
  );
  final Color insert, delete, swap, format, comment;
  final Color insertWash, deleteWash, commentWash;
  static ReviewColors of(ColorScheme s) =>
      s.brightness == Brightness.dark ? _dark : _light;

  static const _light = ReviewColors._(
    Color(0xFF1F5FBF),
    Color(0xFFB3202A),
    Color(0xFF7A3E9D),
    Color(0xFF1A6B1A),
    Color(0xFF8A5A00),
    Color(0xFFDCE8FF),
    Color(0xFFFFE3E3),
    Color(0xFFFFEBC2),
  );
  static const _dark = ReviewColors._(
    Color(0xFF9CC2FF),
    Color(0xFFFFA4A4),
    Color(0xFFD3A6F0),
    Color(0xFF6FD06F),
    Color(0xFFF0B95A),
    Color(0xFF1D3354),
    Color(0xFF4A2226),
    Color(0xFF4A4020),
  );
}

/// Os tamanhos do texto da leitura, por passo (`Library.textStep`). O tamanho
/// de letra do sistema multiplica por cima.
const readingSizes = [14.0, 16.0, 18.0, 20.0, 23.0, 26.0, 30.0];

/// A letra da leitura: a serifada do sistema, com as linhas abertas.
TextStyle readingStyle(ColorScheme scheme, int step) => TextStyle(
  fontFamily: 'serif',
  fontSize: readingSizes[step.clamp(0, readingSizes.length - 1)],
  height: 1.7,
  letterSpacing: 0,
  color: scheme.onSurface,
);

/// O fundo do que flutua por cima do texto.
Color floatingColor(ColorScheme s) => s.brightness == Brightness.dark
    ? s.surfaceContainerHigh
    : s.surfaceContainerLowest;

/// A letra dos títulos do livro nas telas do app (D-149): a serifada que vem com
/// ele, a mesma em todo telefone.
const titleFont = 'Gelasio';

TextStyle bookTitleStyle(ColorScheme s, double size) => TextStyle(
  fontFamily: titleFont,
  fontSize: size,
  height: 1.3,
  letterSpacing: 0,
  color: s.onSurface,
);

/// A sombra do que flutua: larga e leve.
List<BoxShadow> floatingShadow(ColorScheme s) => [
  BoxShadow(
    offset: const Offset(0, 6),
    blurRadius: 24,
    color: s.brightness == Brightness.dark
        ? const Color(0x80000000)
        : const Color(0x24191C20),
  ),
];

ThemeData bolsoTheme(Brightness brightness) {
  final scheme = brightness == Brightness.dark ? _dark : _light;
  const flat = TextStyle(letterSpacing: 0);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    // As letras do Material vêm espaçadas; as do estudo, não.
    textTheme: const TextTheme(
      bodyLarge: flat,
      bodyMedium: flat,
      bodySmall: flat,
      labelLarge: flat,
      labelMedium: flat,
      titleMedium: flat,
      titleSmall: flat,
    ),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const Icon(Icons.chevron_left, size: 30),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontFamily: 'Roboto',
        fontSize: 15,
        color: scheme.onSurfaceVariant,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      modalBackgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
    ),
  );
}
