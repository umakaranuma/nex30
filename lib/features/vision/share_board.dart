import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/share.dart';
import '../../core/widgets/ui.dart';
import '../../domain/catalog.dart';
import '../../models/models.dart';
import 'covers.dart';

/// The board as one picture. What they see in the sheet is what is shared, and
/// sensitive resolutions are always left out.
Future<void> showShareBoard(BuildContext context, List<Goal> goals, int year) {
  final board = GlobalKey();
  final shown = [
    for (final g in goals)
      if (!resolutionFor(g).sensitive) g,
  ];
  return showAppSheet<void>(
    context,
    (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: RepaintBoundary(
              key: board,
              child: _Board(goals: shown, year: year),
            ),
          ),
        ),
        const SizedBox(height: Gap.m),
        if (shown.length < goals.length) ...[
          const Text(
            'Sensitive resolutions are left out.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Gap.s),
        ],
        PrimaryButton(
          label: 'Share image',
          onPressed: shown.isEmpty
              ? null
              : () => shareImage(board, 'nex30-vision-board.png'),
        ),
      ],
    ),
  );
}

/// Always dark, whatever the app's theme.
class _Board extends StatelessWidget {
  const _Board({required this.goals, required this.year});

  final List<Goal> goals;
  final int year;

  @override
  Widget build(BuildContext context) {
    const c = AppColors.dark;
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: 340,
        padding: const EdgeInsets.all(Gap.m),
        color: c.background,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nex30',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: Color(0xFF10B981),
              ),
            ),
            Text(
              'My $year vision',
              style: TextStyle(fontSize: 14, color: c.textMuted),
            ),
            const SizedBox(height: Gap.card),
            Wrap(
              spacing: Gap.card,
              runSpacing: Gap.card,
              children: [
                for (final goal in goals)
                  SizedBox(
                    width: 148,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox.square(
                            dimension: 148,
                            child: CoverImage(
                              image: goal.visionImage,
                              area: goal.area,
                            ),
                          ),
                        ),
                        const SizedBox(height: Gap.xs),
                        Text(
                          goal.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: c.text,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
