import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../models/models.dart';

/// A compact, consistent choice row that grows with large text settings.
class ResolutionTile extends StatelessWidget {
  const ResolutionTile({
    super.key,
    required this.area,
    required this.title,
    required this.onTap,
    this.selected = false,
    this.showSelection = false,
    this.footer,
  });

  final LifeArea area;
  final String title;
  final VoidCallback onTap;
  final bool selected;
  final bool showSelection;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Gap.s),
    child: Semantics(
      button: true,
      selected: showSelection ? selected : null,
      child: AppCard(
        borderColor: selected ? context.colors.accent : null,
        padding: const EdgeInsets.symmetric(
          horizontal: Gap.m,
          vertical: Gap.card,
        ),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  IconTile(
                    areaIcon(area),
                    color: areaColor(context.colors, area),
                    size: 40,
                  ),
                  const SizedBox(width: Gap.card),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(title, style: context.texts.titleSmall),
                        Text(area.label, style: context.texts.bodySmall),
                      ],
                    ),
                  ),
                  const SizedBox(width: Gap.s),
                  Icon(
                    showSelection
                        ? selected
                              ? Icons.check_circle
                              : Icons.circle_outlined
                        : Icons.chevron_right,
                    color: selected
                        ? context.colors.accent
                        : context.colors.textMuted,
                    semanticLabel: showSelection
                        ? selected
                              ? 'Selected'
                              : 'Not selected'
                        : null,
                  ),
                ],
              ),
            ),
            if (footer != null) ...[const Divider(height: Gap.l), footer!],
          ],
        ),
      ),
    ),
  );
}
