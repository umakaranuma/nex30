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
  });

  final LifeArea area;
  final String title;
  final VoidCallback onTap;
  final bool selected;
  final bool showSelection;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Gap.s),
    child: Semantics(
      button: true,
      selected: showSelection ? selected : null,
      child: AppCard(
        borderColor: selected ? context.colors.accent : null,
        padding: const EdgeInsets.symmetric(horizontal: Gap.m, vertical: 10),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: context.colors.accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(area.emoji, style: context.texts.titleMedium),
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
      ),
    ),
  );
}
