import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/ui.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../goals/measure_sheet.dart';
import 'today_controls.dart';
import 'today_sheets.dart';

/// A daily number the person wants to stay under: screen time, or a count.
class LimitCard extends ConsumerWidget {
  const LimitCard({super.key, required this.goal, this.opens = true});

  final Goal goal;

  /// Whether tapping it opens the resolution.
  final bool opens;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appProvider);
    final c = context.colors;
    final value =
        data.measurements[Measurement.keyFor(goal.id, data.today)]?.value;
    final limit = goal.limit;
    final screen = goal.measure == Measure.screenTime;
    final unit = screen ? ' h' : '';
    final over = value != null && limit != null && value > limit;
    final app = ref.read(appProvider.notifier);

    Future<void> set(double next) async {
      HapticFeedback.selectionClick();
      await app.logMeasure(goal, next);
    }

    final left = limit == null || value == null ? null : limit - value;
    final status = value == null
        ? 'Nothing logged yet'
        : over
        ? 'Over today. Tomorrow is a new day.'
        : left == null
        ? '${formatAmount(value)}$unit today'
        : left == 0
        ? 'At your limit'
        : '${formatAmount(left)}$unit left today';

    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: opens ? () => openGoal(context, goal.id) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: IconTile(goalIcon(goal), color: goalTint(context, goal)),
              ),
              const SizedBox(width: Gap.card),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(goal.title, style: context.texts.titleSmall),
                    Text(
                      limit == null
                          ? 'Daily number'
                          : 'Limit ${formatAmount(limit)}$unit a day',
                      style: context.texts.bodySmall,
                    ),
                  ],
                ),
              ),
              if (opens) Icon(Icons.chevron_right, color: c.textMuted),
            ],
          ),
          const SizedBox(height: Gap.card),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      status,
                      style: context.texts.bodySmall?.copyWith(
                        color: over ? c.warning : null,
                      ),
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: limit == null || limit <= 0
                          ? 0
                          : ((value ?? 0) / limit).clamp(0, 1),
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(99),
                      backgroundColor: c.border,
                      color: over ? c.warning : c.primary,
                      semanticsLabel: limit == null
                          ? status
                          : '${formatAmount(value ?? 0)} of '
                                '${formatAmount(limit)}$unit',
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Gap.m),
              screen
                  ? SquareButton(
                      tooltip: measureAction(goal)!,
                      icon: Icons.edit_note,
                      onPressed: () => logMeasurement(context, ref, goal),
                    )
                  : CountStepper(
                      label: formatAmount(value ?? 0),
                      name: goal.title,
                      onLess: (value ?? 0) > 0
                          ? () => set((value ?? 0) - 1)
                          : null,
                      onMore: () => set((value ?? 0) + 1),
                    ),
            ],
          ),
        ],
      ),
    );
  }
}
