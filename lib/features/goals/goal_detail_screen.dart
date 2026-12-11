import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../domain/catalog.dart';
import '../../domain/schedule.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../onboarding/setup_screen.dart';
import '../progress/resolution_progress.dart';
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

  /// With several steps, ask which one feels heavy.
  Future<void> _makeEasier(
    BuildContext context,
    List<GoalAction> actions,
  ) async {
    final action = actions.length == 1
        ? actions.first
        : await showAppSheet<GoalAction>(
            context,
            (sheet) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Which one?', style: sheet.texts.titleLarge),
                for (final a in actions)
                  ListTile(
                    title: Text(a.title),
                    onTap: () => Navigator.pop(sheet, a),
                  ),
              ],
            ),
          );
    if (action != null && context.mounted) {
      await showAdjustSheet(context, action);
    }
  }

  Future<void> _editOutcome(
    BuildContext context,
    WidgetRef ref,
    Goal goal,
  ) async {
    final text = await askText(
      context,
      title: 'My outcome',
      initial: goal.outcome,
      maxLength: 200,
    );
    if (text == null) return;
    await ref
        .read(appProvider.notifier)
        .updateGoal(goal.copyWith(outcome: text));
  }

  /// The next seven days for this resolution only.
  List<Widget> _schedule(
    BuildContext context,
    AppData data,
    Planner planner,
    Goal goal,
  ) {
    final rows = <Widget>[];
    for (var i = 0; i < 7; i++) {
      final day = addDays(data.today, i);
      final titles = [
        for (final a in planner.actionsOf(goal))
          if (planner.isPlanned(goal, a, day)) a.title,
      ];
      if (titles.isEmpty) continue;
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Gap.m,
            vertical: Gap.card,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: MediaQuery.textScalerOf(context).scale(96),
                child: Text(
                  dayLabel(day, data.today),
                  style: context.texts.titleSmall?.copyWith(
                    color: i == 0 ? context.colors.primary : null,
                  ),
                ),
              ),
              Expanded(child: Text(titles.join(', '))),
            ],
          ),
        ),
      );
    }
    return [
      const SectionTitle('My schedule'),
      if (rows.isEmpty)
        const Text('Nothing in the next seven days.')
      else
        GroupCard(children: rows),
    ];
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
          IconButton(
            tooltip: 'Resolution options',
            icon: const Icon(Icons.more_vert),
            onPressed: () async {
              final choice = await showActionSheet(
                context,
                title: goal.title,
                actions: [
                  if (goal.status == GoalStatus.active ||
                      goal.status == GoalStatus.paused)
                    const SheetAction(
                      'finish',
                      Icons.emoji_events_outlined,
                      'Mark finished',
                    ),
                  const SheetAction(
                    'delete',
                    Icons.delete_outline,
                    'Delete',
                    destructive: true,
                  ),
                ],
              );
              if (choice == null || !context.mounted) return;
              switch (choice) {
                case 'finish':
                  await controller.setStatus(goal, GoalStatus.done);
                case 'delete':
                  final yes = await confirm(
                    context,
                    title: 'Delete this resolution?',
                    message: 'Its actions and history are removed for good.',
                    action: 'Delete',
                  );
                  if (!yes || !context.mounted) return;
                  context.pop();
                  await controller.deleteGoal(goal);
              }
            },
          ),
        ],
      ),
      body: PageWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.xl),
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  child: IconTile(
                    goalIcon(goal),
                    color: goalTint(context, goal),
                    size: 52,
                  ),
                ),
                const SizedBox(width: Gap.card),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(goal.area.label, style: context.texts.bodySmall),
                      Text(goal.title, style: context.texts.headlineSmall),
                    ],
                  ),
                ),
              ],
            ),
            if (goal.status == GoalStatus.later) ...[
              const SizedBox(height: Gap.m),
              const Text('Saved for later. It has no daily steps yet.'),
              const SizedBox(height: Gap.card),
              FilledButton.icon(
                onPressed: () {
                  if (!data.canAddGoal) {
                    context.push('/paywall');
                    return;
                  }
                  context.pushReplacement(
                    '/plan',
                    extra: [SetupRequest(resolutionFor(goal), goalId: goal.id)],
                  );
                },
                icon: const Icon(Icons.play_arrow),
                label: const Text('Make my plan'),
              ),
            ] else ...[
              const SectionTitle('My outcome'),
              AppCard(
                padding: const EdgeInsets.all(Gap.m),
                onTap: () => _editOutcome(context, ref, goal),
                child: Row(
                  children: [
                    Icon(Icons.flag_outlined, color: context.colors.primary),
                    const SizedBox(width: Gap.card),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            goal.outcome.isEmpty
                                ? 'What would success look like?'
                                : goal.outcome,
                          ),
                          if (goal.deadline != null)
                            Text(
                              'Target date: '
                              '${DateFormat('d MMM y').format(goal.deadline!)}',
                              style: context.texts.bodySmall,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: Gap.s),
                    Icon(
                      Icons.edit_outlined,
                      size: 20,
                      color: context.colors.textMuted,
                      semanticLabel: 'Edit my outcome',
                    ),
                  ],
                ),
              ),
              SectionTitle(
                project ? 'My tasks' : 'My chosen steps',
                trailing: actions.length < _maxActions
                    ? TextButton.icon(
                        onPressed: () => _add(context, ref, goal),
                        icon: const Icon(Icons.add),
                        label: Text(project ? 'Add task' : 'Add action'),
                      )
                    : null,
              ),
              if (actions.isEmpty)
                const Text('No steps yet. Add one when you are ready.')
              else
                GroupCard(
                  children: [
                    for (final a in actions)
                      InkWell(
                        onTap: () => _edit(context, ref, goal, a),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            Gap.card,
                            Gap.card,
                            Gap.xs,
                            Gap.card,
                          ),
                          child: Row(
                            children: [
                              if (project)
                                Checkbox(
                                  value: planner.isFinished(a),
                                  semanticLabel: 'Complete ${a.title}',
                                  onChanged: (_) =>
                                      _toggleTask(controller, planner, a),
                                )
                              else
                                IconTile(
                                  Icons.repeat,
                                  color: context.colors.accent,
                                  size: 36,
                                ),
                              const SizedBox(width: Gap.card),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      a.title,
                                      style: context.texts.titleSmall,
                                    ),
                                    Text(
                                      [
                                        if (a.minutes != null)
                                          '${a.minutes} min',
                                        scheduleLabel(
                                          a.weekdays,
                                          a.perWeek,
                                          monthly: a.monthly,
                                        ),
                                        if (a.reminderTime != null)
                                          'reminder ${a.reminderTime}',
                                      ].join(' · '),
                                      style: context.texts.bodySmall,
                                    ),
                                    if (a.smallTitle != null)
                                      Text(
                                        'Busy day: ${a.smallTitle}',
                                        style: context.texts.bodySmall,
                                      ),
                                  ],
                                ),
                              ),
                              _actionMenu(context, controller, goal, a, ref),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              if (goal.milestones.isNotEmpty) ...[
                const SectionTitle('Milestones'),
                GroupCard(
                  children: [
                    for (var i = 0; i < goal.milestones.length; i++)
                      CheckboxListTile(
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(goal.milestones[i].title),
                        value: goal.milestones[i].done,
                        onChanged: (_) => controller.toggleMilestone(goal, i),
                      ),
                  ],
                ),
              ],
              if (goal.isActive) ..._schedule(context, data, planner, goal),
              const SectionTitle('My progress'),
              AppCard(
                padding: const EdgeInsets.all(Gap.m),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (goal.kind == GoalKind.target && target != null) ...[
                      LinearProgressIndicator(
                        value: target > 0 ? (total / target).clamp(0, 1) : 0,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(99),
                        backgroundColor: context.colors.border,
                        semanticsLabel: goalFact(planner, goal),
                      ),
                      const SizedBox(height: Gap.xs),
                      Text(
                        total >= target
                            ? 'Target reached.'
                            : '${withUnit(target - total, goal.unit)} to go',
                        style: context.texts.bodySmall,
                      ),
                      const SizedBox(height: Gap.card),
                    ],
                    ResolutionProgress(goal: goal),
                  ],
                ),
              ),
              const SectionTitle('Adjust plan'),
              if (goal.status != GoalStatus.active)
                FilledButton.icon(
                  onPressed: () async {
                    final ok = await controller.setStatus(
                      goal,
                      GoalStatus.active,
                    );
                    if (!ok && context.mounted) context.push('/paywall');
                  },
                  icon: const Icon(Icons.play_arrow),
                  label: Text(
                    goal.status == GoalStatus.paused
                        ? 'Resume resolution'
                        : 'Reopen resolution',
                  ),
                )
              else ...[
                if (!project && actions.isNotEmpty) ...[
                  FilledButton.icon(
                    onPressed: () => _makeEasier(context, actions),
                    icon: const Icon(Icons.tune),
                    label: const Text('Make this easier'),
                  ),
                  const SizedBox(height: Gap.s),
                ],
                OutlinedButton.icon(
                  onPressed: () =>
                      controller.setStatus(goal, GoalStatus.paused),
                  icon: const Icon(Icons.pause),
                  label: const Text('Pause resolution'),
                ),
              ],
              if (!project) ..._history(context, data, planner, goal, actions),
            ],
          ],
        ),
      ),
    );
  }

  Widget _actionMenu(
    BuildContext context,
    AppController controller,
    Goal goal,
    GoalAction a,
    WidgetRef ref,
  ) => IconButton(
    tooltip: 'Options for ${a.title}',
    icon: Icon(Icons.more_vert, color: context.colors.textMuted),
    onPressed: () async {
      final choice = await showActionSheet(
        context,
        title: a.title,
        actions: const [
          SheetAction('edit', Icons.edit_outlined, 'Edit'),
          SheetAction('easier', Icons.spa_outlined, 'Make this easier'),
          SheetAction(
            'delete',
            Icons.delete_outline,
            'Delete',
            destructive: true,
          ),
        ],
      );
      if (choice == null || !context.mounted) return;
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
  );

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
    // Grouped by week, so a long record stays readable.
    final thisWeek = weekStart(data.today);
    final weeks = <String, List<Widget>>{};
    for (var i = 0; i < 14; i++) {
      final day = addDays(data.today, -i);
      if (day.isBefore(goal.startDate)) break;
      final week = !day.isBefore(thisWeek)
          ? 'This week'
          : !day.isBefore(addDays(thisWeek, -7))
          ? 'Last week'
          : 'Earlier';
      for (final a in actions) {
        final log = planner.log(a, day);
        final due =
            a.hasFixedDays &&
            a.weekdays.contains(day.weekday) &&
            (!a.monthly || day.day <= 7);
        // Flexible schedules have no fixed days, so every day can be edited.
        if (log == null && a.hasFixedDays && !due) continue;
        (weeks[week] ??= []).add(
          _HistoryRow(
            goal: goal,
            action: a,
            date: day,
            log: log,
            showAction: actions.length > 1,
          ),
        );
      }
    }
    if (weeks.isEmpty) return const [];
    return [
      const SectionTitle('History'),
      Text(
        'Forgot to record something? Correct it here.',
        style: context.texts.bodySmall,
      ),
      for (final week in weeks.entries) ...[
        Padding(
          padding: const EdgeInsets.only(top: Gap.card, bottom: Gap.s),
          child: Text(
            week.key.toUpperCase(),
            semanticsLabel: week.key,
            style: context.texts.labelMedium?.copyWith(
              color: context.colors.textMuted,
              letterSpacing: 0.8,
            ),
          ),
        ),
        GroupCard(children: week.value),
      ],
    ];
  }
}

class _HistoryRow extends ConsumerWidget {
  const _HistoryRow({
    required this.goal,
    required this.action,
    required this.date,
    required this.log,
    required this.showAction,
  });

  final Goal goal;
  final GoalAction action;
  final DateTime date;
  final ActionLog? log;

  /// Which step it was, only worth saying when there are several.
  final bool showAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(appProvider.select((d) => d.today));
    final controller = ref.read(appProvider.notifier);
    final target =
        goal.kind == GoalKind.target &&
        action.type == TrackingType.targetNumber;
    final label = '${dayLabel(date, today)} · ${action.title}';
    final c = context.colors;
    final (icon, color) = switch (log?.status) {
      LogStatus.done => (Icons.check_circle, c.primary),
      LogStatus.small => (Icons.check_circle_outline, c.primary),
      LogStatus.skipped => (Icons.remove_circle_outline, c.warning),
      LogStatus.moved => (Icons.arrow_circle_right_outlined, c.accent),
      _ => (Icons.circle_outlined, c.textMuted),
    };
    return ListTile(
      contentPadding: const EdgeInsets.only(left: Gap.m, right: Gap.xs),
      leading: Icon(icon, color: color),
      title: Text(dayLabel(date, today)),
      subtitle: Text(
        [
          if (showAction) action.title,
          logSummary(action, log, goal.kind),
        ].join(' · '),
      ),
      trailing: IconButton(
        tooltip: 'Correct $label',
        icon: Icon(Icons.edit_outlined, size: 20, color: c.textMuted),
        onPressed: () async {
          final choice = await showActionSheet(
            context,
            title: 'Correct $label',
            actions: [
              if (!target)
                const SheetAction(
                  'done',
                  Icons.check_circle_outline,
                  'I did it',
                ),
              if (!target)
                const SheetAction('small', Icons.compress, 'Small step'),
              if (action.type == TrackingType.targetNumber)
                const SheetAction('amount', Icons.add, 'Add amount'),
              const SheetAction('clear', Icons.undo, 'Clear'),
            ],
          );
          if (choice == null || !context.mounted) return;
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
      ),
    );
  }
}
