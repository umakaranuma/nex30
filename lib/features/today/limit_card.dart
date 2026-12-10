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
  const LimitCard({super.key, required this.goal});

  final Goal goal;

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

    return AppCard(
      onTap: () => openGoal(context, goal.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ExcludeSemantics(
                child: IconTile(goalIcon(goal), color: areaColor(c, goal.area)),
              ),
              const SizedBox(width: Gap.card),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(goal.title, style: context.texts.titleSmall),
                    Text(
                      [
                        if (limit != null)
                          'Stay at or under ${formatAmount(limit)}$unit',
                        value == null
                            ? 'Nothing logged today'
                            : '${formatAmount(value)}$unit logged',
                        if (over) 'Over today. Tomorrow is a new day.',
                      ].join(' · '),
                      style: context.texts.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (limit != null && limit > 0 && value != null) ...[
            const SizedBox(height: Gap.s),
            LinearProgressIndicator(
              value: (value / limit).clamp(0, 1),
              minHeight: 6,
              borderRadius: BorderRadius.circular(99),
              backgroundColor: c.border,
              color: over ? c.warning : c.primary,
              semanticsLabel:
                  '${formatAmount(value)} of ${formatAmount(limit)}$unit',
            ),
          ],
          const SizedBox(height: Gap.xs),
          Align(
            alignment: Alignment.centerRight,
            child: screen
                ? SquareButton(
                    tooltip: measureAction(goal)!,
                    icon: Icons.edit_note,
                    onPressed: () => logMeasurement(context, ref, goal),
                  )
                : CountStepper(
                    label: limit == null
                        ? formatAmount(value ?? 0)
                        : '${formatAmount(value ?? 0)} / ${formatAmount(limit)}',
                    name: goal.title,
                    onLess: (value ?? 0) > 0
                        ? () => set((value ?? 0) - 1)
                        : null,
                    onMore: () => set((value ?? 0) + 1),
                  ),
          ),
        ],
      ),
    );
  }
}
