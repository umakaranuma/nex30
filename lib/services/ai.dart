import 'dart:math' as math;

import '../models/models.dart';
import 'goal_builder.dart';

/// The one follow-up question, or a starting plan.
class AiPlan {
  const AiPlan({this.question, this.options = const [], this.plan});

  final String? question;
  final List<String> options;
  final GoalPlan? plan;
}

/// A small habit proposed from what someone wrote. Nothing is saved until
/// they accept it.
class Habit {
  const Habit({
    required this.title,
    required this.minutes,
    required this.area,
    this.smallTitle,
  });

  final String title;
  final int minutes;
  final LifeArea area;
  final String? smallTitle;

  Habit copyWith({String? title}) => Habit(
    title: title ?? this.title,
    minutes: minutes,
    area: area,
    smallTitle: smallTitle,
  );
}

/// Where help was asked for.
enum AdviceMode {
  /// "Make this easier", at any time.
  easier,

  /// Coming back after a break.
  resume,

  /// The weekly review.
  review,
}

/// The facts sent with a request for advice. No scores.
class ActionFacts {
  const ActionFacts({
    required this.goal,
    required this.action,
    required this.perWeek,
    this.minutes,
    this.done = 0,
    this.small = 0,
  });

  final String goal;
  final String action;
  final int perWeek;
  final int? minutes;
  final int done;
  final int small;

  Map<String, dynamic> toJson() => {
    'goal': goal,
    'action': action,
    'per_week': perWeek,
    'minutes': minutes,
    'done': done,
    'small_steps': small,
  };
}

/// A message and at most one change to one action. Nothing is applied until
/// the user agrees.
class Advice {
  const Advice({
    required this.message,
    this.index = 0,
    this.perWeek,
    this.minutes,
    this.smallTitle,
  });

  final String message;

  /// Which of the submitted [ActionFacts] the change belongs to.
  final int index;
  final int? perWeek;
  final int? minutes;
  final String? smallTitle;

  bool get hasChange =>
      perWeek != null || minutes != null || smallTitle != null;
}

/// Stand-ins used only in demo mode, where there is no server.
AiPlan demoPlan(GoalAnswers a) {
  if (a.clarification == null && a.goal.toLowerCase().contains('english')) {
    return const AiPlan(
      question:
          'Would you mainly like to improve speaking, reading, or writing?',
      options: ['Speaking', 'Reading', 'Writing'],
    );
  }
  return AiPlan(plan: buildPlan(a));
}

List<Habit> demoBreakdown(String text, int minutes) {
  LifeArea areaOf(String t) {
    final words = {
      LifeArea.digital: ['phone', 'screen', 'scroll'],
      LifeArea.fitness: ['gym', 'walk', 'run', 'exercise'],
      LifeArea.money: ['income', 'money', 'save', 'spend'],
      LifeArea.learning: ['read', 'learn', 'study', 'english'],
    };
    for (final e in words.entries) {
      if (e.value.any(t.toLowerCase().contains)) return e.key;
    }
    return LifeArea.other;
  }

  return [
    for (final part
        in text
            .split(RegExp(r'[,;\n]| and '))
            .map((p) => p.trim())
            .where((p) => p.length >= 3)
            .take(4))
      Habit(
        title: goalTitle(part),
        minutes: math.min(minutes, 15),
        area: areaOf(part),
        smallTitle: 'Do two minutes of it',
      ),
  ];
}

Advice demoAdvice(AdviceMode mode, List<ActionFacts> facts) {
  var index = 0;
  var gap = -100;
  for (var i = 0; i < facts.length; i++) {
    final g = facts[i].perWeek - facts[i].done - facts[i].small;
    if (g > gap) {
      gap = g;
      index = i;
    }
  }
  final f = facts[index];
  final minutes = f.minutes;
  final fewer = math.max(1, (f.perWeek / 2).ceil());
  final shorter = minutes == null ? null : math.max(2, (minutes / 2).round());

  return switch (mode) {
    AdviceMode.easier => Advice(
      message: shorter == null
          ? 'Try "${f.action}" $fewer times a week to begin with.'
          : 'Try $shorter minutes instead of $minutes. Short sessions still '
                'count.',
      perWeek: shorter == null ? fewer : null,
      minutes: shorter,
    ),
    AdviceMode.resume => Advice(
      message:
          'Welcome back. Restart with $fewer sessions this week, then add more '
          'when it feels easy.',
      perWeek: fewer,
    ),
    AdviceMode.review => () {
      final did = facts.fold(0, (n, x) => n + x.done + x.small);
      final head = 'You showed up $did ${did == 1 ? 'time' : 'times'}.';
      final next = math.max(1, f.done + f.small + 1);
      return gap >= 2 && next < f.perWeek
          ? Advice(
              message:
                  '$head For "${f.goal}", would you like to schedule $next '
                  'next week?',
              index: index,
              perWeek: next,
            )
          : Advice(message: '$head Your plan looks workable. Keep it.');
    }(),
  };
}
