// A navegação do livro, ao alcance do polegar (D-149): a pílula que flutua, com
// Livro, Buscar e Notas, e o botão redondo de anotar.
import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../theme.dart';
import 'parts.dart';

class BookNav extends StatelessWidget {
  const BookNav({
    super.key,
    required this.tab,
    required this.onTab,
    required this.onCapture,
  });
  final int tab;
  final ValueChanged<int> onTab;

  /// null numa cópia solta: a ideia não teria para onde ir.
  final VoidCallback? onCapture;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: Floating(
                radius: 30,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: [
                      for (final (i, (icon, label)) in [
                        (Icons.menu_book_outlined, l10n.tabBook),
                        (Icons.search, l10n.find),
                        (Icons.sticky_note_2_outlined, l10n.tabNotes),
                      ].indexed)
                        Expanded(child: _tab(colors, i, icon, label)),
                    ],
                  ),
                ),
              ),
            ),
            if (onCapture != null)
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: floatingShadow(colors),
                ),
                child: IconButton.filled(
                  tooltip: l10n.ideaNew,
                  onPressed: onCapture,
                  iconSize: 28,
                  constraints: const BoxConstraints.tightFor(
                    width: 60,
                    height: 60,
                  ),
                  icon: const Icon(Icons.add),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _tab(ColorScheme colors, int i, IconData icon, String label) {
    final on = i == tab;
    final color = on ? colors.onPrimaryContainer : colors.onSurface;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? colors.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(26),
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: () => onTab(i),
          child: SizedBox(
            height: 52,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  spacing: 6,
                  children: [
                    Icon(icon, size: 22, color: color),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
