import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'option_icons.dart';

/// The small picture inside a chip.
Widget optionAvatar(String label) {
  final (icon, _) = optionArt(label);
  return Builder(
    builder: (context) => Icon(icon, size: 18, color: context.colors.primary),
  );
}

/// Choices as picture tiles, in even rows. Whether one or several can be
/// selected is up to the caller.
class OptionGrid extends StatelessWidget {
  const OptionGrid({
    super.key,
    required this.options,
    required this.selected,
    required this.onTap,
  });

  final List<String> options;
  final bool Function(String) selected;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final longest = options.fold(0, (n, o) => o.length > n ? o.length : n);
    final large = MediaQuery.textScalerOf(context).scale(10) > 12;
    final columns = large
        ? (longest <= 7 ? 2 : 1)
        : longest <= 7
        ? 4
        : longest <= 11
        ? 3
        : 2;
    return Column(
      children: [
        for (var row = 0; row < options.length; row += columns)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.s),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = row; i < row + columns; i++) ...[
                    if (i > row) const SizedBox(width: Gap.s),
                    Expanded(
                      child: i < options.length
                          ? OptionTile(
                              label: options[i],
                              selected: selected(options[i]),
                              onTap: () => onTap(options[i]),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class OptionTile extends StatelessWidget {
  const OptionTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (icon, _) = optionArt(label);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? c.primary.withValues(alpha: 0.12) : c.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Gap.radius),
          side: BorderSide(
            color: selected ? c.primary : c.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ExcludeSemantics(
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: c.primary.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icon, color: c.primary, size: 22),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        style: context.texts.labelLarge,
                      ),
                    ],
                  ),
                ),
              ),
              if (selected)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Icon(Icons.check_circle, size: 18, color: c.primary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
