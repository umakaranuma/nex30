import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../domain/schedule.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import 'today_sheets.dart';

/// Everything recorded for one step: this week day by day, the weeks before,
/// and each entry. Opened by tapping the step on Today.
Future<void> showStepDetails(BuildContext context, DayItem item) async {
  final open = await showAppSheet<bool>(
    context,
    (_) => _StepDetails(goalId: item.goal.id, actionId: item.action.id),
  );
  if (open == true && context.mounted) openGoal(context, item.goal.id);
}

class _StepDetails extends ConsumerWidget {
  const _StepDetails({required this.goalId, required this.actionId});

  final String goalId;
  final String actionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appProvider);
    final goal = data.goal(goalId);
    final planner = data.planner;
    final action = goal == null
        ? null
        : planner.actionsOf(goal).where((a) => a.id == actionId).firstOrNull;
    if (goal == null || action == null) return const SizedBox.shrink();

    // The same reach as the Progress screen, and never before the start.
    final reach = data.isPro
        ? AppConfig.proHistoryWeeks
        : AppConfig.freeHistoryWeeks;
    final thisWeek = weekStart(data.today);
    final weeks = [
      for (var i = 0; i < reach; i++)
        if (!addDays(thisWeek, -7 * i).isBefore(weekStart(goal.startDate)))
          addDays(thisWeek, -7 * i),
    ];
    final from = weeks.isEmpty ? thisWeek : weeks.last;
    final records =
        planner
            .logsOf(action)
            .where(
              (l) =>
                  !l.date.isBefore(from) &&
                  (l.hasEffort ||
                      l.status == LogStatus.skipped ||
                      l.status == LogStatus.moved ||
                      l.note != null),
            )
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    final c = context.colors;
    final project = goal.kind == GoalKind.project;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(action.title, style: context.texts.titleLarge),
        const SizedBox(height: Gap.xs),
        Text(
          [
            goal.title,
            if (action.minutes != null) '${action.minutes} min',
            if (!project)
              scheduleLabel(
                action.weekdays,
                action.perWeek,
                monthly: action.monthly,
              ),
            if (action.reminderTime != null) 'reminder ${action.reminderTime}',
          ].join(' · '),
          style: context.texts.bodySmall,
        ),
        if (goal.kind == GoalKind.target) ...[
          const SizedBox(height: Gap.s),
          Text(goalFact(planner, goal), style: context.texts.titleMedium),
        ],
        const SectionTitle('This week'),
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: _Day(
                  date: addDays(thisWeek, i),
                  today: data.today,
                  action: action,
                  log: planner.log(action, addDays(thisWeek, i)),
                ),
              ),
          ],
        ),
        if (!project) ...[
          const SectionTitle('Week by week'),
          for (final start in weeks)
            _Week(
              label: start == thisWeek
                  ? 'This week'
                  : start == addDays(thisWeek, -7)
                  ? 'Last week'
                  : 'From ${dayLabel(start, data.today)}',
              count: planner.week(goal, action, start),
              unit: action.type == TrackingType.duration ? 'min' : action.unit,
            ),
        ],
        const SectionTitle('Your records'),
        if (records.isEmpty)
          Text('Nothing recorded yet.', style: context.texts.bodySmall)
        else
          for (final log in records)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Gap.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(_mark(log).$1, size: 20, color: c.primary),
                  const SizedBox(width: Gap.card),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dayLabel(log.date, data.today),
                          style: context.texts.titleSmall,
                        ),
                        Text(
                          [
                            logSummary(action, log, goal.kind),
                            // A skip already carries its reason.
                            if (log.status != LogStatus.skipped) ?log.note,
                          ].join(' · '),
                          style: context.texts.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        const SizedBox(height: Gap.m),
        OutlinedButton.icon(
          onPressed: () => Navigator.pop(context, true),
          icon: const Icon(Icons.edit_calendar_outlined),
          label: const Text('Edit or correct'),
        ),
      ],
    );
  }
}

/// The picture and spoken word for what a day holds.
(IconData, String) _mark(ActionLog? log) => switch (log?.status) {
  LogStatus.done => (Icons.check_circle, 'done'),
  LogStatus.small => (Icons.check_circle_outline, 'small step'),
  LogStatus.skipped => (Icons.remove_circle_outline, 'skipped'),
  LogStatus.moved => (Icons.arrow_circle_right_outlined, 'moved'),
  _ when log?.hasEffort ?? false => (Icons.timelapse, 'partly done'),
  _ => (Icons.circle_outlined, 'nothing recorded'),
};

class _Day extends StatelessWidget {
  const _Day({
    required this.date,
    required this.today,
    required this.action,
    required this.log,
  });

  final DateTime date;
  final DateTime today;
  final GoalAction action;
  final ActionLog? log;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (icon, word) = _mark(log);
    final isToday = date == today;
    final empty = icon == Icons.circle_outlined;
    return Semantics(
      label: '${dayLabel(date, today)}: $word',
      excludeSemantics: true,
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              weekdayNames[date.weekday - 1],
              style: context.texts.labelMedium?.copyWith(
                color: isToday ? c.primary : c.textMuted,
              ),
            ),
          ),
          const SizedBox(height: Gap.xs),
          Icon(icon, size: 26, color: !empty || isToday ? c.primary : c.border),
        ],
      ),
    );
  }
}

class _Week extends StatelessWidget {
  const _Week({required this.label, required this.count, required this.unit});

  final String label;
  final WeekCount count;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final planned = count.planned;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(label)),
              Flexible(
                child: Text(
                  [
                    planned > 0
                        ? '${count.done} of $planned done'
                        : '${count.done} done',
                    if (count.small > 0) plural(count.small, 'small step'),
                    if (count.amount > 0) withUnit(count.amount, unit),
                  ].join(' · '),
                  textAlign: TextAlign.end,
                  style: context.texts.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: Gap.xs),
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: planned > 0
                  ? (count.showedUp / planned).clamp(0, 1).toDouble()
                  : 0,
              minHeight: 6,
              borderRadius: BorderRadius.circular(99),
              backgroundColor: c.border,
            ),
          ),
        ],
      ),
    );
  }
}
