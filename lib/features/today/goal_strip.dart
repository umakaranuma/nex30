import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/schedule.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../vision/check_in_sheet.dart';
import '../vision/covers.dart';

/// Each running resolution as a picture, with today's share done around it.
class GoalStrip extends ConsumerWidget {
  const GoalStrip({super.key, required this.items});

  final List<DayItem> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(appProvider.select((d) => d.activeGoals));
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final goal in goals) ...[
            _Bubble(goal, items),
            const SizedBox(width: Gap.card),
          ],
          _Round(
            label: 'Add',
            onTap: () => context.push('/add'),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: context.colors.border, width: 1.5),
              ),
              child: Icon(Icons.add, color: context.colors.primary),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.goal, this.items);

  final Goal goal;
  final List<DayItem> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final today = [
      for (final i in items)
        if (i.goal.id == goal.id && !i.skipped) i,
    ];
    final done = today.where((i) => i.completed).length;
    final value = today.isEmpty ? 0.0 : done / today.length;
    return _Round(
      label: goal.title,
      hint: today.isEmpty ? 'rest day' : '$done of ${today.length} done today',
      onTap: () => showVisionCheckIn(context, goal.id),
      child: CustomPaint(
        foregroundPainter: _Arc(value, c.primary, c.border),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: ClipOval(
            child: CoverImage(
              image: goal.visionImage,
              area: goal.area,
              fallback: resolutionCover(goal.resolution, goal.title, goal.area),
            ),
          ),
        ),
      ),
    );
  }
}

class _Round extends StatelessWidget {
  const _Round({
    required this.label,
    required this.onTap,
    required this.child,
    this.hint,
  });

  final String label;
  final String? hint;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    hint: hint,
    child: Tooltip(
      message: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(Gap.radius),
        onTap: onTap,
        child: SizedBox(
          width: 96,
          child: Column(
            children: [
              const SizedBox(height: 2),
              SizedBox.square(dimension: 66, child: child),
              const SizedBox(height: Gap.xs),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.xs),
                child: Text(
                  label,
                  maxLines: 2,
                  softWrap: true,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: context.texts.labelMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Arc extends CustomPainter {
  const _Arc(this.value, this.color, this.track);

  final double value;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * math.pi, false, paint..color = track);
    if (value > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * value,
        false,
        paint..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_Arc old) =>
      old.value != value || old.color != color || old.track != track;
}
