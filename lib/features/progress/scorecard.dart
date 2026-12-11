import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/share.dart';
import '../../core/widgets/ui.dart';
import '../../domain/sprint.dart';
import 'heatmap.dart';

/// A picture of the sprint to share. It carries counts only, never the names
/// of anyone's resolutions.
Future<void> showScorecard(
  BuildContext context, {
  required Sprint sprint,
  required SprintStats stats,
  required int streak,
}) {
  final card = GlobalKey();
  return showAppSheet<void>(
    context,
    (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: RepaintBoundary(
              key: card,
              child: _Card(sprint: sprint, stats: stats, streak: streak),
            ),
          ),
        ),
        const SizedBox(height: Gap.m),
        PrimaryButton(
          label: 'Share image',
          onPressed: () => shareImage(card, 'nex30-scorecard.png'),
        ),
      ],
    ),
  );
}

/// Always dark, whatever the app's theme.
class _Card extends StatelessWidget {
  const _Card({
    required this.sprint,
    required this.stats,
    required this.streak,
  });

  final Sprint sprint;
  final SprintStats stats;
  final int streak;

  @override
  Widget build(BuildContext context) {
    const c = AppColors.dark;
    TextStyle style(double size, Color color, [FontWeight? weight]) =>
        TextStyle(fontSize: size, color: color, fontWeight: weight);
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: 320,
        padding: const EdgeInsets.all(Gap.l),
        color: c.background,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nex30', style: style(22, c.primary, FontWeight.w800)),
            Text(
              'Day ${sprint.day} of $sprintLength',
              style: style(14, c.textMuted),
            ),
            const SizedBox(height: Gap.m),
            Text(
              stats.pace == null ? 'Starting' : '${stats.pace}%',
              style: style(48, c.text, FontWeight.w800),
            ),
            Text(
              [
                '${stats.met} of ${plural(stats.due, 'day')} met',
                plural(stats.bounceBacks, 'bounce-back'),
                '$streak-day streak',
              ].join(' · '),
              style: style(13, c.textMuted),
            ),
            const SizedBox(height: Gap.m),
            Heatmap(
              start: sprint.start,
              marks: stats.marks,
              colors: c,
              cell: 26,
              header: false,
            ),
          ],
        ),
      ),
    );
  }
}
