import '../models/models.dart';
import '../services/goal_builder.dart';

/// The resolutions the app knows well: what to ask about each one, and which
/// plans to offer. Everything here works without an account or AI.

enum Ask { one, many, text, number }

class Question {
  const Question(
    this.id,
    this.text, {
    this.kind = Ask.one,
    this.options = const [],
    this.hint,
  });

  final String id;
  final String text;
  final Ask kind;
  final List<String> options;
  final String? hint;
}

/// Replies keyed by question id; several choices are joined with ", ".
typedef Answers = Map<String, String>;

/// One way to begin. The person picks one, or builds their own.
class FirstStep {
  const FirstStep(this.id, this.title, this.detail, this.actions);

  final String id;
  final String title;
  final String detail;
  final List<ActionDraft> actions;
}

/// What the person may change about a suggested action.
enum Choose { nothing, time, day, replacement }

class Suggested {
  const Suggested(
    this.action, {
    this.on = false,
    this.choose = Choose.nothing,
    this.replacements = const [],
  });

  final ActionDraft action;

  /// Ticked to begin with.
  final bool on;
  final Choose choose;
  final List<String> replacements;
}

class PlanOffer {
  const PlanOffer({
    required this.outcome,
    this.insight,
    this.notice,
    this.kind = GoalKind.routine,
    this.measure = Measure.none,
    this.firstSteps = const [],
    this.suggested = const [],
    this.milestones = const [],
    this.baseline,
    this.limit,
    this.targetAmount,
    this.unit = '',
    this.deadline,
    this.title,
  });

  /// "My outcome", in plain words.
  final String outcome;

  /// What the answers told us, said back to them.
  final String? insight;

  /// Something they should know before starting.
  final String? notice;
  final GoalKind kind;
  final Measure measure;
  final List<FirstStep> firstSteps;
  final List<Suggested> suggested;
  final List<String> milestones;
  final double? baseline;
  final double? limit;
  final double? targetAmount;
  final String unit;
  final DateTime? deadline;

  /// A sharper name than the resolution's own, when the answers give one.
  final String? title;
}

class Resolution {
  const Resolution({
    required this.id,
    required this.area,
    required this.title,
    required this.questions,
    required this.offer,
    this.sensitive = false,
  });

  /// Empty for something the person wrote themselves.
  final String id;
  final LifeArea area;
  final String title;
  final List<Question> questions;
  final PlanOffer Function(Answers answers, AboutMe me, DateTime today) offer;

  /// Needs its own safety wording, and never AI.
  final bool sensitive;
}

final _alcohol = RegExp(
  r'\b(alcohol\w*|beers?|wines?|liquor|booz\w*|vodka|whiske?y|arrack|toddy|'
  r'sobriety|sober|drunk)\b|\bdrink(ing|s)?\b(?!(\s+(more|less|enough|too much))'
  r'?(\s+of)?\s+(water|tea|coffee|juice|milk|soda|soft))',
  caseSensitive: false,
);

/// Mirrored by supabase/functions/_shared/safety.ts, which refuses these too.
bool mentionsAlcohol(String text) => _alcohol.hasMatch(text);

const unsupportedDrinking =
    'Support for changing drinking habits is not ready in this app yet. A '
    'doctor or a local support service can help. If you drink heavily most '
    'days, do not stop suddenly without medical advice.';

// ------------------------------------------------------------------ pieces

const _sunday = [7];
const _saturday = [6];
const _friday = [5];

/// [n] study or practice days, spread through the week.
List<int> spreadDays(int n) => switch (n) {
  1 => const [6],
  2 => const [2, 4],
  3 => const [1, 3, 5],
  4 => const [1, 2, 4, 6],
  5 => const [1, 2, 3, 4, 5],
  _ => const [],
};

ActionDraft _step(
  String title, {
  // Null for things that take no extra time, such as keeping a phone away.
  int? minutes = 5,
  String? small,
  List<int> days = const [],
  String? time,
  bool monthly = false,
}) => ActionDraft(
  title: title,
  minutes: minutes,
  smallTitle: small,
  weekdays: days,
  perWeek: days.isEmpty ? 7 : days.length,
  reminderTime: time,
  monthly: monthly,
);

ActionDraft _session(
  String title,
  int minutes, {
  required String small,
  List<int> days = const [],
}) => ActionDraft.timed(
  title,
  minutes,
  smallTitle: small,
  smallMinutes: minutes < 5 ? minutes : 5,
  weekdays: days,
  perWeek: days.isEmpty ? 7 : days.length,
);

const _own = FirstStep(
  'own',
  'Build my own plan',
  'Choose only what you want',
  [],
);

int _minutes(AboutMe me) => me.minutes ?? 10;

/// The first number in an answer like "About 5 hours".
double? _number(String? text) {
  final match = RegExp(
    r'\d+(\.\d+)?',
  ).firstMatch((text ?? '').replaceAll(',', ''));
  return match == null ? null : double.parse(match.group(0)!);
}

int _daysFrom(String? answer, AboutMe me) => switch (answer) {
  '2 days' => 2,
  '3 days' => 3,
  '5 days' => 5,
  'Every day' => 7,
  _ => me.overloaded ? 2 : 3,
};

const _daysQuestion = Question(
  'days',
  'How many days a week works for you?',
  options: ['2 days', '3 days', '5 days', 'Every day'],
);

// ------------------------------------------------------------- resolutions

final screenTime = Resolution(
  id: 'screen_time',
  area: LifeArea.digital,
  title: 'Reduce phone screen time',
  questions: const [
    Question(
      'current',
      'How long are you on your phone each day?',
      options: [
        'About 2 hours',
        'About 3 hours',
        'About 5 hours',
        'About 7 hours',
        'Not sure',
      ],
    ),
    Question(
      'apps',
      'Which apps take the most time?',
      kind: Ask.many,
      options: ['Social media', 'Video', 'Games', 'Messaging', 'News'],
    ),
    Question(
      'when',
      'When do you use them most?',
      kind: Ask.many,
      options: [
        'Just after waking',
        'During meals',
        'Work or study',
        'Evenings',
        'In bed',
      ],
    ),
    Question(
      'limit',
      'What would you like to stay under?',
      options: ['1 hour', '2 hours', '3 hours', '4 hours', 'Not sure yet'],
    ),
  ],
  offer: (a, me, today) {
    final current = _number(a['current']);
    final limit =
        _number(a['limit']) ??
        (current == null ? null : (current - 1).clamp(1, 12).toDouble());
    final hours = limit?.round();
    return PlanOffer(
      outcome: hours == null
          ? 'Spend less of my day on my phone.'
          : 'Keep my phone to about $hours hours a day.',
      insight: current == null
          ? 'Log your screen time for a few days to find your starting point.'
          : 'You currently spend ${a['current']!.toLowerCase()} a day on your '
                'phone.',
      measure: Measure.screenTime,
      baseline: current,
      limit: limit,
      firstSteps: [
        FirstStep('gentle', 'Start gently', 'One phone-free meal each day', [
          _step(
            'Phone-free meal',
            minutes: null,
            small: 'Phone away for one drink',
          ),
        ]),
        FirstStep(
          'routine',
          'Change a routine',
          'Keep the phone away for the first 30 minutes after waking',
          [
            _step(
              'No phone for 30 minutes after waking',
              minutes: null,
              small: 'No phone for 5 minutes after waking',
            ),
          ],
        ),
        if (hours != null)
          FirstStep('limit', 'Set a limit', 'Stay under $hours hours a day', [
            _step('Stay under $hours hours of screen time', minutes: null),
          ]),
        _own,
      ],
      suggested: [
        Suggested(
          _step(
            'Phone-free breakfast',
            minutes: null,
            small: 'Phone away for one drink',
          ),
        ),
        Suggested(
          _step(
            'Keep the phone away before bed',
            minutes: null,
            small: 'Plug it in across the room',
            time: '21:30',
          ),
          on: !me.overloaded,
          choose: Choose.time,
        ),
        Suggested(
          _step('Review my screen time', minutes: 10, days: _sunday),
          on: true,
          choose: Choose.day,
        ),
        Suggested(
          _step(
            'Replace scrolling with reading',
            minutes: 10,
            small: 'Read one page',
          ),
          choose: Choose.replacement,
          replacements: const [
            'reading',
            'a short walk',
            'stretching',
            'calling someone',
          ],
        ),
      ],
    );
  },
);

PlanOffer _learningOffer(
  String subject,
  Answers a,
  AboutMe me, {
  String? title,
}) {
  final days = _daysFrom(a['days'], me);
  final minutes = _minutes(me);
  final wanted = (a['outcome'] ?? '').trim();
  final level = a['level'];
  return PlanOffer(
    title: title,
    outcome: wanted.isNotEmpty ? wanted : 'Get noticeably better at $subject.',
    insight: level == null
        ? null
        : '${level == 'Just starting' ? 'You are just starting' : 'You have '
                    '${level.toLowerCase()}'}, so we begin with short sessions.',
    measure: Measure.selfCheck,
    milestones: const [
      'Finish lesson one',
      'Finish lesson two',
      'Finish lesson three',
      'Use it for something real',
    ],
    firstSteps: [
      FirstStep(
        'plan',
        'Study sessions',
        '$minutes minutes, ${days == 7 ? 'every day' : '$days days a week'}',
        [
          _session(
            'Study $subject',
            minutes,
            small: 'Go over one thing',
            days: spreadDays(days),
          ),
        ],
      ),
      FirstStep(
        'tiny',
        'A little every day',
        '5 minutes, so it never feels big',
        [_session('Practise $subject', 5, small: 'Look at it for 2 minutes')],
      ),
      FirstStep(
        'weekend',
        'Weekend learning',
        'Longer sessions on Saturday and Sunday',
        [
          _session(
            'Study $subject',
            minutes * 2,
            small: 'Go over one thing',
            days: const [6, 7],
          ),
        ],
      ),
      _own,
    ],
    suggested: [
      Suggested(
        _step('Check what I can do now', minutes: 10, days: _saturday),
        on: !me.overloaded,
        choose: Choose.day,
      ),
      Suggested(
        _step('Choose the next topic', minutes: 5, days: _sunday),
        on: true,
        choose: Choose.day,
      ),
      Suggested(
        _step('Do one practice task', minutes: 15, days: const [4]),
        choose: Choose.day,
      ),
    ],
  );
}

const _levelQuestion = Question(
  'level',
  'Where are you now?',
  options: ['Just starting', 'Some basics', 'Fairly comfortable'],
);

const _outcomeQuestion = Question(
  'outcome',
  'What would you like to be able to do?',
  kind: Ask.text,
  hint: 'Hold a ten-minute conversation',
);

final english = Resolution(
  id: 'english',
  area: LifeArea.learning,
  title: 'Improve my English',
  questions: const [_levelQuestion, _outcomeQuestion, _daysQuestion],
  offer: (a, me, today) => _learningOffer('English', a, me),
);

final learnSomething = Resolution(
  id: 'learn',
  area: LifeArea.learning,
  title: 'Learn something new',
  questions: const [
    Question(
      'subject',
      'What would you like to learn?',
      kind: Ask.text,
      hint: 'Guitar, coding, cooking…',
    ),
    _levelQuestion,
    _outcomeQuestion,
    _daysQuestion,
  ],
  offer: (a, me, today) {
    final subject = (a['subject'] ?? '').trim();
    return _learningOffer(
      subject.isEmpty ? 'my subject' : subject,
      a,
      me,
      title: subject.isEmpty ? null : 'Learn $subject',
    );
  },
);

final reading = Resolution(
  id: 'reading',
  area: LifeArea.learning,
  title: 'Read more',
  questions: const [
    Question(
      'when',
      'When could you read?',
      options: ['Morning', 'Lunch', 'Before bed', 'It varies'],
    ),
  ],
  offer: (a, me, today) => PlanOffer(
    outcome: 'Make reading a normal part of my week.',
    measure: Measure.reflection,
    firstSteps: [
      FirstStep('page', 'A few pages', 'Every day, whatever the length', [
        _step('Read a few pages', minutes: 10, small: 'Read one page'),
      ]),
      FirstStep(
        'session',
        'Reading sessions',
        '${_minutes(me)} minutes, three days a week',
        [
          _session(
            'Read',
            _minutes(me),
            small: 'Read one page',
            days: spreadDays(3),
          ),
        ],
      ),
      _own,
    ],
    suggested: [
      Suggested(
        _step('Choose the next book', days: _sunday, monthly: true),
        on: true,
        choose: Choose.day,
      ),
    ],
    milestones: const ['Finish the first book', 'Finish three books'],
  ),
);

final dressing = Resolution(
  id: 'dressing',
  area: LifeArea.confidence,
  title: 'Improve my dressing sense',
  questions: const [
    Question(
      'occasions',
      'What are you dressing for?',
      kind: Ask.many,
      options: ['Work', 'College', 'Social events', 'Everyday'],
    ),
    Question(
      'style',
      'Which styles do you like?',
      kind: Ask.many,
      options: ['Simple', 'Smart casual', 'Formal', 'Traditional', 'Not sure'],
    ),
    Question(
      'wardrobe',
      'What is in your wardrobe now?',
      options: ['Plenty, but unsorted', 'A few basics', 'Very little'],
    ),
    Question(
      'budget',
      'Would you like to buy anything?',
      options: ['Nothing for now', 'A few small things', 'I am flexible'],
    ),
  ],
  offer: (a, me, today) => PlanOffer(
    outcome: 'Feel comfortable and put together in what I wear.',
    insight: a['wardrobe'] == 'Plenty, but unsorted'
        ? 'You likely own enough to start without buying anything.'
        : null,
    measure: Measure.confidence,
    milestones: const [
      'List the clothes that fit and I like',
      'Put together three outfits',
      'Spot one thing that is missing',
    ],
    firstSteps: [
      FirstStep('weekly', 'Plan twice a week', 'Sunday and Wednesday', [
        _step(
          'Plan my outfits',
          minutes: 15,
          small: "Choose tomorrow's top",
          days: const [3, 7],
        ),
      ]),
      FirstStep(
        'nightly',
        'Get ready the night before',
        'Five minutes, Sunday to Thursday',
        [
          _step(
            "Prepare tomorrow's outfit",
            small: 'Choose one piece',
            days: const [1, 2, 3, 4, 7],
          ),
        ],
      ),
      FirstStep('sort', 'Sort what I own', 'One shelf at a time', [
        _step(
          'Sort one part of my wardrobe',
          minutes: 20,
          small: 'Fold five things',
          days: _saturday,
        ),
      ]),
      _own,
    ],
    suggested: [
      Suggested(
        _step('Try one new combination', minutes: 10, days: _friday),
        on: !me.overloaded,
        choose: Choose.day,
      ),
      Suggested(
        _step(
          'Review my wardrobe',
          minutes: 20,
          days: _saturday,
          monthly: true,
        ),
        on: true,
        choose: Choose.day,
      ),
      if (a['budget'] != 'Nothing for now')
        Suggested(
          _step(
            'Decide whether anything needs buying',
            minutes: 10,
            days: _sunday,
            monthly: true,
          ),
          choose: Choose.day,
        ),
    ],
  ),
);

final confidence = Resolution(
  id: 'confidence',
  area: LifeArea.confidence,
  title: 'Feel more confident',
  questions: const [
    Question(
      'where',
      'Where would you like to feel it?',
      kind: Ask.many,
      options: [
        'Speaking up',
        'Meeting people',
        'At work or college',
        'How I look',
      ],
    ),
  ],
  offer: (a, me, today) => PlanOffer(
    outcome: 'Feel more at ease in situations that matter to me.',
    measure: Measure.confidence,
    firstSteps: [
      FirstStep('brave', 'One small brave thing', 'Three days a week', [
        _step(
          'Do one small thing that feels brave',
          small: 'Say hello to someone',
          days: spreadDays(3),
        ),
      ]),
      FirstStep('practise', 'Practise out loud', '5 minutes a day', [
        _session('Practise speaking out loud', 5, small: 'Say two sentences'),
      ]),
      _own,
    ],
    suggested: [
      Suggested(
        _step('Note one thing that went well', days: _sunday),
        on: true,
        choose: Choose.day,
      ),
    ],
  ),
);

final grooming = Resolution(
  id: 'grooming',
  area: LifeArea.confidence,
  title: 'Take care of my appearance',
  questions: const [],
  offer: (a, me, today) => PlanOffer(
    outcome: 'Look after myself in a way I am happy with.',
    measure: Measure.confidence,
    suggested: [
      Suggested(
        _step(
          'Morning grooming routine',
          minutes: 10,
          small: 'Wash face and tidy hair',
        ),
        on: true,
      ),
      Suggested(
        _step('Skin care before bed', time: '21:00'),
        choose: Choose.time,
      ),
      Suggested(
        _step('Plan a haircut or tidy-up', days: _saturday, monthly: true),
        on: true,
        choose: Choose.day,
      ),
    ],
  ),
);

final money = Resolution(
  id: 'money',
  area: LifeArea.money,
  title: 'Manage my money',
  questions: const [
    Question(
      'aim',
      'What would you like to do?',
      options: [
        'Save more',
        'Spend less',
        'Repay a debt',
        'Understand my spending',
      ],
    ),
    Question(
      'amount',
      'Is there an amount in mind?',
      kind: Ask.number,
      hint: 'To save or repay, or a weekly spending limit',
    ),
    Question(
      'by',
      'By when?',
      options: [
        'In 3 months',
        'In 6 months',
        'By the end of the year',
        'No date',
      ],
    ),
    Question('currency', 'Which currency?', kind: Ask.text, hint: 'LKR, USD…'),
  ],
  offer: (a, me, today) {
    final aim = a['aim'] ?? 'Save more';
    final amount = _number(a['amount']);
    final unit = (a['currency'] ?? '').trim().toUpperCase();
    final deadline = switch (a['by']) {
      'In 3 months' => DateTime(today.year, today.month + 3, today.day),
      'In 6 months' => DateTime(today.year, today.month + 6, today.day),
      'By the end of the year' => DateTime(today.year, 12, 31),
      _ => null,
    };
    final checkIn = Suggested(
      _step('Weekly money check-in', minutes: 10, days: _friday),
      on: true,
      choose: Choose.day,
    );
    final sum = amount == null
        ? null
        : '${unit.isEmpty ? '' : '$unit '}${amount.round()}';

    if (aim == 'Save more' || aim == 'Repay a debt') {
      final saving = aim == 'Save more';
      final target = amount != null && amount > 0 ? amount : null;
      return PlanOffer(
        title: saving ? 'Save money' : 'Repay a debt',
        outcome: target == null
            ? (saving ? 'Put money aside regularly.' : 'Bring my debt down.')
            : (saving ? 'Save $sum.' : 'Repay $sum.'),
        kind: target == null ? GoalKind.routine : GoalKind.target,
        measure: Measure.savings,
        targetAmount: target,
        unit: unit,
        deadline: target == null ? null : deadline,
        suggested: [
          Suggested(
            ActionDraft(
              title: saving ? 'Add what I saved' : 'Add what I repaid',
              type: TrackingType.targetNumber,
              unit: unit,
              minutes: 5,
              weekdays: _friday,
              perWeek: 1,
            ),
            on: true,
            choose: Choose.day,
          ),
          checkIn,
          if (saving)
            Suggested(
              _step(
                'Move money to savings after payday',
                days: const [1],
                monthly: true,
              ),
              choose: Choose.day,
            ),
        ],
      );
    }

    final less = aim == 'Spend less';
    return PlanOffer(
      title: less ? 'Spend less' : 'Understand my spending',
      outcome: !less
          ? 'Know where my money goes.'
          : amount == null
          ? 'Spend less than I do now.'
          : 'Keep weekly spending under $sum.',
      measure: Measure.spending,
      limit: less ? amount : null,
      unit: unit,
      suggested: [
        checkIn,
        Suggested(
          _step('Note what I spent today', minutes: 3, time: '20:00'),
          on: !less && !me.overloaded,
          choose: Choose.time,
        ),
        Suggested(
          _step('Wait a day before unplanned buys', minutes: null),
          on: less,
        ),
        Suggested(
          _step(
            'Check subscriptions I pay for',
            minutes: 15,
            days: _saturday,
            monthly: true,
          ),
          choose: Choose.day,
        ),
      ],
    );
  },
);

final sleep = Resolution(
  id: 'sleep',
  area: LifeArea.wellbeing,
  title: 'Sleep better',
  questions: const [
    Question(
      'trouble',
      'What gets in the way?',
      kind: Ask.many,
      options: ['Late screens', 'Irregular hours', 'Busy mind', 'Late work'],
    ),
    Question(
      'bed',
      'When would you like to wind down?',
      options: ['21:00', '22:00', '23:00'],
    ),
  ],
  offer: (a, me, today) {
    final time = a['bed'] ?? '22:00';
    return PlanOffer(
      outcome: 'Wake up feeling more rested.',
      measure: Measure.reflection,
      firstSteps: [
        FirstStep('wind', 'Wind down', 'A quiet half hour before bed', [
          _step(
            'Start winding down',
            minutes: 30,
            small: 'Dim the lights',
            time: time,
          ),
        ]),
        FirstStep(
          'screens',
          'No screens in bed',
          'The phone sleeps elsewhere',
          [_step('Keep the phone out of bed', minutes: null, time: time)],
        ),
        _own,
      ],
      suggested: [
        Suggested(
          _step('Get up at the same time', minutes: null),
          on: !me.overloaded,
        ),
        Suggested(
          _step("Look back at the week's sleep", days: _sunday),
          on: true,
          choose: Choose.day,
        ),
      ],
    );
  },
);

final smoking = Resolution(
  id: 'smoking',
  area: LifeArea.wellbeing,
  title: 'Reduce smoking',
  questions: const [
    Question(
      'now',
      'How many a day now?',
      options: ['Up to 5', 'About 10', 'About 20', 'Not sure'],
    ),
    Question(
      'limit',
      'What daily maximum do you want to stay under?',
      kind: Ask.number,
      hint: 'For example 2',
    ),
  ],
  offer: (a, me, today) {
    final limit = _number(a['limit']);
    return PlanOffer(
      outcome: limit == null
          ? 'Smoke less than I do now.'
          : 'Smoke no more than ${limit.round()} a day.',
      measure: Measure.count,
      limit: limit,
      baseline: _number(a['now']),
      notice:
          'Support from a pharmacist or doctor makes cutting down much more '
          'likely to last.',
      firstSteps: [
        FirstStep('delay', 'Delay the first one', 'Wait half an hour', [
          _step('Wait 30 minutes before the first one', minutes: null),
        ]),
        FirstStep('trigger', 'Change one habit', 'Break one usual moment', [
          _step('Skip the one after a meal', minutes: null),
        ]),
        _own,
      ],
      suggested: [
        Suggested(
          _step('Note what set off a craving', minutes: 2, small: 'Note one'),
          on: !me.overloaded,
        ),
        Suggested(
          _step(
            'Ask a pharmacist or doctor about support',
            minutes: 15,
            days: _saturday,
            monthly: true,
          ),
          on: true,
          choose: Choose.day,
        ),
      ],
    );
  },
);

final exercise = Resolution(
  id: 'move',
  area: LifeArea.fitness,
  title: 'Move more',
  questions: const [
    Question(
      'enjoy',
      'What would you enjoy?',
      kind: Ask.many,
      options: ['Walking', 'Running', 'Gym', 'Yoga', 'A sport'],
    ),
    _daysQuestion,
  ],
  offer: (a, me, today) {
    final days = spreadDays(_daysFrom(a['days'], me));
    final what = (a['enjoy'] ?? 'Walking').split(', ').first.toLowerCase();
    return PlanOffer(
      outcome: 'Feel stronger and have more energy.',
      measure: Measure.reflection,
      firstSteps: [
        FirstStep('walk', 'Start with walking', '10 minutes, gently', [
          _session(
            'Go for a walk',
            10,
            small: 'Step outside for 3 minutes',
            days: days,
          ),
        ]),
        FirstStep(
          'enjoy',
          'Do what I enjoy',
          '${_minutes(me)} minutes of $what',
          [
            _session(
              'Time for $what',
              _minutes(me),
              small: 'Just get changed and start',
              days: days,
            ),
          ],
        ),
        _own,
      ],
      suggested: [
        Suggested(_step('Stretch for a few minutes', small: 'One stretch')),
        Suggested(
          _step("Plan next week's sessions", days: _sunday),
          on: true,
          choose: Choose.day,
        ),
      ],
    );
  },
);

final gym = Resolution(
  id: 'gym',
  area: LifeArea.fitness,
  title: 'Go to the gym regularly',
  questions: const [
    Question(
      'experience',
      'Where are you starting?',
      options: ['New to the gym', 'Returning after a break', 'Already going'],
    ),
    Question(
      'barrier',
      'What gets in the way?',
      options: [
        'Finding time',
        'Getting there',
        'Knowing what to do',
        'Staying consistent',
      ],
    ),
    _daysQuestion,
  ],
  offer: (a, me, today) {
    final days = spreadDays(_daysFrom(a['days'], me));
    final starting = a['experience'] == 'New to the gym';
    return PlanOffer(
      outcome: 'Build a gym routine I can keep going.',
      insight: a['barrier'] == null
          ? null
          : 'We will keep the first step small because ${a['barrier']!.toLowerCase()} can get in the way.',
      measure: Measure.reflection,
      firstSteps: [
        FirstStep(
          'visit',
          'Make showing up easy',
          starting
              ? 'Visit the gym and get familiar with it'
              : 'A short session counts',
          [
            _session(
              'Go to the gym',
              starting ? 20 : 30,
              small: 'Get dressed and head there',
              days: days,
            ),
          ],
        ),
        FirstStep('workout', 'Set workout days', 'A repeatable weekly rhythm', [
          _session(
            'Gym workout',
            45,
            small: 'Do a 10-minute workout',
            days: days,
          ),
        ]),
        _own,
      ],
      suggested: [
        Suggested(_step('Prepare gym clothes', minutes: 5, days: days)),
        Suggested(
          _step('Plan next week\'s gym days', days: _sunday),
          on: true,
          choose: Choose.day,
        ),
      ],
    );
  },
);

final businessIdeas = Resolution(
  id: 'business_ideas',
  area: LifeArea.career,
  title: 'Explore business ideas',
  questions: const [
    Question(
      'interest',
      'What kind of problem would you like to solve?',
      kind: Ask.text,
      hint: 'A problem people around me have...',
    ),
    Question(
      'stage',
      'Where are you now?',
      options: [
        'Looking for ideas',
        'Have a few ideas',
        'Have one idea to test',
      ],
    ),
    _daysQuestion,
  ],
  offer: (a, me, today) {
    final focus = (a['interest'] ?? '').trim();
    final days = spreadDays(_daysFrom(a['days'], me));
    return PlanOffer(
      outcome: focus.isEmpty
          ? 'Find and test one business idea with real people.'
          : 'Explore a business idea around $focus and test it with real people.',
      kind: GoalKind.project,
      milestones: const [
        'List three problems worth solving',
        'Choose one idea to test',
        'Talk to five potential customers',
      ],
      firstSteps: [
        FirstStep(
          'notice',
          'Notice problems',
          'Start with problems people actually have',
          [
            _step(
              'Write down one problem people have',
              minutes: 10,
              small: 'Write one sentence',
              days: days,
            ),
          ],
        ),
        FirstStep('test', 'Test an idea', 'Get feedback before building', [
          _step(
            'Ask someone about the problem',
            minutes: 20,
            small: 'Write one question',
            days: days,
          ),
        ]),
        _own,
      ],
      suggested: [
        Suggested(
          _step('Review ideas and choose the next test', days: _sunday),
          on: true,
          choose: Choose.day,
        ),
      ],
    );
  },
);

final earnMore = Resolution(
  id: 'earn_more',
  area: LifeArea.money,
  title: 'Find ways to earn more',
  questions: const [
    Question(
      'route',
      'Which path interests you?',
      options: [
        'Grow at work',
        'Find a better job',
        'Freelance',
        'Try a small business',
        'Not sure',
      ],
    ),
    _daysQuestion,
  ],
  offer: (a, me, today) {
    final route = a['route'];
    final days = spreadDays(_daysFrom(a['days'], me));
    return PlanOffer(
      outcome: 'Explore a realistic way to increase my income.',
      insight: route == null || route == 'Not sure'
          ? 'You can explore a few paths before choosing one.'
          : 'You are interested in ${route.toLowerCase()}. Start with one practical step.',
      kind: GoalKind.project,
      milestones: const [
        'Choose one income path',
        'Test it with a small action',
        'Review what worked',
      ],
      firstSteps: [
        FirstStep('explore', 'Explore options', 'A short focused session', [
          _session(
            'Research one income option',
            _minutes(me),
            small: 'Write down one option',
            days: days,
          ),
        ]),
        FirstStep('act', 'Take one action', 'Try a small concrete step', [
          _step(
            'Take one step towards extra income',
            minutes: 20,
            small: 'Decide the next step',
            days: days,
          ),
        ]),
        _own,
      ],
      suggested: [
        Suggested(
          _step('Review what I learned this week', days: _sunday),
          on: true,
          choose: Choose.day,
        ),
      ],
    );
  },
);

final calm = Resolution(
  id: 'calm',
  area: LifeArea.wellbeing,
  title: 'Feel calmer',
  questions: const [],
  offer: (a, me, today) => PlanOffer(
    outcome: 'Have more calm moments in an ordinary week.',
    measure: Measure.reflection,
    firstSteps: [
      FirstStep('breathe', 'Breathe', '5 quiet minutes a day', [
        _session('Quiet breathing', 5, small: 'Three slow breaths'),
      ]),
      FirstStep('write', 'Write it down', 'A few lines in the evening', [
        _step(
          'Write a few lines about the day',
          minutes: 10,
          small: 'One sentence',
          time: '21:00',
        ),
      ]),
      _own,
    ],
    suggested: [
      Suggested(
        _step('Time outdoors', minutes: 20, days: _saturday),
        on: true,
        choose: Choose.day,
      ),
    ],
  ),
);

final family = Resolution(
  id: 'family',
  area: LifeArea.relationships,
  title: 'Make time for family',
  questions: const [
    Question(
      'who',
      'Who would you like more time with?',
      kind: Ask.text,
      hint: 'My parents, my children…',
    ),
  ],
  offer: (a, me, today) {
    final who = (a['who'] ?? '').trim();
    final name = who.isEmpty ? 'family' : who;
    return PlanOffer(
      outcome: 'Be more present with $name.',
      measure: Measure.reflection,
      firstSteps: [
        FirstStep(
          'talk',
          'Unhurried talk',
          'Three evenings a week, phones away',
          [
            _step(
              'Sit and talk with $name',
              minutes: 20,
              small: 'Ask about their day',
              days: spreadDays(3),
            ),
          ],
        ),
        FirstStep('meal', 'Shared meal', 'Once a week, properly', [
          _step(
            'Eat together with $name',
            minutes: 45,
            small: 'Share a cup of tea',
            days: _sunday,
          ),
        ]),
        _own,
      ],
      suggested: [
        Suggested(
          _step(
            'Plan something to do together',
            days: _saturday,
            monthly: true,
          ),
          on: true,
          choose: Choose.day,
        ),
      ],
    );
  },
);

final friends = Resolution(
  id: 'friends',
  area: LifeArea.relationships,
  title: 'Stay in touch with friends',
  questions: const [],
  offer: (a, me, today) => PlanOffer(
    outcome: 'Keep my friendships alive.',
    measure: Measure.reflection,
    suggested: [
      Suggested(
        _step('Message one friend', small: 'Send a quick hello', days: [3]),
        on: true,
        choose: Choose.day,
      ),
      Suggested(
        _step('Call a friend', minutes: 20, days: _saturday),
        choose: Choose.day,
      ),
      Suggested(
        _step(
          'Arrange to meet someone',
          minutes: 10,
          days: _sunday,
          monthly: true,
        ),
        on: true,
        choose: Choose.day,
      ),
    ],
  ),
);

final career = Resolution(
  id: 'career',
  area: LifeArea.career,
  title: 'Move my career forward',
  questions: const [
    Question(
      'aim',
      'What are you working towards?',
      options: ['A new job', 'A promotion', 'A new skill', 'My own business'],
    ),
    _daysQuestion,
  ],
  offer: (a, me, today) {
    final days = spreadDays(_daysFrom(a['days'], me));
    final minutes = _minutes(me);
    return PlanOffer(
      outcome: switch (a['aim']) {
        'A new job' => 'Be ready for, and apply to, a better job.',
        'A promotion' => 'Show I am ready for the next step.',
        'My own business' => 'Get my idea in front of real people.',
        _ => 'Make real progress in my work.',
      },
      milestones: switch (a['aim']) {
        'A new job' => const [
          'Update my CV',
          'Shortlist five roles',
          'Send the first application',
        ],
        'My own business' => const [
          'Describe the idea on one page',
          'Ask five people about it',
          'Make the first sale',
        ],
        _ => const [
          'Decide what good looks like',
          'Finish one visible piece of work',
          'Ask for feedback',
        ],
      },
      firstSteps: [
        FirstStep(
          'focus',
          'Focused sessions',
          '$minutes minutes, without distractions',
          [
            _session(
              'Focused career work',
              minutes,
              small: 'Open it and do one thing',
              days: days,
            ),
          ],
        ),
        FirstStep('one', 'One step a week', 'A single clear action each week', [
          _step(
            'Take one career step',
            minutes: 30,
            small: 'Write down the next step',
            days: _saturday,
          ),
        ]),
        _own,
      ],
      suggested: [
        Suggested(
          _step("Plan next week's career work", days: _sunday),
          on: true,
          choose: Choose.day,
        ),
      ],
    );
  },
);

/// No targets, no tapering and no AI: only the person's own check-ins, who
/// supports them, and a review. Needs clinical review before release.
final drinking = Resolution(
  id: 'drinking',
  area: LifeArea.wellbeing,
  title: 'Change my drinking habits',
  sensitive: true,
  questions: const [
    Question(
      'change',
      'What change are you looking for?',
      options: [
        'Drink on fewer days',
        'Drink less when I do',
        'Take a break',
        'Stop',
        'Not sure yet',
      ],
    ),
    Question(
      'support',
      'What support do you already have?',
      kind: Ask.many,
      options: [
        'A doctor or health worker',
        'Family or friends',
        'A support group',
        'None yet',
      ],
    ),
  ],
  offer: (a, me, today) => PlanOffer(
    outcome: a['change'] == null || a['change'] == 'Not sure yet'
        ? 'Understand my drinking and decide what to change.'
        : 'My aim: ${a['change']!.toLowerCase()}.',
    notice:
        'Speak with a doctor before you change anything. If you drink heavily '
        'most days, stopping suddenly can be dangerous. If you feel shaky, '
        'confused or unwell after cutting down, get medical help straight away.',
    insight: (a['support'] ?? '').contains('None yet')
        ? 'You do not have to do this alone. A doctor is a good first person.'
        : null,
    measure: Measure.reflection,
    suggested: [
      Suggested(
        _step('Evening check-in: how was today?', minutes: 3, time: '20:00'),
        choose: Choose.time,
      ),
      Suggested(
        _step('Talk with someone who supports me', minutes: 15, days: [3]),
        on: true,
        choose: Choose.day,
      ),
      Suggested(
        _step(
          'Review how I am doing and what help I need',
          minutes: 10,
          days: _sunday,
        ),
        on: true,
        choose: Choose.day,
      ),
    ],
  ),
);

/// Something the person typed.
Resolution customResolution(String text, [LifeArea? area]) {
  final title = goalTitle(text);
  return Resolution(
    id: '',
    area: area ?? LifeArea.other,
    title: title,
    questions: [
      const Question(
        'outcome',
        'What would success look like?',
        kind: Ask.text,
        hint: 'In your own words',
      ),
      const Question(
        'first_action',
        'What is one small action you could take?',
        kind: Ask.text,
        hint: 'Something you can actually do this week',
      ),
      Question(
        'mode',
        'How should we plan this?',
        options: [for (final kind in GoalKind.values) kind.label],
      ),
      Question(
        'area',
        'Which part of life does this fit?',
        options: [for (final value in LifeArea.values) value.label],
      ),
      const Question(
        'amount',
        'What total would you like to reach?',
        kind: Ask.number,
      ),
      const Question(
        'unit',
        'Measured in',
        kind: Ask.text,
        hint: 'books, km, LKR…',
      ),
      _daysQuestion,
    ],
    offer: (a, me, today) {
      final kind =
          GoalKind.values.where((k) => k.label == a['mode']).firstOrNull ??
          guessKind(text);
      final amount = _number(a['amount']);
      final actual = kind == GoalKind.target && (amount == null || amount <= 0)
          ? GoalKind.routine
          : kind;
      final plan = buildPlan(
        GoalAnswers(
          goal: text,
          kind: actual,
          minutes: _minutes(me),
          weekdays: actual == GoalKind.project
              ? const []
              : spreadDays(_daysFrom(a['days'], me)),
          perWeek: 7,
          targetAmount: amount,
          unit: (a['unit'] ?? '').trim(),
        ),
      );
      final wanted = (a['outcome'] ?? '').trim();
      final firstAction = (a['first_action'] ?? '').trim();
      return PlanOffer(
        outcome: wanted.isEmpty ? '$title.' : wanted,
        notice: kind == GoalKind.target && actual != GoalKind.target
            ? 'Add a target amount to track a total. For now, this starts as a routine.'
            : null,
        kind: plan.kind,
        measure: plan.kind == GoalKind.target
            ? Measure.savings
            : plan.kind == GoalKind.project
            ? Measure.none
            : Measure.reflection,
        targetAmount: plan.targetAmount,
        unit: plan.unit,
        suggested: [
          for (var i = 0; i < plan.actions.length; i++)
            Suggested(
              i == 0 && firstAction.isNotEmpty && actual != GoalKind.target
                  ? plan.actions[i].copyWith(
                      title: firstAction,
                      smallTitle: 'Start with two minutes',
                    )
                  : plan.actions[i],
              on: true,
            ),
        ],
      );
    },
  );
}

/// Everything on offer, in the order it is suggested.
List<Resolution> catalog({bool includeDrinking = false}) => [
  screenTime,
  english,
  learnSomething,
  reading,
  dressing,
  confidence,
  grooming,
  money,
  earnMore,
  sleep,
  smoking,
  exercise,
  gym,
  calm,
  family,
  friends,
  career,
  businessIdeas,
  if (includeDrinking) drinking,
];

/// The saved resolution's catalog entry, or one rebuilt from its title.
Resolution resolutionFor(Goal goal) =>
    [
      ...catalog(),
      drinking,
    ].where((r) => r.id == goal.resolution).firstOrNull ??
    customResolution(goal.title, goal.area);

/// Turns the person's choices into a plan that can be saved.
GoalPlan resolutionPlan(
  Resolution resolution,
  PlanOffer offer,
  Answers answers,
  List<ActionDraft> actions,
) => GoalPlan(
  title: offer.title ?? resolution.title,
  kind: offer.kind,
  area: resolution.id.isEmpty
      ? LifeArea.values
                .where((area) => area.label == answers['area'])
                .firstOrNull ??
            resolution.area
      : resolution.area,
  actions: actions,
  deadline: offer.deadline,
  targetAmount: offer.targetAmount,
  unit: offer.unit,
  resolution: resolution.id,
  outcome: offer.outcome,
  measure: offer.measure,
  baseline: offer.baseline,
  limit: offer.limit,
  answers: answers,
  milestones: [for (final m in offer.milestones) Milestone(m)],
);
