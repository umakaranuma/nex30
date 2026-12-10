import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/ui.dart';
import '../../domain/schedule.dart';
import '../../domain/sprint.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';

/// Today at a glance: how much is done, whether it fits the time they have,
/// and how the sprint is going.
class DailyProgress extends ConsumerWidget {
  const DailyProgress({super.key, required this.items});

  final List<DayItem> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appProvider);
    final c = context.colors;
    final planned = [
      for (final i in items)
        if (!i.skipped) i,
    ];
    final done = planned.where((i) => i.log?.status == LogStatus.done).length;
    final small = planned.where((i) => i.log?.status == LogStatus.small).length;
    final left = planned.length - done - small;
    final percent = planned.isEmpty
        ? null
        : ((done + small) * 100 / planned.length).round();

    final consistency = data.consistency;
    final sprint = consistency.sprint;
    final pace = consistency.stats(sprint.start, sprintLength).pace;
    final streak = consistency.streak;

    final minutes = minutesFor(planned.map((i) => i.action));
    final budget = data.about.minutes;
    final over = budget != null && minutes > budget;
    final status = over
        ? 'Over budget'
        : pace == null
        ? 'Just started'
        : Pace.of(pace).label;
    final tone = over || (pace != null && Pace.of(pace) != Pace.onTrack)
        ? c.warning
        : c.primary;

    final ring = SizedBox.square(
      dimension: 132,
      child: CustomPaint(
        painter: _Ring((percent ?? 0) / 100, c.primary, c.accent, c.border),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                Text(
                  percent == null ? 'Rest' : '$percent%',
                  style: context.texts.headlineMedium,
                ),
                Text(
                  percent == null ? 'day' : 'Complete',
                  style: context.texts.bodySmall,
                ),
                Text(
                  'Day ${sprint.day} of $sprintLength',
                  style: context.texts.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    Widget facts(CrossAxisAlignment align) => Column(
      crossAxisAlignment: align,
      children: [
        Pill(
          budget == null
              ? '$minutes mins · $status'
              : '$minutes / $budget mins · $status',
          color: tone,
        ),
        const SizedBox(height: Gap.card),
        if (data.showStreaks)
          Text('$streak-Day Streak 🔥', style: context.texts.titleMedium),
        Text(
          planned.isEmpty
              ? 'Nothing planned today. Rest counts too.'
              : left == 0
              ? 'That is today covered.'
              : 'Keep going, ${plural(left, 'action')} left today.',
          style: context.texts.bodySmall,
        ),
        if (small > 0)
          Text(
            '$done done · ${plural(small, 'small step')}',
            style: context.texts.bodySmall,
          ),
      ],
    );

    return AppCard(
      padding: const EdgeInsets.all(Gap.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Daily Progress', style: context.texts.titleMedium),
          const SizedBox(height: Gap.card),
          LayoutBuilder(
            builder: (context, box) {
              final beside =
                  box.maxWidth >= 300 &&
                  MediaQuery.textScalerOf(context).scale(10) <= 12;
              // Shrinks rather than overflows next to the ring; centred
              // under it on narrow screens.
              final scaled = FittedBox(
                fit: BoxFit.scaleDown,
                alignment: beside ? Alignment.centerLeft : Alignment.center,
                child: SizedBox(
                  width: beside ? 190 : box.maxWidth,
                  child: facts(
                    beside
                        ? CrossAxisAlignment.start
                        : CrossAxisAlignment.center,
                  ),
                ),
              );
              return beside
                  ? Row(
                      children: [
                        ring,
                        const SizedBox(width: Gap.m),
                        Expanded(child: scaled),
                      ],
                    )
                  : Column(
                      children: [
                        Center(child: ring),
                        const SizedBox(height: Gap.card),
                        scaled,
                      ],
                    );
            },
          ),
        ],
      ),
    );
  }
}

class _Ring extends CustomPainter {
  const _Ring(this.value, this.from, this.to, this.track);

  final double value;
  final Color from;
  final Color to;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arc = rect.deflate(7);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arc, 0, 2 * math.pi, false, paint..color = track);
    if (value <= 0) return;
    paint.shader = SweepGradient(
      colors: [from, to, from],
      transform: const GradientRotation(-math.pi / 2),
    ).createShader(rect);
    canvas.drawArc(arc, -math.pi / 2, 2 * math.pi * value, false, paint);
  }

  @override
  bool shouldRepaint(_Ring old) =>
      old.value != value || old.from != from || old.track != track;
}
