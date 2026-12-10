import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../domain/schedule.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import 'action_editor.dart';
import 'adjust_sheet.dart';

class GoalDetailScreen extends ConsumerWidget {
  const GoalDetailScreen({super.key, required this.goalId});

  final String goalId;

  static const _maxActions = 20;

  Future<void> _add(BuildContext context, WidgetRef ref, Goal goal) async {
    final draft = await showActionEditor(
      context,
      kind: goal.kind,
      unit: goal.unit,
    );
    if (draft == null) return;
    if (draft.reminderTime != null) {
      await ref.read(notificationProvider).requestPermission();
    }
    await ref.read(appProvider.notifier).addAction(goal.id, draft);
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    Goal goal,
    GoalAction a,
  ) async {
    final draft = await showActionEditor(
      context,
      kind: goal.kind,
      initial: a.toDraft(),
      unit: goal.unit,
    );
    if (draft == null) return;
    if (draft.reminderTime != null) {
      await ref.read(notificationProvider).requestPermission();
    }
    await ref.read(appProvider.notifier).updateAction(a, draft);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appProvider);
    final goal = data.goal(goalId);
    if (goal == null) {
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }
    final planner = data.planner;
    final actions = planner.actionsOf(goal);
    final controller = ref.read(appProvider.notifier);
    final project = goal.kind == GoalKind.project;
    final target = goal.targetAmount;
    final total = planner.total(goal);

    return Scaffold(
      appBar: AppBar(
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Goal options',
            onSelected: (choice) async {
              switch (choice) {
                case 'finish':
                  await controller.setStatus(goal, GoalStatus.done);
                case 'delete':
                  final yes = await confirm(
                    context,
                    title: 'Delete this goal?',
                    message: 'Its actions and history are removed for good.',
                    action: 'Delete',
                  );
                  if (!yes || !context.mounted) return;
                  context.pop();
                  await controller.deleteGoal(goal);
              }
            },
            itemBuilder: (_) => [
              if (goal.status != GoalStatus.done)
                const PopupMenuItem(
                  value: 'finish',
                  child: Text('Mark goal finished'),
                ),
              const PopupMenuItem(value: 'delete', child: Text('Delete goal')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(Gap.m),
        children: [
          Text(goal.kind.label, style: context.texts.bodySmall),
          Text(goal.title, style: context.texts.headlineSmall),
          Text(goalFact(planner, goal)),
          if (goal.deadline != null)
            Text(
              'Target date: ${DateFormat('d MMM y').format(goal.deadline!)}',
            ),
          if (data.showStreaks && goal.kind == GoalKind.routine)
            Text(
              '${plural(planner.activeWeeks(goal), 'week')} in a row with '
              'activity',
              style: context.texts.bodySmall,
            ),
          if (goal.kind == GoalKind.target && target != null) ...[
            const SizedBox(height: Gap.s),
            LinearProgressIndicator(
              value: target > 0 ? (total / target).clamp(0, 1) : 0,
              minHeight: 8,
              borderRadius: BorderRadius.circular(99),
              backgroundColor: context.colors.border,
            ),
            const SizedBox(height: Gap.xs),
            Text(
              total >= target
                  ? 'Target reached.'
                  : '${withUnit(target - total, goal.unit)} to go',
              style: context.texts.bodySmall,
            ),
          ],
          const SizedBox(height: Gap.m),
          if (goal.status != GoalStatus.active)
            FilledButton.icon(
              onPressed: () async {
                final ok = await controller.setStatus(goal, GoalStatus.active);
                if (!ok && context.mounted) context.push('/paywall');
              },
              icon: const Icon(Icons.play_arrow),
              label: Text(
                goal.status == GoalStatus.paused
                    ? 'Resume goal'
                    : 'Reopen goal',
              ),
            )
          else
            OutlinedButton.icon(
              onPressed: () => controller.setStatus(goal, GoalStatus.paused),
              icon: const Icon(Icons.pause),
              label: const Text('Pause goal'),
            ),
          SectionTitle(project ? 'Tasks' : 'Plan'),
          for (final a in actions)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.s),
              child: AppCard(
                onTap: () => _edit(context, ref, goal, a),
                child: Row(
                  children: [
                    if (project)
                      Checkbox(
                        value: planner.isFinished(a),
                        semanticLabel: 'Complete ${a.title}',
                        onChanged: (_) => _toggleTask(controller, planner, a),
                      )
                    else
                      Icon(Icons.repeat, color: context.colors.textMuted),
                    const SizedBox(width: Gap.card),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.title, style: context.texts.titleSmall),
                          Text(
                            [
                              if (a.minutes != null) '${a.minutes} min',
                              scheduleLabel(a.weekdays, a.perWeek),
                              if (a.reminderTime != null)
                                'reminder ${a.reminderTime}',
                              if (a.smallTitle != null)
                                'busy day: ${a.smallTitle}',
                            ].join(' · '),
                            style: context.texts.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Options for ${a.title}',
                      onSelected: (choice) async {
                        switch (choice) {
                          case 'edit':
                            await _edit(context, ref, goal, a);
                          case 'easier':
                            await showAdjustSheet(context, a);
                          case 'delete':
                            final yes = await confirm(
                              context,
                              title: 'Delete this action?',
                              message: 'Its history is removed too.',
                              action: 'Delete',
                            );
                            if (yes) await controller.deleteAction(a);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(
                          value: 'easier',
                          child: Text('Make this easier'),
                        ),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          if (actions.length < _maxActions)
            TextButton.icon(
              onPressed: () => _add(context, ref, goal),
              icon: const Icon(Icons.add),
              label: Text(project ? 'Add task' : 'Add action'),
            ),
          if (!project) ..._history(context, data, planner, goal, actions),
        ],
      ),
    );
  }

  /// A task is finished by any day's record, so unticking clears them all.
  Future<void> _toggleTask(
    AppController controller,
    Planner planner,
    GoalAction a,
  ) async {
    if (!planner.isFinished(a)) return controller.toggleDone(a);
    for (final log in planner.logsOf(a).where((l) => l.isDone).toList()) {
      await controller.clear(a, date: log.date);
    }
  }

  /// The last two weeks, so a forgotten record can be corrected for free.
  List<Widget> _history(
    BuildContext context,
    AppData data,
    Planner planner,
    Goal goal,
    List<GoalAction> actions,
  ) {
    final rows = <Widget>[];
    for (var i = 0; i < 14; i++) {
      final day = addDays(data.today, -i);
      if (day.isBefore(goal.startDate)) break;
      for (final a in actions) {
        final log = planner.log(a, day);
        final due = a.hasFixedDays && a.weekdays.contains(day.weekday);
        // Flexible schedules have no fixed days, so every day can be edited.
        if (log == null && a.hasFixedDays && !due) continue;
        rows.add(_HistoryRow(goal: goal, action: a, date: day, log: log));
      }
    }
    if (rows.isEmpty) return const [];
    return [
      const SectionTitle('History'),
      Text(
        'Forgot to record something? Correct it here.',
        style: context.texts.bodySmall,
      ),
      ...rows,
    ];
  }
}

class _HistoryRow extends ConsumerWidget {
  const _HistoryRow({
    required this.goal,
    required this.action,
    required this.date,
    required this.log,
  });

  final Goal goal;
  final GoalAction action;
  final DateTime date;
  final ActionLog? log;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(appProvider.select((d) => d.today));
    final controller = ref.read(appProvider.notifier);
    final target = goal.kind == GoalKind.target;
    final label = '${dayLabel(date, today)} · ${action.title}';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(logSummary(action, log, goal.kind)),
      trailing: PopupMenuButton<String>(
        tooltip: 'Correct $label',
        icon: const Icon(Icons.edit_outlined),
        onSelected: (choice) async {
          switch (choice) {
            case 'done':
              if (!(log?.isDone ?? false)) {
                await controller.toggleDone(action, date: date);
              }
            case 'amount':
              final amount = await askAmount(
                context,
                title: 'Add amount',
                unit: target ? goal.unit : action.unit,
              );
              if (amount != null) {
                await controller.addAmount(action, amount, date: date);
              }
            case 'small':
              await controller.clear(action, date: date);
              await controller.markSmall(action, date: date);
            case 'clear':
              await controller.clear(action, date: date);
          }
        },
        itemBuilder: (_) => [
          if (!target)
            const PopupMenuItem(value: 'done', child: Text('I did it')),
          if (!target)
            const PopupMenuItem(value: 'small', child: Text('Small step')),
          if (action.type == TrackingType.targetNumber)
            const PopupMenuItem(value: 'amount', child: Text('Add amount')),
          const PopupMenuItem(value: 'clear', child: Text('Clear')),
        ],
      ),
    );
  }
}
