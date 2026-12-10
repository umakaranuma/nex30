import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/utils/dates.dart';
import '../../domain/schedule.dart';
import '../../models/models.dart';

/// Plain wording for facts shown in several places.

String formatAmount(double v) {
  final whole = v.floor() == v;
  final text = whole ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
  final parts = text.split('.');
  final grouped = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return parts.length > 1 ? '$grouped.${parts[1]}' : grouped;
}

/// "LKR 8,000", "12 books".
String withUnit(double v, String unit) {
  if (unit.isEmpty) return formatAmount(v);
  final currency =
      unit.length == 3 && unit == unit.toUpperCase() || unit == r'$';
  return currency ? '$unit ${formatAmount(v)}' : '${formatAmount(v)} $unit';
}

String plural(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : many ?? '${one}s'}';

const _words = ['', 'one', 'two', 'three', 'four', 'five', 'six', 'seven'];

String numberWord(int n) => n > 0 && n < _words.length ? _words[n] : '$n';

const weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "every day", "Mon, Wed, Fri", "three days a week".
String scheduleLabel(List<int> weekdays, int perWeek) {
  if (weekdays.length == 7 || (weekdays.isEmpty && perWeek >= 7)) {
    return 'every day';
  }
  if (weekdays.isNotEmpty) {
    return [
      for (final d in [...weekdays]..sort()) weekdayNames[d - 1],
    ].join(', ');
  }
  return perWeek == 1 ? 'once a week' : '${numberWord(perWeek)} days a week';
}

/// "Speak about your day for 10 minutes, three days a week."
String planSentence(ActionDraft d, GoalKind kind) {
  final amount = switch (d.type) {
    TrackingType.duration => ' for ${plural(d.target.round(), 'minute')}',
    TrackingType.targetNumber when kind != GoalKind.target =>
      ': ${withUnit(d.target, d.unit)}',
    _ => '',
  };
  return '${d.title}$amount, ${scheduleLabel(d.weekdays, d.perWeek)}.';
}

/// "Today", "Yesterday", "Tue 14 Jan".
String dayLabel(DateTime day, DateTime today) =>
    switch (daysBetween(today, day)) {
      0 => 'Today',
      -1 => 'Yesterday',
      1 => 'Tomorrow',
      _ => DateFormat('EEE d MMM').format(day),
    };

/// What one log says happened, never rounded up.
String logSummary(GoalAction a, ActionLog? log, GoalKind kind) {
  if (log == null) return 'Nothing recorded';
  final effort = switch (a.type) {
    TrackingType.duration => plural(log.value.round(), 'minute'),
    TrackingType.targetNumber => withUnit(log.value, a.unit),
    TrackingType.subTasks =>
      '${log.doneSubTasks.length} of ${a.subTasks.length} steps',
    TrackingType.yesNo => '',
  };
  final detail = effort.isEmpty ? '' : ' — $effort';
  return switch (log.status) {
    LogStatus.done => kind == GoalKind.target ? 'Added $effort' : 'Done$detail',
    LogStatus.small => 'Small step completed${log.value > 0 ? detail : ''}',
    LogStatus.skipped => log.note == null ? 'Skipped' : 'Skipped: ${log.note}',
    LogStatus.moved =>
      'Moved to ${DateFormat('EEE d MMM').format(log.movedTo!)}',
    LogStatus.open =>
      log.value > 0 || log.doneSubTasks.isNotEmpty
          ? 'Partly done$detail'
          : 'Nothing recorded',
  };
}

/// The one line that says where a goal stands.
String goalFact(Planner p, Goal g) {
  switch (g.kind) {
    case GoalKind.target:
      return '${withUnit(p.total(g), g.unit)} of '
          '${withUnit(g.targetAmount ?? 0, g.unit)}';
    case GoalKind.project:
      final next = p.nextTask(g);
      return next == null ? 'All tasks completed' : 'Next: ${next.title}';
    case GoalKind.routine:
      var done = 0, small = 0, planned = 0;
      for (final a in p.actionsOf(g)) {
        final w = p.week(g, a, weekStart(p.today));
        done += w.done;
        small += w.small;
        planned += w.planned;
      }
      return [
        '$done of ${plural(planned, 'session')} this week',
        if (small > 0) plural(small, 'small step'),
      ].join(' · ');
  }
}

IconData goalIcon(Goal g) => switch (g.category) {
  'Learning' => Icons.menu_book_outlined,
  'Fitness' => Icons.directions_walk,
  'Health' => Icons.favorite_outline,
  'Mind' => Icons.self_improvement,
  'Money' => Icons.savings_outlined,
  'Work' => Icons.work_outline,
  'Home' => Icons.home_outlined,
  _ => switch (g.kind) {
    GoalKind.routine => Icons.repeat,
    GoalKind.target => Icons.trending_up,
    GoalKind.project => Icons.checklist,
  },
};
