import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../domain/sprint.dart';

Color markColor(AppColors c, DayMark mark) => switch (mark) {
  DayMark.completed => c.primary,
  DayMark.recovered => c.warning,
  DayMark.missed => c.textMuted.withValues(alpha: 0.45),
  DayMark.pending => c.primary.withValues(alpha: 0.25),
  DayMark.rest || DayMark.upcoming => c.border,
};

String markName(DayMark mark) => switch (mark) {
  DayMark.completed => 'completed',
  DayMark.recovered => 'recovered',
  DayMark.missed => 'missed',
  DayMark.pending => 'not logged yet',
  DayMark.rest => 'rest day',
  DayMark.upcoming => 'upcoming',
};

/// Days in a Monday-to-Sunday grid, so weekdays line up.
class Heatmap extends StatelessWidget {
  const Heatmap({
    super.key,
    required this.start,
    required this.marks,
    required this.colors,
    this.cell = 36,
    this.header = true,
  });

  final DateTime start;
  final List<DayMark> marks;
  final AppColors colors;
  final double cell;
  final bool header;

  @override
  Widget build(BuildContext context) {
    final lead = start.weekday - 1;
    final rows = (lead + marks.length + 6) ~/ 7;
    return Column(
      children: [
        if (header)
          ExcludeSemantics(
            child: Row(
              children: [
                for (final d in ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                  Expanded(
                    child: Text(
                      d,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.textMuted, fontSize: 12),
                    ),
                  ),
              ],
            ),
          ),
        for (var r = 0; r < rows; r++)
          Row(
            children: [
              for (var col = 0; col < 7; col++)
                Expanded(child: _cell(r * 7 + col - lead)),
            ],
          ),
      ],
    );
  }

  Widget _cell(int i) {
    if (i < 0 || i >= marks.length) return SizedBox(height: cell + 8);
    final day = addDays(start, i);
    return Semantics(
      label: '${DateFormat('d MMM').format(day)}, ${markName(marks[i])}',
      child: Container(
        height: cell,
        margin: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: markColor(colors, marks[i]),
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }
}

class HeatmapLegend extends StatelessWidget {
  const HeatmapLegend({super.key});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Gap.card,
    runSpacing: Gap.xs,
    children: [
      for (final (mark, label) in const [
        (DayMark.completed, 'Completed'),
        (DayMark.recovered, 'Recovered'),
        (DayMark.missed, 'Missed'),
        (DayMark.upcoming, 'Rest or upcoming'),
      ])
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: markColor(context.colors, mark),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: Gap.xs),
            Flexible(child: Text(label, style: context.texts.bodySmall)),
          ],
        ),
    ],
  );
}
