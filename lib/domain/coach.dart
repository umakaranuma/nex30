import 'dart:math' as math;

import '../core/utils/dates.dart';
import '../models/models.dart';
import 'catalog.dart';
import 'review.dart';
import 'schedule.dart';
import 'sprint.dart';

/// Where one resolution stands over last week and this one. The status comes
/// from the records alone, so it is the same with or without AI.
class GoalCheck {
  const GoalCheck({
    required this.goal,
    required this.planned,
    required this.did,
    required this.tip,
    this.suggestion,
  });

  final Goal goal;
  final int planned;
  final int did;

  /// The one thing to try, from the records.
  final String tip;

  /// A lighter schedule the person can accept.
  final Suggestion? suggestion;

  /// Null until something has been due, and for projects, which are counted
  /// in tasks rather than sessions.
  int? get percent => goal.kind == GoalKind.project || planned == 0
      ? null
      : math.min(100, (did * 100 / planned).round());

  Pace? get pace => percent == null ? null : Pace.of(percent!);
}

GoalCheck checkGoal(Planner p, Goal g) {
  final start = weekStart(p.today);
  var planned = 0, did = 0;
  for (final a in p.actionsOf(g)) {
    final last = p.week(g, a, addDays(start, -7));
    // Today's work counts for you, but today is not yet counted as due.
    final now = p.week(g, a, start, until: p.today);
    planned += last.planned + _dueSoFar(p, g, a, start);
    did += last.showedUp + now.showedUp;
  }
  final percent = planned == 0 ? null : (did * 100 / planned).round();

  return GoalCheck(
    goal: g,
    planned: planned,
    did: did,
    suggestion: p.suggestion(addDays(start, -7), only: g),
    tip:
        planPattern(p, g) ??
        (g.kind == GoalKind.project
            ? '${p.finishedTasks(g)} of ${p.actionsOf(g).length} tasks done. '
                  'Keep the next one small.'
            : percent == null
            ? 'Log a few days and a check will appear here.'
            : percent >= 80
            ? 'This plan fits. Keep it as it is.'
            : percent >= 60
            ? 'On busy days, use the smaller version.'
            : 'Try fewer days or a shorter session.'),
  );
}

/// How many sessions of [a] this week has called for before today.
int _dueSoFar(Planner p, Goal g, GoalAction a, DateTime start) {
  var from = a.scheduledFrom.isAfter(g.startDate)
      ? a.scheduledFrom
      : g.startDate;
  if (from.isBefore(start)) from = start;
  final days = daysBetween(from, p.today);
  if (days <= 0) return 0;
  if (a.hasFixedDays) {
    return p.week(g, a, start, until: addDays(p.today, -1)).planned;
  }
  // "Three a week" is spread over the week, not owed on Monday.
  return a.perWeek * days ~/ 7;
}

/// One or two sentences on how the resolutions compare.
String standing(List<GoalCheck> checks) {
  final judged = [
    for (final c in checks)
      if (c.percent != null) c,
  ]..sort((a, b) => b.percent!.compareTo(a.percent!));
  if (judged.isEmpty) {
    return 'Your route starts with the first day you log. One small step '
        'today is enough.';
  }
  final best = judged.first, worst = judged.last;
  if (best.percent == worst.percent) {
    return 'You have done ${best.percent}% of your planned sessions.';
  }
  return 'Strongest: "${best.goal.title}", ${best.percent}% of planned '
      'sessions. Needs care: "${worst.goal.title}", ${worst.percent}%.';
}

/// Topics a general model is never asked about.
bool aiMayDiscuss(Goal g, Iterable<GoalAction> actions) =>
    g.resolution != 'drinking' &&
    !mentionsAlcohol('${g.title} ${actions.map((a) => a.title).join(' ')}');
