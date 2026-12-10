import 'dart:math' as math;

import '../core/utils/dates.dart';
import '../core/widgets/labels.dart';
import '../models/models.dart';
import 'schedule.dart';
import 'sprint.dart';

/// The facts behind "Review and adjust". Whether the steps were done, whether
/// the result moved, and whether the plan fits are three separate questions;
/// none of them is answered with a score.

enum Felt { easy, fine, difficult }

/// The week worth talking about: early in a week, the one just finished.
DateTime reviewWeek(DateTime today) {
  final start = weekStart(today);
  return today.weekday <= 3 ? addDays(start, -7) : start;
}

/// A resolution begun after [start]'s week is looked at in the current one.
DateTime _weekFor(Planner p, Goal g, DateTime start) =>
    g.startDate.isAfter(addDays(start, 6)) ? weekStart(p.today) : start;

/// "You completed three of four sessions."
String followingPlan(Planner p, Goal g, DateTime start) {
  if (g.kind == GoalKind.project) {
    return '${p.finishedTasks(g)} of '
        '${plural(p.actionsOf(g).length, 'task')} completed.';
  }
  final w = p.goalWeek(g, _weekFor(p, g, start), until: p.today);
  final small = w.small > 0 ? ', plus ${plural(w.small, 'small step')}' : '';
  if (w.planned == 0) {
    return w.showedUp == 0
        ? 'Nothing was due yet.'
        : 'You did ${plural(w.done, 'session')}$small.';
  }
  return 'You completed ${w.done} of ${plural(w.planned, 'session')}$small.';
}

const _noData = 'Log your progress to see the trend.';

double _sum(Iterable<Measurement> m) => m.fold(0, (n, x) => n + x.value);

double _average(List<Measurement> m) => _sum(m) / m.length;

String _hours(double h) => '${formatAmount((h * 2).round() / 2)} h';

/// What the records say about the result itself. Completed steps are never
/// used as evidence that it improved.
String closerToResult(Planner p, Goal g, List<Measurement> records) {
  final weekAgo = addDays(p.today, -6);
  final recent = [
    for (final m in records)
      if (!m.date.isBefore(weekAgo)) m,
  ];
  final earlier = [
    for (final m in records)
      if (m.date.isBefore(weekAgo)) m,
  ];

  String result;
  switch (g.measure) {
    case Measure.screenTime:
      final from =
          g.baseline ?? (earlier.length >= 2 ? _average(earlier) : null);
      if (recent.length < 2 || from == null) {
        result = _noData;
      } else {
        final now = _average(recent);
        final aim = g.limit == null ? '' : ' Your aim is ${_hours(g.limit!)}.';
        result = (from - now).abs() < 0.25
            ? 'Your recorded screen time is about where it started: '
                  '${_hours(now)} a day.$aim'
            : 'Your recorded screen time ${now < from ? 'decreased' : 'rose'} '
                  'from about ${_hours(from)} to ${_hours(now)} a day.$aim';
      }
    case Measure.spending:
      final before = [
        for (final m in earlier)
          if (!m.date.isBefore(addDays(weekAgo, -7))) m,
      ];
      final aim = g.limit == null
          ? ''
          : ' Your weekly limit is ${withUnit(g.limit!, g.unit)}.';
      result = recent.isEmpty
          ? _noData
          : before.isEmpty
          ? 'You recorded ${withUnit(_sum(recent), g.unit)} in the last seven '
                'days. Keep logging to see the trend.$aim'
          : 'You recorded ${withUnit(_sum(recent), g.unit)} in the last seven '
                'days and ${withUnit(_sum(before), g.unit)} the week before.'
                '$aim';
    case Measure.count:
      if (recent.isEmpty) {
        result = _noData;
      } else {
        final aim = g.limit == null
            ? ''
            : ' Your daily limit is ${formatAmount(g.limit!)}.';
        result =
            'You recorded about ${formatAmount((_average(recent) * 10).round() / 10)} '
            'a day over the last seven days.$aim';
      }
    case Measure.savings:
      final total = p.total(g);
      result = total <= 0
          ? _noData
          : g.targetAmount == null
          ? 'You have recorded ${withUnit(total, g.unit)} so far.'
          : 'You have recorded ${withUnit(total, g.unit)} of '
                '${withUnit(g.targetAmount!, g.unit)}.';
    case Measure.selfCheck:
    case Measure.confidence:
    case Measure.reflection:
      if (records.isEmpty) {
        result = _noData;
      } else if (records.length == 1) {
        result =
            'You answered ${records.first.value.round()} of 5. Answer again '
            'later to see a change.';
      } else {
        result =
            'Your latest answer was ${records.last.value.round()} of 5; your '
            'first was ${records.first.value.round()} of 5.';
      }
    case Measure.none:
      result = g.milestones.isEmpty
          ? 'Only your steps are tracked for this one.'
          : '';
  }

  if (g.milestones.isEmpty) return result;
  final done = g.milestones.where((m) => m.done).length;
  return [
    if (result.isNotEmpty) result,
    '$done of ${plural(g.milestones.length, 'milestone')} done.',
  ].join(' ');
}

/// A pattern worth acting on, or null when the plan seems to fit.
String? planPattern(Planner p, Goal g) {
  if (!g.isActive) return null;
  final moved = p.oftenMoved(g);
  if (moved != null) {
    return '"${moved.title}" was often moved. Would another day or time work '
        'better?';
  }
  final s = p.suggestion(addDays(weekStart(p.today), -7), only: g);
  if (s == null) return null;
  return 'Last week you did ${s.did} of ${s.planned} "${s.action.title}". '
      'Would ${plural(s.perWeek, 'session')} a week fit better?';
}

/// A line or two on where things stand and one thing to try. Built from the
/// records, so it never claims more than they show.
List<String> routeVerdict(
  Planner p,
  Map<String, Measurement> measurements,
  Map<String, int> blocked,
) {
  final paced = <(Goal, int)>[];
  for (final g in p.goals) {
    if (!g.isActive) continue;
    final c = Consistency(p, measurements: measurements, only: g);
    final pace = c.stats(c.sprint.start, sprintLength).pace;
    if (pace != null) paced.add((g, pace));
  }
  if (paced.isEmpty) {
    return const [
      'Your route starts with the first day you log. One small step today is '
          'enough.',
    ];
  }
  paced.sort((a, b) => b.$2.compareTo(a.$2));
  final best = paced.first, worst = paced.last;

  final top = blocked.entries.where((e) => e.value > 0).toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final tip =
      planPattern(p, worst.$1) ??
      switch (top.firstOrNull?.key) {
        'Time' => 'On busy days, try the smaller version.',
        'Energy' => 'A two-minute version still counts.',
        'Forgot' => 'A reminder at the same time each day can help.',
        'Travel' => 'Choose a version you can do anywhere.',
        _ =>
          worst.$2 >= 80
              ? 'Keep the plan as it is.'
              : 'Try fewer days or a shorter session.',
      };

  if (best.$2 == worst.$2) {
    return ['You have met ${best.$2}% of your due days.', tip];
  }
  return [
    'Strongest: "${best.$1.title}", ${best.$2}% of due days.',
    'Needs care: "${worst.$1.title}", ${worst.$2}%.',
    tip,
  ];
}

/// One action and the change proposed for it, if any.
class Change {
  const Change(this.goal, this.action, {this.perWeek, this.minutes});

  final Goal goal;
  final GoalAction action;
  final int? perWeek;
  final int? minutes;

  bool get hasChange => perWeek != null || minutes != null;
}

/// At most one lighter proposal for each resolution, worked out without AI
/// from what was done and how it felt.
Change? reviewChange(Planner p, Goal g, DateTime start, Felt? felt) {
  if (!g.isActive || g.kind == GoalKind.project) return null;
  final week = _weekFor(p, g, start);
  GoalAction? pick;
  var gap = -1;
  var did = 0;
  for (final a in p.actionsOf(g)) {
    if (a.monthly) continue;
    final w = p.week(g, a, week, until: p.today);
    final missing = w.planned - w.showedUp;
    // The one furthest from its plan; ties go to the most demanding.
    if (missing > gap ||
        (missing == gap && a.timesPerWeek > (pick?.timesPerWeek ?? 0))) {
      pick = a;
      gap = missing;
      did = w.showedUp;
    }
  }
  if (pick == null) return null;
  final needsLess = felt == Felt.difficult || (gap >= 2 && felt != Felt.easy);
  if (!needsLess) return Change(g, pick);

  final times = pick.timesPerWeek;
  if (times > 1) {
    // With nothing recorded, halve rather than drop to the bare minimum.
    var next = did > 0
        ? math.max(1, math.min(did + 1, times - 1))
        : (times / 2).ceil();
    if (times >= 5) next = math.min(next, 3);
    return Change(g, pick, perWeek: next);
  }
  final minutes = pick.minutes;
  if (minutes != null && minutes > 5) {
    return Change(g, pick, minutes: math.max(5, minutes ~/ 2));
  }
  return Change(g, pick);
}
