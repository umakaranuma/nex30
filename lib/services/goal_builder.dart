import 'dart:math' as math;

import '../models/models.dart';
import '../models/templates.dart';

/// Answers from "Make it fit your life".
class GoalAnswers {
  const GoalAnswers({
    required this.goal,
    required this.kind,
    this.minutes = 10,
    this.weekdays = const [],
    this.perWeek = 3,
    this.deadline,
    this.targetAmount,
    this.unit = '',
    this.clarification,
    this.about = '',
  });

  final String goal;
  final GoalKind kind;
  final int minutes;
  final List<int> weekdays;
  final int perWeek;
  final DateTime? deadline;
  final double? targetAmount;
  final String unit;

  /// The reply to the one follow-up question the AI may ask.
  final String? clarification;

  /// What onboarding said about time and difficulties, for the AI.
  final String about;
}

/// "I want to improve my English." becomes "Improve my English".
String goalTitle(String text) {
  var t = text.trim().replaceAll(RegExp(r'[.!]+$'), '');
  t = t.replaceFirst(
    RegExp(
      r"^(i\s+(want|would like|need|plan)\s+to|i'd like to)\s+",
      caseSensitive: false,
    ),
    '',
  );
  if (t.isEmpty) return text.trim();
  t = '${t[0].toUpperCase()}${t.substring(1)}';
  return t.length > 60 ? '${t.substring(0, 59)}…' : t;
}

/// A first guess at the way of working; the user can change it.
GoalKind guessKind(String text) {
  final t = text.toLowerCase();
  bool has(String pattern) => RegExp(pattern).hasMatch(t);
  if (has(r'\b(save|pay off|raise|earn|collect)\b') ||
      has(r'\d+\s*(books|hours|km|kilomet|pages|lkr|rs|dollars|\$)')) {
    return GoalKind.target;
  }
  if (has(
    r'\b(publish|launch|build|finish|complete|organi[sz]e|create|write a|plan a|move)\b',
  )) {
    return GoalKind.project;
  }
  return GoalKind.routine;
}

const _keywords = <String, String>{
  'english': 'Improve my spoken English',
  'speak': 'Improve my spoken English',
  'language': 'Learn a new language',
  'read': 'Read more',
  'guitar': 'Learn an instrument',
  'piano': 'Learn an instrument',
  'course': 'Complete an online course',
  'exercise': 'Exercise regularly',
  'gym': 'Exercise regularly',
  'fit': 'Exercise regularly',
  'walk': 'Walk more',
  'run': 'Start running',
  'yoga': 'Practise yoga',
  'water': 'Drink more water',
  'sleep': 'Sleep better',
  'sugar': 'Cut back on sugar',
  'cook': 'Cook at home',
  'smok': 'Quit smoking',
  'meditat': 'Meditate',
  'journal': 'Keep a journal',
  'save': 'Save money',
  'debt': 'Pay off a debt',
  'spend': 'Track my spending',
  'app': 'Publish an app',
  'business': 'Start a side business',
  'room': 'Organise a room',
  'tidy': 'Keep my home tidy',
};

/// The built-in planner: no account, network or AI allowance needed.
GoalPlan buildPlan(GoalAnswers a) {
  final text = a.goal.toLowerCase();
  GoalPlan? match;
  for (final e in _keywords.entries) {
    // Match at the start of a word, so "app" does not match "happy".
    if (!RegExp('\\b${e.key}').hasMatch(text)) continue;
    final template = goalTemplates.firstWhere((t) => t.title == e.value);
    if (template.kind == a.kind) {
      match = template;
      break;
    }
  }

  List<ActionDraft> fit(List<ActionDraft> actions) => [
    for (final d in actions)
      d.copyWith(
        minutes: a.minutes,
        weekdays: a.weekdays,
        perWeek: a.weekdays.isEmpty ? a.perWeek : a.weekdays.length,
        smallMinutes: d.smallMinutes == null
            ? null
            : math.min(d.smallMinutes!, a.minutes),
      ),
  ];

  final title = goalTitle(a.goal);
  final small = math.max(2, (a.minutes / 5).round());
  final actions = switch (a.kind) {
    GoalKind.routine => fit(
      match?.actions ??
          [
            ActionDraft.timed(
              'Work on: $title',
              a.minutes,
              smallTitle: 'Just get started',
              smallMinutes: small,
            ),
          ],
    ),
    GoalKind.project => fit(
      match?.actions ??
          const [
            ActionDraft(
              title: 'Write down what "finished" looks like',
              smallTitle: 'Write one sentence about it',
            ),
            ActionDraft(title: 'List the first three tasks'),
            ActionDraft(title: 'Do the first task'),
          ],
    ),
    GoalKind.target => [
      ActionDraft(
        title: match?.actions.first.title ?? 'Add progress',
        type: TrackingType.targetNumber,
        unit: a.unit,
        weekdays: a.weekdays,
        perWeek: a.weekdays.isEmpty ? a.perWeek : a.weekdays.length,
      ),
    ],
  };

  return GoalPlan(
    title: title,
    kind: a.kind,
    area: match?.area ?? LifeArea.other,
    actions: actions,
    deadline: a.deadline,
    targetAmount: a.kind == GoalKind.target ? a.targetAmount : null,
    unit: a.kind == GoalKind.target ? a.unit : '',
  );
}
