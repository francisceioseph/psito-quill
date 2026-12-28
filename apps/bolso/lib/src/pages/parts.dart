// As peças que as telas dividem (D-149): o que flutua, o botão redondo e a
// escolha em pílula. São as do estudo de uso, e não as do Material.
import 'package:flutter/material.dart';

import '../theme.dart';

/// Uma superfície que flutua por cima do texto.
class Floating extends StatelessWidget {
  const Floating({super.key, required this.radius, required this.child});
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: floatingShadow(colors),
      ),
      child: Material(
        color: floatingColor(colors),
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}

/// Uma escolha entre poucas, em pílula: a escolhida sobe do fundo.
class PillChoice<T> extends StatelessWidget {
  const PillChoice({
    super.key,
    required this.options,
    required this.chosen,
    required this.onChoose,
  });
  final Map<T, String> options;
  final T chosen;
  final ValueChanged<T> onChoose;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainer,
      borderRadius: BorderRadius.circular(28),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (final MapEntry(key: value, value: label) in options.entries)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: value == chosen,
                  inMutuallyExclusiveGroup: true,
                  child: Material(
                    color: value == chosen
                        ? colors.brightness == Brightness.dark
                              ? colors.surfaceContainerHighest
                              : colors.surfaceContainerLowest
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(24),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () => onChoose(value),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Center(
                          child: Text(
                            label,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: value == chosen
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
