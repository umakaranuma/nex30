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

    Widget fact(String value, String label) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: context.texts.titleMedium),
        Text(label, style: context.texts.bodySmall),
      ],
    );

    return AppCard(
      borderColor: tone,
      padding: const EdgeInsets.all(Gap.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: Gap.s,
            runSpacing: Gap.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Icons.auto_awesome, color: tone, size: 18),
              Text('ROUTE COACH', style: context.texts.titleSmall),
              Pill(
                pace == null
                    ? 'JUST STARTED'
                    : '${Pace.of(pace).label.toUpperCase()} • $pace% PACE',
                color: tone,
              ),
            ],
          ),
          if (stats.trend.length > 1) ...[
            const SizedBox(height: Gap.card),
            TrendChart(stats.trend, label: 'Pace over this sprint'),
          ],
          const SizedBox(height: Gap.card),
          Wrap(
            spacing: Gap.l,
            runSpacing: Gap.card,
            children: [
              fact(pace == null ? '–' : '$pace%', 'Pace'),
              fact('${stats.met} of ${stats.due}', 'Days Met'),
              fact('${stats.bounceBacks}', 'Bounce-Backs'),
              fact(
                stats.projected == null ? '–' : '${stats.projected}%',
                'Projected Finish',
              ),
            ],
          ),
          const Divider(height: Gap.l),
          Text(
            routeVerdict(
              data.planner,
              data.measurements,
              hurdles(data.logs.values, data.blockers, data.today),
            ),
          ),
          TextButton.icon(
            onPressed: () => context.push('/review'),
            icon: const Icon(Icons.tune),
            label: const Text('Review my week'),
          ),
        ],
      ),
    );
  }
}
