import 'dart:math' as math;

import '../core/utils/dates.dart';
import '../models/models.dart';
import 'schedule.dart';

/// Consistency over a run of days: what the heatmap, streak and pace show.
/// It measures following the plan, never whether the result improved.

const sprintLength = 30;

/// Marks a record that made up for the day before.
const recoveredNote = 'recovered';

enum DayMark {
  completed,

  /// Made up the next day, or the first day back after a miss.
  recovered,
  missed,

  /// Nothing was due: never counts against anyone.
  rest,

  /// Today, with nothing recorded yet.
  pending,
  upcoming,
}

enum Pace {
  onTrack('On Track'),
  needsFocus('Needs Focus'),
  offRoute('Off Route');

  const Pace(this.label);
  final String label;

  static Pace of(int percent) => percent >= 80
      ? onTrack
      : percent >= 60
      ? needsFocus
      : offRoute;
}

/// The 30-day block [today] falls in, counted from [start] of the first one.
class Sprint {
  const Sprint(this.start, this.day);

  factory Sprint.at(DateTime anchor, DateTime today) {
    final n = math.max(0, daysBetween(anchor, today));
    return Sprint(
      addDays(anchor, n - n % sprintLength),
      n % sprintLength + 1,
    );
  }

  final DateTime start;

  /// 1 to 30.
  final int day;
}

class SprintStats {
  const SprintStats({
    required this.marks,
    required this.met,
    required this.due,
    required this.bounceBacks,
    required this.pace,
    required this.projected,
    required this.trend,
  });

  /// One per day of the range, in order.
  final List<DayMark> marks;
  final int met;

  /// Days that were due so far: met plus missed.
  final int due;
  final int bounceBacks;

  /// Percent of due days met, or null before any day was due.
  final int? pace;

  /// Pace at the end of the range if the last seven due days repeat.
  final int? projected;

  /// Running pace after each due day, 0 to 1.
  final List<double> trend;
}

/// What got in the way in [today]'s week, from skip reasons and the check-in.
Map<String, int> hurdles(
  Iterable<ActionLog> logs,
  Map<String, List<String>> blockers,
  DateTime today,
) {
  const names = {
    'No time': 'Time',
    'Too tired': 'Energy',
    'Low energy': 'Energy',
    'Forgot': 'Forgot',
    'Traveled': 'Travel',
  };
  final monday = weekStart(today);
  final counts = {'Time': 0, 'Energy': 0, 'Forgot': 0};
  void add(String? reason) {
    final name = names[reason];
    if (name != null) counts[name] = (counts[name] ?? 0) + 1;
  }

  for (final l in logs) {
    if (l.status == LogStatus.skipped &&
        !l.date.isBefore(monday) &&
        l.date.isBefore(addDays(monday, 7))) {
      add(l.note);
    }
  }
  blockers[dateKey(monday)]?.forEach(add);
  return counts;
}

/// Every active resolution together, or just [only].
class Consistency {
  Consistency(this.planner, {this.measurements = const {}, Goal? only})
    : goals = only != null
          ? [only]
          : [
              for (final g in planner.goals)
                if (g.isActive) g,
            ];

  final Planner planner;
  final Map<String, Measurement> measurements;
  final List<Goal> goals;

  DateTime get today => planner.today;

  /// The day the first of these started.
  DateTime get anchor => goals.fold(
    today,
    (first, g) => g.startDate.isBefore(first) ? g.startDate : first,
  );

  Sprint get sprint => Sprint.at(anchor, today);

  bool _due(DateTime date) => goals.any(
    (g) => planner.actionsOf(g).any((a) => planner.isDue(g, a, date)),
  );

  /// A daily number kept at or under the person's own limit.
  bool _withinLimit(Goal g, DateTime date) {
    if (g.limit == null || !g.measure.hasDailyLimit) return false;
    final m = measurements[Measurement.keyFor(g.id, date)];
    return m != null && m.value <= g.limit!;
  }

  /// Marks for [length] days from [start].
  List<DayMark> marks(DateTime start, int length) {
    final first = anchor;
    final out = <DayMark>[];
    // Walk from the very beginning so a bounce-back can see the day before.
    var missedBefore = false;
    var day = first.isBefore(start) ? first : start;
    final end = addDays(start, length);
    while (day.isBefore(end)) {
      final mark = _mark(day, first, missedBefore);
      if (mark == DayMark.missed) missedBefore = true;
      if (mark == DayMark.completed || mark == DayMark.recovered) {
        missedBefore = false;
      }
      if (!day.isBefore(start)) out.add(mark);
      day = addDays(day, 1);
    }
    return out;
  }

  DayMark _mark(DateTime day, DateTime first, bool missedBefore) {
    if (day.isAfter(today)) return DayMark.upcoming;
    if (day.isBefore(first) || goals.isEmpty) return DayMark.rest;
    var showed = false;
    for (final g in goals) {
      if (_withinLimit(g, day)) showed = true;
      for (final a in planner.actionsOf(g)) {
        final log = planner.log(a, day);
        if (log == null || !log.showedUp) continue;
        if (log.note == recoveredNote) return DayMark.recovered;
        showed = true;
      }
    }
    if (showed) return missedBefore ? DayMark.recovered : DayMark.completed;
    if (!_due(day)) return DayMark.rest;
    return day == today ? DayMark.pending : DayMark.missed;
  }

  SprintStats stats(DateTime start, int length) {
    final list = marks(start, length);
    var met = 0, missed = 0, back = 0, left = 0;
    final trend = <double>[];
    final recent = <bool>[];
    for (var i = 0; i < list.length; i++) {
      switch (list[i]) {
        case DayMark.completed || DayMark.recovered:
          met++;
          if (list[i] == DayMark.recovered) back++;
          recent.add(true);
          trend.add(met / (met + missed));
        case DayMark.missed:
          missed++;
          recent.add(false);
          trend.add(met / (met + missed));
        case DayMark.pending:
          left++;
        case DayMark.upcoming:
          if (_due(addDays(start, i))) left++;
        case DayMark.rest:
          break;
      }
    }
    final due = met + missed;
    final last = recent.length > 7 ? recent.sublist(recent.length - 7) : recent;
    return SprintStats(
      marks: list,
      met: met,
      due: due,
      bounceBacks: back,
      pace: due == 0 ? null : (met * 100 / due).round(),
      projected: due == 0
          ? null
          : ((met + left * last.where((x) => x).length / last.length) *
                    100 /
                    (due + left))
                .round(),
      trend: trend,
    );
  }

  /// Days with something done, since the first of these started.
  int get kept {
    final first = anchor;
    return marks(first, daysBetween(first, today) + 1)
        .where((m) => m == DayMark.completed || m == DayMark.recovered)
        .length;
  }

  /// Days in a row with something done. Rest days neither add nor break it.
  int get streak {
    final first = anchor;
    final list = marks(first, daysBetween(first, today) + 1);
    var n = 0;
    for (final mark in list.reversed) {
      if (mark == DayMark.missed) break;
      if (mark == DayMark.completed || mark == DayMark.recovered) n++;
    }
    return n;
  }
}
