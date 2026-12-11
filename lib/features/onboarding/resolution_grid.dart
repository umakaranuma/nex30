import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/catalog.dart';
import '../../models/models.dart';
import '../vision/covers.dart';

/// Resolutions as picture cards, two across.
class ResolutionGrid extends StatelessWidget {
  const ResolutionGrid({
    super.key,
    required this.resolutions,
    required this.onTap,
    this.selected,
  });

  final List<Resolution> resolutions;
  final ValueChanged<Resolution> onTap;

  /// Null when tapping opens something rather than ticking it.
  final bool Function(Resolution)? selected;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // Very large text gets the full width.
      final columns = MediaQuery.textScalerOf(context).scale(10) <= 14 ? 2 : 1;
      final width = (box.maxWidth - Gap.card * (columns - 1)) / columns;
      return Wrap(
        spacing: Gap.card,
        runSpacing: Gap.card,
        children: [
          for (final r in resolutions)
            SizedBox(
              width: width,
              child: _Card(
                resolution: r,
                selected: selected?.call(r),
                onTap: () => onTap(r),
              ),
            ),
        ],
      );
    },
  );
}

class _Card extends StatelessWidget {
  const _Card({
    required this.resolution,
    required this.selected,
    required this.onTap,
  });

  final Resolution resolution;
  final bool? selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = resolution;
    final on = selected ?? false;
    final art = resolutionCover(r.id, r.title, r.area);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: c.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Gap.radius),
          side: BorderSide(color: on ? c.primary : c.border, width: on ? 2 : 1),
        ),
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 1.6,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/onboarding/${r.area.name}.jpg',
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => CoverArt(art),
                    ),
                    ColoredBox(color: c.primary.withValues(alpha: 0.10)),
                    Positioned(
                      top: Gap.s,
                      left: Gap.s,
                      child: _PhotoBadge(icon: art.icon),
                    ),
                    Positioned(
                      top: Gap.s,
                      right: Gap.s,
                      child: _ChoiceBadge(selected: selected, on: on),
                    ),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 88),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Gap.card,
                    vertical: Gap.card,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.area == LifeArea.confidence
                            ? 'Confidence'
                            : r.area.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.texts.labelSmall?.copyWith(
                          color: c.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: Gap.xs),
                      Text(r.title, style: context.texts.titleSmall),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoBadge extends StatelessWidget {
  const _PhotoBadge({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(11),
    ),
    child: SizedBox.square(
      dimension: 34,
      child: Icon(icon, size: 19, color: AppColors.light.primary),
    ),
  );
}

class _ChoiceBadge extends StatelessWidget {
  const _ChoiceBadge({required this.selected, required this.on});

  final bool? selected;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: on ? c.primary : Colors.white.withValues(alpha: 0.94),
        shape: BoxShape.circle,
      ),
      child: SizedBox.square(
        dimension: 30,
        child: Icon(
          selected == null
              ? Icons.arrow_outward_rounded
              : on
              ? Icons.check_rounded
              : Icons.add_rounded,
          size: 18,
          color: on ? c.onPrimary : AppColors.light.primary,
        ),
      ),
    );
  }
}
