import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/trend_chart.dart';
import '../../core/widgets/ui.dart';
import '../../domain/review.dart';
import '../../domain/sprint.dart';
import '../../state/app_controller.dart';

/// Where the sprint is heading and the one thing worth changing. The numbers
/// and the sentence come from the person's own records; AI is only asked from
/// the review, when they choose to.
class RouteCoach extends StatelessWidget {
  const RouteCoach({super.key, required this.data, required this.stats});

  final AppData data;
  final SprintStats stats;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pace = stats.pace;
    final tone = pace == null || Pace.of(pace) == Pace.onTrack
        ? c.primary
        : c.warning;

    final lines = routeVerdict(
      data.planner,
      data.measurements,
      hurdles(data.logs.values, data.blockers, data.today),
    );

    return AppCard(
      borderColor: tone.withValues(alpha: 0.6),
      padding: const EdgeInsets.all(Gap.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: Gap.s,
            runSpacing: Gap.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Icons.auto_awesome, color: tone, size: 18),
              Text('Route Coach', style: context.texts.titleMedium),
              Pill(
                pace == null
                    ? 'Just started'
                    : '${Pace.of(pace).label} · $pace% pace',
                color: tone,
              ),
            ],
          ),
          if (stats.trend.length > 1) ...[
            const SizedBox(height: Gap.card),
            TrendChart(stats.trend, height: 96, label: 'Pace over this sprint'),
          ],
          const SizedBox(height: Gap.m),
          StatRow([
            Stat('${stats.met}/${stats.due}', 'days met'),
            Stat('${stats.bounceBacks}', 'bounce-backs'),
            Stat(
              stats.projected == null ? '–' : '${stats.projected}%',
              'projected',
              color: tone,
            ),
          ]),
          const Divider(height: Gap.xl),
          for (var i = 0; i < lines.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.s),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    // The last line is the one thing to try.
                    i == lines.length - 1
                        ? Icons.lightbulb_outline
                        : Icons.arrow_right,
                    size: 18,
                    color: i == lines.length - 1 ? c.warning : c.textMuted,
                  ),
                  const SizedBox(width: Gap.s),
                  Expanded(child: Text(lines[i])),
                ],
              ),
            ),
          const SizedBox(height: Gap.xs),
          OutlinedButton.icon(
            onPressed: () => context.push('/review'),
            icon: const Icon(Icons.tune),
            label: const Text('Review my week'),
          ),
        ],
      ),
    );
  }
}
