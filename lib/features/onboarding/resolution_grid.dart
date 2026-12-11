import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/catalog.dart';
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
                aspectRatio: 1.5,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CoverArt(resolutionCover(r.id, r.title, r.area)),
                    if (selected != null)
                      Positioned(
                        top: Gap.s,
                        right: Gap.s,
                        child: Icon(
                          on ? Icons.check_circle : Icons.circle_outlined,
                          color: Colors.white,
                          semanticLabel: on ? 'Selected' : 'Not selected',
                        ),
                      ),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Gap.card,
                    vertical: Gap.s,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(r.title, style: context.texts.titleSmall),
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
