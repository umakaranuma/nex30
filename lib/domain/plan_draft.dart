import 'dart:math' as math;

import '../models/models.dart';
import 'catalog.dart';

/// A suggestion shaped by what they told us about their time and what gets in
/// the way. Everything stays editable.
ActionDraft fitAction(ActionDraft draft, AboutMe about, [int? minutes]) {
  var limit = minutes ?? about.minutes;
  if (about.busy) limit = math.min(limit ?? 15, 15);
  var next = draft;
  final needed = next.minutes;
  if (limit != null && needed != null && needed > limit) {
    next = next.copyWith(minutes: limit);
  }
  if (about.lowEnergy) {
    // The smallest version, for a day with nothing left.
    next = next.copyWith(
      smallTitle: next.smallTitle ?? 'Do two minutes of it',
      smallMinutes: math.min(next.smallMinutes ?? 2, 2),
    );
  }
  if (about.forgets && next.reminderTime == null) {
    next = next.copyWith(reminderTime: '08:00');
  }
  return next;
}

/// The plan someone gets without changing anything: the first way to begin,
/// plus whatever is ticked to start with. [session] sets how long a timed step
/// takes.
GoalPlan draftPlan(
  Resolution resolution,
  AboutMe about,
  DateTime today, {
  Answers answers = const {},
  int? session,
}) {
  final offer = resolution.offer(answers, about, today);
  final seen = <String>{};
  final actions = [
    for (final a in [
      ...?offer.firstSteps.firstOrNull?.actions,
      for (final s in offer.suggested)
        if (s.on) s.action,
    ])
      if (seen.add(a.title.toLowerCase())) fitAction(a, about),
  ];
  return resolutionPlan(resolution, offer, answers, [
    for (final a in actions)
      session != null && a.type == TrackingType.duration
          ? a.copyWith(minutes: session)
          : a,
  ]).copyWith(outcome: offer.outcome);
}

/// The one question worth asking before starting, if any.
Question? quickQuestion(Resolution r) {
  // Without a daily number there is nothing to count against.
  if (r.id == 'smoking') {
    return r.questions.where((q) => q.id == 'limit').firstOrNull;
  }
  // Their own words already said what it is.
  if (r.id.isEmpty) return null;
  return r.questions.where((q) => q.kind == Ask.one).firstOrNull;
}
