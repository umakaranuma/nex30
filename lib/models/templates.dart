import 'models.dart';

const templateCategories = [
  'Learning',
  'Fitness',
  'Health',
  'Mind',
  'Money',
  'Work',
  'Home',
];

/// Monday, Wednesday, Friday.
const _threeDays = [1, 3, 5];

GoalPlan _routine(String title, String category, List<ActionDraft> actions) =>
    GoalPlan(
      title: title,
      kind: GoalKind.routine,
      category: category,
      actions: actions,
    );

GoalPlan _target(
  String title,
  String category,
  double amount,
  String unit,
  ActionDraft action,
) => GoalPlan(
  title: title,
  kind: GoalKind.target,
  category: category,
  targetAmount: amount,
  unit: unit,
  actions: [action],
);

GoalPlan _project(
  String title,
  String category,
  List<String> tasks, {
  int minutes = 30,
}) => GoalPlan(
  title: title,
  kind: GoalKind.project,
  category: category,
  actions: [for (final t in tasks) ActionDraft(title: t, minutes: minutes)],
);

ActionDraft _timed(
  String title,
  int minutes,
  String small, {
  int smallMinutes = 5,
  List<int> days = const [],
  int perWeek = 7,
}) => ActionDraft.timed(
  title,
  minutes,
  smallTitle: small,
  smallMinutes: smallMinutes,
  weekdays: days,
  perWeek: perWeek,
);

ActionDraft _check(
  String title,
  String small, {
  int? minutes,
  List<int> days = const [],
  int perWeek = 7,
}) => ActionDraft(
  title: title,
  minutes: minutes,
  smallTitle: small,
  weekdays: days,
  perWeek: perWeek,
);

ActionDraft _count(
  String title,
  double target,
  String unit,
  String small, {
  int? minutes,
}) => ActionDraft(
  title: title,
  type: TrackingType.targetNumber,
  target: target,
  unit: unit,
  minutes: minutes,
  smallTitle: small,
);

/// Adding to a total: any amount counts for the day.
ActionDraft _add(String title, String unit, {List<int> days = const []}) =>
    ActionDraft(
      title: title,
      type: TrackingType.targetNumber,
      unit: unit,
      weekdays: days,
    );

final List<GoalPlan> goalTemplates = [
  _routine('Improve my spoken English', 'Learning', [
    _timed('Speak about your day', 10, 'Say five sentences', days: _threeDays),
  ]),
  _routine('Learn a new language', 'Learning', [
    _timed('Language practice', 15, 'Review five words', perWeek: 5),
  ]),
  _routine('Read more', 'Learning', [_timed('Read', 20, 'Read two pages')]),
  _routine('Learn an instrument', 'Learning', [
    _timed('Practise', 20, 'Play one piece', perWeek: 4),
  ]),
  _target(
    'Read 12 books',
    'Learning',
    12,
    'books',
    _add('Log finished books', 'books', days: const [7]),
  ),
  _target(
    'Study 50 hours',
    'Learning',
    50,
    'hours',
    _add('Add study hours', 'hours', days: const [1, 2, 3, 4, 5]),
  ),
  _project('Complete an online course', 'Learning', [
    'Choose the course and open lesson one',
    'Finish the first section',
    'Practise what you learned',
    'Finish the remaining sections',
  ]),
  _routine('Exercise regularly', 'Fitness', [
    _timed('Workout', 30, 'Stretch for five minutes', days: _threeDays),
  ]),
  _routine('Walk more', 'Fitness', [
    _count('Walk', 8000, 'steps', 'Walk to the end of the street'),
  ]),
  _routine('Start running', 'Fitness', [
    _timed('Run or jog', 20, 'Walk briskly', days: const [2, 4, 6]),
  ]),
  _routine('Build strength at home', 'Fitness', [
    _count('Push-ups and squats', 30, 'reps', 'Do five of each', minutes: 15),
  ]),
  _routine('Practise yoga', 'Fitness', [
    _timed('Yoga flow', 20, 'Three poses', perWeek: 3),
  ]),
  _routine('Drink more water', 'Health', [
    _count('Drink water', 2000, 'ml', 'Drink one glass now'),
  ]),
  _routine('Sleep better', 'Health', [
    _check('Be in bed by 11 PM', 'Put the phone away 15 minutes early'),
  ]),
  _routine('Cut back on sugar', 'Health', [
    _check('A day without added sugar', 'Skip one sugary drink'),
  ]),
  _routine('Cook at home', 'Health', [
    _check('Cook a meal at home', 'Prepare one ingredient', perWeek: 4),
  ]),
  _routine('Quit smoking', 'Health', [
    _check('A smoke-free day', 'Delay one cigarette by 10 minutes'),
  ]),
  _routine('Meditate', 'Mind', [
    _timed('Meditate', 10, 'Take five slow breaths', smallMinutes: 1),
  ]),
  _routine('Keep a journal', 'Mind', [
    _check('Write about today', 'Write one line', minutes: 10),
  ]),
  _routine('Less screen time', 'Mind', [
    _check('Keep one meal screen-free', 'Put the phone down for 10 minutes'),
  ]),
  _routine('Stay in touch', 'Mind', [
    _check('Message or call someone', 'Send one short hello', perWeek: 3),
  ]),
  _target(
    'Save money',
    'Money',
    50000,
    'LKR',
    _add('Put money aside', 'LKR', days: const [5]),
  ),
  _target(
    'Pay off a debt',
    'Money',
    100000,
    'LKR',
    _add('Make a payment', 'LKR', days: const [1]),
  ),
  _routine('Track my spending', 'Money', [
    _check('Note today\'s expenses', 'Note one expense', minutes: 5),
  ]),
  _project('Publish an app', 'Work', [
    'Write down what version one must do',
    'Finish the home screen',
    'Test it on a real phone',
    'Prepare the store listing',
    'Submit it',
  ], minutes: 60),
  _project('Start a side business', 'Work', [
    'Describe the offer in one paragraph',
    'Ask three possible customers',
    'Make the first version',
    'Get the first sale',
  ], minutes: 60),
  _project('Update my CV and apply', 'Work', [
    'Update the CV',
    'List five places to apply',
    'Send the first application',
    'Send the rest',
  ]),
  _routine('Focus on deep work', 'Work', [
    _timed(
      'Focused work block',
      60,
      'Complete one small task',
      smallMinutes: 10,
      days: const [1, 2, 3, 4, 5],
    ),
  ]),
  _project('Organise a room', 'Home', [
    'Pick the room and take a photo',
    'Clear one surface',
    'Sort one drawer or shelf',
    'Give away what you do not need',
  ], minutes: 20),
  _routine('Keep my home tidy', 'Home', [
    _timed('Tidy up', 15, 'Put away five things', smallMinutes: 3, perWeek: 4),
  ]),
];

/// Shown as quick examples under the goal field.
const goalExamples = [
  'Improve my spoken English',
  'Save money',
  'Publish an app',
];
