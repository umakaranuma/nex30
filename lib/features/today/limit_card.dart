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
    final tone = over ? c.danger : c.primary;

    // How much of the day's allowance is used, with the number in the middle.
    final gauge = SizedBox.square(
      dimension: 64,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CircularProgressIndicator(
            value: limit == null || limit <= 0
                ? 0
                : ((value ?? 0) / limit).clamp(0, 1),
            strokeWidth: 6,
            strokeCap: StrokeCap.round,
            color: tone,
            backgroundColor: c.primary.withValues(alpha: 0.14),
            semanticsLabel: limit == null
                ? status
                : '${formatAmount(value ?? 0)} of '
                      '${formatAmount(limit)}$unit',
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: ExcludeSemantics(
                child: Text(
                  value == null ? '–' : '${formatAmount(value)}$unit',
                  style: context.texts.titleLarge?.copyWith(color: tone),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return AppCard(
      borderColor: (over ? c.danger : c.border).withValues(alpha: 0.45),
      padding: const EdgeInsets.all(Gap.card),
      onTap: opens ? () => openGoal(context, goal.id) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              gauge,
              const SizedBox(width: Gap.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ExcludeSemantics(
                          child: Icon(
                            goalIcon(goal),
                            size: 16,
                            color: c.primary,
                          ),
                        ),
                        const SizedBox(width: Gap.xs),
                        Flexible(
                          child: Text(
                            goal.title,
                            style: context.texts.titleSmall,
                          ),
                        ),
                        if (opens)
                          Icon(
                            Icons.chevron_right,
                            size: 18,
                            color: c.textMuted,
                          ),
                      ],
                    ),
                    Text(
                      limit == null
                          ? 'Daily number'
                          : 'Limit ${formatAmount(limit)}$unit a day',
                      style: context.texts.bodySmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      status,
                      style: context.texts.labelLarge?.copyWith(color: tone),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Gap.s),
          Align(
            alignment: Alignment.centerRight,
            child: screen
                ? Tooltip(
                    message: measureAction(goal)!,
                    child: FilledButton.tonalIcon(
                      style: compactButton,
                      onPressed: () => logMeasurement(context, ref, goal),
                      icon: const Icon(Icons.edit_note, size: 18),
                      label: const Text('Log today'),
                    ),
                  )
                : CountStepper(
                    label: formatAmount(value ?? 0),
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
