import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../domain/review.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../goals/measure_sheet.dart';

/// Three separate answers: am I following the plan, am I getting closer, and
/// does the plan need changing?
class ResolutionProgress extends ConsumerWidget {
  const ResolutionProgress({super.key, required this.goal});

  final Goal goal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appProvider);
    final planner = data.planner;
    final log = measureAction(goal);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Answer(
          'Following my plan',
          followingPlan(planner, goal, reviewWeek(data.today)),
        ),
        _Answer(
          'Getting closer',
          closerToResult(planner, goal, data.measurementsOf(goal.id)),
        ),
        _Answer(
          'Plan check',
          planPattern(planner, goal) ?? 'No change suggested.',
        ),
        if (data.showStreaks && goal.kind == GoalKind.routine)
          Text(
            '${plural(planner.activeWeeks(goal), 'week')} in a row with '
            'activity',
            style: context.texts.bodySmall,
          ),
        if (log != null && goal.isActive)
          TextButton.icon(
            onPressed: () => logMeasurement(context, ref, goal),
            icon: const Icon(Icons.edit_note),
            label: Text(log),
          ),
      ],
    );
  }
}

class _Answer extends StatelessWidget {
  const _Answer(this.question, this.answer);

  final String question;
  final String answer;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Gap.s),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(question, style: context.texts.bodySmall),
        Text(answer),
      ],
    ),
  );
}
