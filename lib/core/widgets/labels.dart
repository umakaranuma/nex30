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

/// "08:05", from anything with an hour and a minute.
String clockText(dynamic time) =>
    '${(time.hour as int).toString().padLeft(2, '0')}:'
    '${(time.minute as int).toString().padLeft(2, '0')}';

/// "every day", "Mon, Wed, Fri", "three days a week".
String scheduleLabel(List<int> weekdays, int perWeek, {bool monthly = false}) {
  if (monthly) return 'once a month';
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
  return '${d.title}$amount, ${scheduleLabel(d.weekdays, d.perWeek, monthly: d.monthly)}.';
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
    LogStatus.done =>
      kind == GoalKind.target && a.type == TrackingType.targetNumber
          ? 'Added $effort'
          : 'Done$detail',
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

/// "Learning" shows a book emoji, and so on.
String goalEmoji(Goal g) => g.area.emoji;

/// "About 25 minutes": only what the steps say they take.
int minutesFor(Iterable<GoalAction> actions) =>
    actions.fold(0, (n, a) => n + (a.minutes ?? 0));

/// "2 daily actions · 1 weekly review", so the size of a plan is clear.
String planSize(List<ActionDraft> actions) {
  var daily = 0, weekly = 0, monthly = 0;
  for (final a in actions) {
    if (a.monthly) {
      monthly++;
    } else if (a.weekdays.length >= 5 ||
        (a.weekdays.isEmpty && a.perWeek >= 5)) {
      daily++;
    } else {
      weekly++;
    }
  }
  return [
    if (daily > 0) plural(daily, 'daily action'),
    if (weekly > 0) plural(weekly, 'weekly action'),
    if (monthly > 0) plural(monthly, 'monthly action'),
  ].join(' · ');
}

/// The one thing worth knowing about a resolution today: the next milestone,
/// the next weekly or monthly moment, or where it stands.
String goalNote(Planner p, Goal g) {
  final milestone = g.nextMilestone;
  if (milestone != null) return 'Next milestone: ${milestone.title}';
  for (final a in p.actionsOf(g)) {
    if (!a.monthly && a.timesPerWeek > 2) continue;
    if (g.kind == GoalKind.project) break;
    final day = p.nextDate(g, a);
    if (day == null) continue;
    final when = switch (daysBetween(p.today, day)) {
      0 => 'today',
      1 => 'tomorrow',
      < 7 => 'on ${DateFormat('EEEE').format(day)}',
      _ => 'on ${DateFormat('d MMM').format(day)}',
    };
    return '${a.title} $when';
  }
  final limit = g.limit;
  if (p.actionsOf(g).isEmpty && g.measure.hasDailyLimit && limit != null) {
    final unit = g.measure == Measure.screenTime ? ' h' : '';
    return 'Stay at or under ${formatAmount(limit)}$unit a day';
  }
  return p.actionsOf(g).isEmpty ? 'No actions yet' : goalFact(p, g);
}
