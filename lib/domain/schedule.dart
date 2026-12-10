import 'dart:math' as math;

import '../core/utils/dates.dart';
import '../models/models.dart';

/// One action on one day, ready to show.
class DayItem {
  const DayItem(this.goal, this.action, this.date, this.log);

  final Goal goal;
  final GoalAction action;
  final DateTime date;
  final ActionLog? log;

  /// Finished or done as a smaller step.
  bool get completed => log?.showedUp ?? false;
  bool get skipped => log?.status == LogStatus.skipped;
}

/// What one action amounted to in one week. Counts only, no scores.
class WeekCount {
  const WeekCount({
    required this.planned,
    required this.done,
    required this.small,
    required this.amount,
  });

  final int planned;
  final int done;
  final int small;

  /// Sum of recorded values: minutes, counts or money.
  final double amount;

  int get showedUp => done + small;
}

/// A lighter schedule proposed from last week's facts.
class Suggestion {
  const Suggestion(
    this.goal,
    this.action,
    this.planned,
    this.did,
    this.perWeek,
  );

  final Goal goal;
  final GoalAction action;
  final int planned;
  final int did;
  final int perWeek;
}

DateTime weekStart(DateTime d) => addDays(dateOnly(d), 1 - d.weekday);

/// All scheduling and progress rules. Pure Dart, so it is easy to test.
class Planner {
  Planner({
    required this.goals,
    required this.actions,
    required this.logs,
    required DateTime today,
  }) : today = dateOnly(today);

  final List<Goal> goals;
  final List<GoalAction> actions;

  /// Keyed by `actionId|yyyy-MM-dd`.
  final Map<String, ActionLog> logs;
  final DateTime today;

  late final Map<String, List<ActionLog>> _byAction = () {
    final map = <String, List<ActionLog>>{};
    for (final l in logs.values) {
      (map[l.actionId] ??= []).add(l);
    }
    return map;
  }();

  List<ActionLog> logsOf(GoalAction a) => _byAction[a.id] ?? const [];

  ActionLog? log(GoalAction a, DateTime date) =>
      logs[ActionLog.keyFor(a.id, date)];

  List<GoalAction> actionsOf(Goal g) =>
      actions.where((a) => a.goalId == g.id).toList()
        ..sort((a, b) => a.position.compareTo(b.position));

  // ------------------------------------------------------------ progress ----

  /// Total recorded towards a target goal.
  double total(Goal g) {
    var sum = 0.0;
    for (final a in actionsOf(g)) {
      for (final l in logsOf(a)) {
        sum += l.value;
      }
    }
    return sum;
  }

  /// A one-off project task counts as finished once any day marks it done.
  bool isFinished(GoalAction a) => logsOf(a).any((l) => l.isDone);

  /// The next unfinished task of a project.
  GoalAction? nextTask(Goal g) =>
      actionsOf(g).where((a) => !isFinished(a)).firstOrNull;

  int finishedTasks(Goal g) => actionsOf(g).where(isFinished).length;

  bool reached(Goal g) => switch (g.kind) {
    GoalKind.target => total(g) >= (g.targetAmount ?? double.infinity),
    GoalKind.project => actionsOf(g).isNotEmpty && nextTask(g) == null,
    GoalKind.routine => false,
  };

  // ---------------------------------------------------------- scheduling ----

  /// A fixed day; a monthly action only on the first such day of the month.
  bool _fallsOn(GoalAction a, DateTime date) =>
      a.weekdays.contains(date.weekday) && (!a.monthly || date.day <= 7);

  bool _movedHere(GoalAction a, DateTime date) =>
      logsOf(a).any((l) => l.status == LogStatus.moved && l.movedTo == date);

  int _showedUpBetween(GoalAction a, DateTime from, DateTime to) => logsOf(a)
      .where((l) => l.showedUp && !l.date.isBefore(from) && l.date.isBefore(to))
      .length;

  /// Whether [a] was expected on [date]: a fixed day, or an every-day step.
  /// A "three times a week" step is never due on any one day, so its rest days
  /// are never counted as missed.
  bool isDue(Goal g, GoalAction a, DateTime date) {
    if (g.kind == GoalKind.project) return false;
    if (date.isBefore(g.startDate) || date.isBefore(a.scheduledFrom)) {
      return false;
    }
    if (log(a, date)?.status == LogStatus.moved) return false;
    if (_movedHere(a, date)) return true;
    return a.hasFixedDays ? _fallsOn(a, date) : a.perWeek >= 7;
  }

  /// Whether [a] belongs on [date]'s list.
  bool isPlanned(Goal g, GoalAction a, DateTime date) {
    final entry = log(a, date);
    if (entry != null &&
        (entry.hasEffort || entry.status == LogStatus.skipped)) {
      return true;
    }
    if (entry?.status == LogStatus.moved) return false;
    if (!g.isActive || date.isBefore(g.startDate)) return false;
    if (_movedHere(a, date)) return true;
    if (date.isBefore(a.scheduledFrom)) return false;
    if (g.kind == GoalKind.project) {
      if (isFinished(a) || nextTask(g)?.id != a.id) return false;
      // One task a day: finishing it does not put the next one on today.
      if (actionsOf(g).any((o) => log(o, date)?.isDone ?? false)) return false;
    }
    if (g.kind == GoalKind.target && reached(g)) return false;
    if (a.hasFixedDays) return _fallsOn(a, date);
    // Flexible: offer it until the week's count is met.
    return _showedUpBetween(a, weekStart(date), date) < a.perWeek;
  }

  List<DayItem> itemsOn(DateTime date) {
    final items = <DayItem>[];
    for (final g in goals) {
      for (final a in actionsOf(g)) {
        if (isPlanned(g, a, date)) {
          items.add(DayItem(g, a, date, log(a, date)));
        }
      }
    }
    return items;
  }

  /// Yesterday's fixed-day actions with nothing recorded. Only yesterday, so
  /// a hard week never turns into a pile of overdue items.
  List<DayItem> missedYesterday() {
    final day = addDays(today, -1);
    return [
      for (final g in goals)
        if (g.isActive && g.kind != GoalKind.project && !reached(g))
          for (final a in actionsOf(g))
            if (log(a, day) == null &&
                !day.isBefore(a.scheduledFrom) &&
                !day.isBefore(g.startDate) &&
                (_fallsOn(a, day) || _movedHere(a, day)))
              DayItem(g, a, day, null),
    ];
  }

  /// Days an action can move to in the coming week. With fixed weekdays, only
  /// days where it is not already planned.
  List<DateTime> movableTo(Goal g, GoalAction a, DateTime from) => [
    for (var i = 1; i <= 7; i++)
      if (!a.hasFixedDays || !isPlanned(g, a, addDays(from, i)))
        addDays(from, i),
  ];

  /// Goals with no recorded effort for [days] days. Used to offer help
  /// continuing, never to judge.
  List<Goal> quietGoals({int days = 4}) {
    final cutoff = addDays(today, -days);
    return [
      for (final g in goals)
        if (g.isActive && !reached(g))
          if (actionsOf(g).isNotEmpty &&
              actionsOf(g).every(
                (a) =>
                    !a.scheduledFrom.isAfter(cutoff) &&
                    !logsOf(
                      a,
                    ).any((l) => l.hasEffort && l.date.isAfter(cutoff)),
              ))
            g,
    ];
  }

  // -------------------------------------------------------------- weekly ----

  /// [until] counts only the days up to then, so the rest of a running week
  /// is not reported as undone.
  WeekCount week(Goal g, GoalAction a, DateTime start, {DateTime? until}) {
    var end = addDays(start, 7);
    if (until != null && addDays(until, 1).isBefore(end)) {
      end = addDays(until, 1);
    }
    var done = 0, small = 0;
    var amount = 0.0;
    for (final l in logsOf(a)) {
      if (l.date.isBefore(start) || !l.date.isBefore(end)) continue;
      if (l.status == LogStatus.done) done++;
      if (l.status == LogStatus.small) small++;
      amount += l.value;
    }
    // Only days the current plan covered count, so a goal started mid-week or
    // a plan changed today is not measured against days it did not exist.
    final from = a.scheduledFrom.isAfter(g.startDate)
        ? a.scheduledFrom
        : g.startDate;
    var planned = 0;
    if (a.hasFixedDays) {
      for (var d = start; d.isBefore(end); d = addDays(d, 1)) {
        if (!d.isBefore(from) && _fallsOn(a, d)) planned++;
      }
    } else {
      planned = math.min(a.perWeek, daysBetween(from, end).clamp(0, 7));
    }
    return WeekCount(
      planned: planned,
      done: done,
      small: small,
      amount: amount,
    );
  }

  /// Weeks in a row with at least one session. This week only adds to it.
  int activeWeeks(Goal g) {
    bool active(DateTime start) =>
        actionsOf(g).any((a) => week(g, a, start).showedUp > 0);
    var start = weekStart(today);
    var n = active(start) ? 1 : 0;
    start = addDays(start, -7);
    while (!start.isBefore(weekStart(g.startDate)) && active(start)) {
      n++;
      start = addDays(start, -7);
    }
    return n;
  }

  /// The next day [a] is on the list, looking up to five weeks ahead.
  DateTime? nextDate(Goal g, GoalAction a) {
    for (var i = 0; i <= 35; i++) {
      final day = addDays(today, i);
      if (isPlanned(g, a, day)) return day;
    }
    return null;
  }

  /// Sessions planned and done across a resolution in one week.
  WeekCount goalWeek(Goal g, DateTime start, {DateTime? until}) {
    var planned = 0, done = 0, small = 0;
    var amount = 0.0;
    for (final a in actionsOf(g)) {
      final w = week(g, a, start, until: until);
      planned += w.planned;
      done += w.done;
      small += w.small;
      amount += w.amount;
    }
    return WeekCount(
      planned: planned,
      done: done,
      small: small,
      amount: amount,
    );
  }

  /// An action that was moved twice or more in the last two weeks: a sign its
  /// day or time does not fit.
  GoalAction? oftenMoved(Goal g) {
    final cutoff = addDays(today, -14);
    return actionsOf(g)
        .where(
          (a) =>
              logsOf(a)
                  .where(
                    (l) =>
                        l.status == LogStatus.moved && l.date.isAfter(cutoff),
                  )
                  .length >=
              2,
        )
        .firstOrNull;
  }

  /// At most one proposal: the routine furthest from its own plan. [only]
  /// looks at a single resolution.
  Suggestion? suggestion(DateTime start, {Goal? only}) {
    Suggestion? worst;
    for (final g in only == null ? goals : [only]) {
      if (!g.isActive || g.kind == GoalKind.project) continue;
      for (final a in actionsOf(g)) {
        final w = week(g, a, start);
        // Not worth mentioning unless two or more sessions were left over.
        if (w.planned - w.showedUp < 2) continue;
        final next = math.max(1, w.showedUp + 1);
        if (next >= a.timesPerWeek) continue;
        if (worst == null ||
            w.planned - w.showedUp > worst.planned - worst.did) {
          worst = Suggestion(g, a, w.planned, w.showedUp, next);
        }
      }
    }
    return worst;
  }
}

/// [count] weekdays kept from [days], spread out as evenly as possible.
List<int> thinDays(List<int> days, int count) {
  if (count >= days.length) return days;
  final sorted = [...days]..sort();
  return [for (var i = 0; i < count; i++) sorted[i * sorted.length ~/ count]];
}
