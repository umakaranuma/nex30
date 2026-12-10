import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/ui.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';

class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appProvider);
    final sections = [
      ('Active', GoalStatus.active),
      ('Saved for later', GoalStatus.later),
      ('Paused', GoalStatus.paused),
      ('Finished', GoalStatus.done),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Resolutions'),
        actions: const [
          ProfileButton(),
          SizedBox(width: Gap.s),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/add'),
        icon: const Icon(Icons.add),
        label: const Text('Add'),
      ),
      body: data.goals.isEmpty
          ? const EmptyState(
              icon: Icons.flag_outlined,
              title: 'No resolutions yet',
              message: 'Add one whenever you are ready.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, 96),
              children: [
                if (!data.isPro)
                  Padding(
                    padding: const EdgeInsets.only(top: Gap.s),
                    child: Text(
                      '${data.activeGoals.length} of '
                      '${AppConfig.freeActiveGoals} free resolutions active',
                      style: context.texts.bodySmall,
                    ),
                  ),
                for (final (title, status) in sections)
                  if (data.goals.any((g) => g.status == status)) ...[
                    SectionTitle(title),
                    for (final g in data.goals)
                      if (g.status == status) _GoalTile(g, data),
                  ],
              ],
            ),
    );
  }
}

class _GoalTile extends StatelessWidget {
  const _GoalTile(this.goal, this.data);

  final Goal goal;
  final AppData data;

  @override
  Widget build(BuildContext context) {
    final planner = data.planner;
    final target = goal.targetAmount;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.card),
      child: AppCard(
        padding: const EdgeInsets.all(Gap.m),
        onTap: () => context.push('/goal/${goal.id}'),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Text(goalEmoji(goal), style: context.texts.titleLarge),
            ),
            const SizedBox(width: Gap.card),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(goal.title, style: context.texts.titleSmall),
                  if (goal.outcome.isNotEmpty) Text(goal.outcome),
                  Text(switch (goal.status) {
                    GoalStatus.later => 'Tap to plan it when you are ready.',
                    GoalStatus.active => goalNote(planner, goal),
                    _ => goalFact(planner, goal),
                  }, style: context.texts.bodySmall),
                  if (goal.deadline != null)
                    Text(
                      'By ${DateFormat('d MMM y').format(goal.deadline!)}',
                      style: context.texts.bodySmall,
                    ),
                  if (goal.kind == GoalKind.target &&
                      target != null &&
                      target > 0) ...[
                    const SizedBox(height: Gap.s),
                    LinearProgressIndicator(
                      value: (planner.total(goal) / target).clamp(0, 1),
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(99),
                      backgroundColor: context.colors.border,
                      semanticsLabel: goalFact(planner, goal),
                    ),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}
