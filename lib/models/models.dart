import '../core/utils/dates.dart';

/// How someone works towards a goal.
enum GoalKind {
  routine('Build a routine', 'Exercise, read, practise English'),
  target('Reach a target', 'Save money, read 12 books, study 50 hours'),
  project('Finish something', 'Publish an app, complete a course');

  const GoalKind(this.label, this.examples);
  final String label;
  final String examples;

  static GoalKind fromWire(String? v) => GoalKind.values.firstWhere(
    (k) => k.name == v,
    orElse: () => GoalKind.routine,
  );
}

enum GoalStatus {
  active,
  paused,
  done,

  /// Chosen during onboarding but saved for another time.
  later;

  static GoalStatus fromWire(String? v) => GoalStatus.values.firstWhere(
    (s) => s.name == v,
    orElse: () => GoalStatus.active,
  );
}

/// The parts of life someone may want to change.
enum LifeArea {
  digital('Digital balance', '📱'),
  learning('Learning', '📚'),
  confidence('Appearance and confidence', '👔'),
  money('Money', '💰'),
  wellbeing('Health', '💚'),
  fitness('Fitness', '🏋️'),
  relationships('Relationships', '🤝'),
  career('Career', '💼'),
  other('Something else', '✨');

  const LifeArea(this.label, this.emoji);
  final String label;
  final String emoji;

  static LifeArea fromWire(String? v) => LifeArea.values.firstWhere(
    (a) => a.name == v,
    orElse: () => LifeArea.other,
  );
}

/// How to tell whether a resolution is getting anywhere. Doing the steps is
/// never treated as proof of the result.
enum Measure {
  /// Only what was done.
  none,

  /// Amounts saved or repaid, logged on the goal's own action.
  savings,

  /// Hours on the phone per day; lower is better.
  screenTime,

  /// Amount spent per day.
  spending,

  /// How many times a day, to stay at or under the person's own number.
  count,

  /// Optional 1-5 answers.
  selfCheck,
  confidence,
  reflection;

  /// The limit applies to each day on its own.
  bool get hasDailyLimit => this == screenTime || this == count;

  bool get isRating =>
      this == selfCheck || this == confidence || this == reflection;

  static Measure fromWire(String? v) =>
      Measure.values.firstWhere((m) => m.name == v, orElse: () => Measure.none);
}

class Milestone {
  const Milestone(this.title, {this.doneOn});

  final String title;
  final DateTime? doneOn;

  bool get done => doneOn != null;

  Map<String, dynamic> toJson() => {
    'title': title,
    'done_on': doneOn == null ? null : dateKey(doneOn!),
  };

  factory Milestone.fromJson(Map<String, dynamic> j) =>
      Milestone(j['title'] as String, doneOn: _date(j['done_on']));
}

/// The ways someone can ask to be supported. Each one changes the app.
abstract final class Support {
  static const reminders = 'Gentle daily reminders';
  static const steps = 'Clear bite-size steps';
  static const weekly = 'Sunday weekly planning';
  static const reviews = 'AI progress reviews';
  static const all = [reminders, steps, weekly, reviews];
}

/// What onboarding learned about the person.
class AboutMe {
  const AboutMe({
    this.areas = const [],
    this.difficulties = const [],
    this.minutes,
    this.support = const [],
  });

  final List<LifeArea> areas;

  /// What usually gets in the way, in their words.
  final List<String> difficulties;

  /// Realistic minutes a day, or null for "choose later".
  final int? minutes;
  final List<String> support;

  bool get overloaded => difficulties.contains('Taking on too much');
  bool get busy => overloaded || difficulties.contains('Busy schedule');
  bool get forgets => difficulties.contains('Forgetting');
  bool get lowEnergy => difficulties.contains('Low energy');
  bool get unsureOfSteps => difficulties.contains('Unclear steps');
  bool get wantsReminders => support.contains(Support.reminders);
  bool get wantsSteps => support.contains(Support.steps);
  bool get wantsWeeklyPlan => support.contains(Support.weekly);
  bool get wantsReviews => support.contains(Support.reviews);

  Map<String, dynamic> toJson() => {
    'areas': [for (final a in areas) a.name],
    'difficulties': difficulties,
    'minutes': minutes,
    'support': support,
  };

  factory AboutMe.fromJson(Map<String, dynamic> j) => AboutMe(
    areas: [for (final a in _strings(j['areas'])) LifeArea.fromWire(a)],
    difficulties: _strings(j['difficulties']),
    minutes: _int(j['minutes']),
    support: _strings(j['support']),
  );
}

/// An outcome recorded on one day: hours, an amount, or a 1-5 answer.
class Measurement {
  const Measurement({
    required this.id,
    required this.goalId,
    required this.userId,
    required this.date,
    required this.value,
  });

  final String id;
  final String goalId;
  final String userId;
  final DateTime date;
  final double value;

  String get key => keyFor(goalId, date);
  static String keyFor(String goalId, DateTime date) =>
      '$goalId|${dateKey(date)}';

  Measurement copyWith({String? userId, double? value}) => Measurement(
    id: id,
    goalId: goalId,
    userId: userId ?? this.userId,
    date: date,
    value: value ?? this.value,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'goal_id': goalId,
    'user_id': userId,
    'log_date': dateKey(date),
    'value': value,
  };

  factory Measurement.fromJson(Map<String, dynamic> j) => Measurement(
    id: j['id'] as String,
    goalId: j['goal_id'] as String,
    userId: j['user_id'] as String,
    date: parseDateKey(j['log_date'] as String),
    value: _num(j['value']),
  );
}

Map<String, String> _stringMap(Object? v) => {
  for (final e in (v as Map? ?? const {}).entries) '${e.key}': '${e.value}',
};

List<Milestone> _milestones(Object? v) => [
  for (final m in (v as List? ?? const []))
    Milestone.fromJson(Map<String, dynamic>.from(m as Map)),
];

/// The control shown for an action. Picked automatically, never by name.
enum TrackingType {
  yesNo('yes_no'),
  targetNumber('target_number'),
  duration('duration'),
  subTasks('sub_tasks');

  const TrackingType(this.wire);
  final String wire;

  static TrackingType fromWire(String? v) => TrackingType.values.firstWhere(
    (t) => t.wire == v,
    orElse: () => TrackingType.yesNo,
  );
}

/// What happened to an action on one day. [open] covers partial effort.
enum LogStatus {
  open,
  done,
  small,
  skipped,
  moved;

  static LogStatus fromWire(String? v) => LogStatus.values.firstWhere(
    (s) => s.name == v,
    orElse: () => LogStatus.open,
  );
}

double _num(Object? v, [double fallback = 0]) =>
    v == null ? fallback : (v is num ? v.toDouble() : double.parse('$v'));

int? _int(Object? v) => v == null ? null : _num(v).round();

DateTime? _date(Object? v) => v == null ? null : parseDateKey(v as String);

List<int> _ints(Object? v) => [
  for (final i in (v as List? ?? const [])) (i as num).toInt(),
];

List<String> _strings(Object? v) => [
  for (final s in (v as List? ?? const [])) '$s',
];

/// One resolution.
class Goal {
  const Goal({
    required this.id,
    required this.userId,
    required this.title,
    required this.kind,
    required this.startDate,
    this.area = LifeArea.other,
    this.status = GoalStatus.active,
    this.deadline,
    this.targetAmount,
    this.unit = '',
    this.resolution = '',
    this.outcome = '',
    this.measure = Measure.none,
    this.baseline,
    this.limit,
    this.answers = const {},
    this.milestones = const [],
    this.visionImage,
    this.visionWhy,
  });

  final String id;
  final String userId;
  final String title;
  final GoalKind kind;
  final LifeArea area;
  final GoalStatus status;
  final DateTime startDate;

  /// Optional: most goals do not need one.
  final DateTime? deadline;

  /// Only for [GoalKind.target]: the total to reach.
  final double? targetAmount;
  final String unit;

  /// Catalog id, empty for something the user wrote.
  final String resolution;

  /// "My outcome", in plain words.
  final String outcome;
  final Measure measure;

  /// Where they started, for example hours of screen time.
  final double? baseline;

  /// What they would like to stay under.
  final double? limit;

  /// Replies to the resolution's own questions.
  final Map<String, String> answers;
  final List<Milestone> milestones;

  /// Its Vision Board cover: a built-in id, or their own photo's name. Null
  /// or empty means no card; empty is what removing one writes.
  final String? visionImage;

  /// Why it matters to them.
  final String? visionWhy;

  bool get hasVision => visionImage?.isNotEmpty ?? false;

  bool get isActive => status == GoalStatus.active;

  Milestone? get nextMilestone => milestones.where((m) => !m.done).firstOrNull;

  Goal copyWith({
    String? userId,
    String? title,
    GoalStatus? status,
    DateTime? deadline,
    bool clearDeadline = false,
    double? targetAmount,
    String? outcome,
    List<Milestone>? milestones,
    String? visionImage,
    String? visionWhy,
  }) => Goal(
    id: id,
    userId: userId ?? this.userId,
    title: title ?? this.title,
    kind: kind,
    area: area,
    status: status ?? this.status,
    startDate: startDate,
    deadline: clearDeadline ? null : deadline ?? this.deadline,
    targetAmount: targetAmount ?? this.targetAmount,
    unit: unit,
    resolution: resolution,
    outcome: outcome ?? this.outcome,
    measure: measure,
    baseline: baseline,
    limit: limit,
    answers: answers,
    milestones: milestones ?? this.milestones,
    visionImage: visionImage ?? this.visionImage,
    visionWhy: visionWhy ?? this.visionWhy,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'user_id': userId,
    'title': title,
    'kind': kind.name,
    'area': area.name,
    'status': status.name,
    'start_date': dateKey(startDate),
    'deadline': deadline == null ? null : dateKey(deadline!),
    'target_amount': targetAmount,
    'unit': unit,
    'resolution': resolution,
    'outcome': outcome,
    'measure': measure.name,
    'baseline': baseline,
    'limit_value': limit,
    'answers': answers,
    'milestones': [for (final m in milestones) m.toJson()],
    // Left out until there is a card, so nothing else depends on the columns.
    'vision_image_url': ?visionImage,
    'vision_why': ?visionWhy,
  };

  factory Goal.fromJson(Map<String, dynamic> j) => Goal(
    id: j['id'] as String,
    userId: j['user_id'] as String,
    title: j['title'] as String,
    kind: GoalKind.fromWire(j['kind'] as String?),
    area: LifeArea.fromWire(j['area'] as String?),
    status: GoalStatus.fromWire(j['status'] as String?),
    startDate: parseDateKey(j['start_date'] as String),
    deadline: _date(j['deadline']),
    targetAmount: j['target_amount'] == null ? null : _num(j['target_amount']),
    unit: j['unit'] as String? ?? '',
    resolution: j['resolution'] as String? ?? '',
    outcome: j['outcome'] as String? ?? '',
    measure: Measure.fromWire(j['measure'] as String?),
    baseline: j['baseline'] == null ? null : _num(j['baseline']),
    limit: j['limit_value'] == null ? null : _num(j['limit_value']),
    answers: _stringMap(j['answers']),
    milestones: _milestones(j['milestones']),
    visionImage: j['vision_image_url'] as String?,
    visionWhy: j['vision_why'] as String?,
  );
}

/// An action before it belongs to a goal (template, plan, or editor).
class ActionDraft {
  const ActionDraft({
    required this.title,
    this.type = TrackingType.yesNo,
    this.target = 1,
    this.unit = '',
    this.subTasks = const [],
    this.minutes,
    this.smallTitle,
    this.smallMinutes,
    this.weekdays = const [],
    this.perWeek = 7,
    this.reminderTime,
    this.monthly = false,
  });

  /// A timed session; the estimate and the timer target are the same number.
  const ActionDraft.timed(
    this.title,
    int this.minutes, {
    this.smallTitle,
    this.smallMinutes,
    this.weekdays = const [],
    this.perWeek = 7,
    this.reminderTime,
    this.monthly = false,
  }) : type = TrackingType.duration,
       target = minutes + 0.0,
       unit = 'min',
       subTasks = const [];

  final String title;
  final TrackingType type;
  final double target;
  final String unit;
  final List<String> subTasks;

  /// Rough time it takes, shown on the card.
  final int? minutes;

  /// The version for a busy day.
  final String? smallTitle;
  final int? smallMinutes;

  /// 1 (Monday) to 7. Empty means any day, [perWeek] times a week.
  final List<int> weekdays;

  /// Only on the first of the chosen weekdays in each month.
  final bool monthly;
  final int perWeek;

  /// "HH:mm" in local time, or null.
  final String? reminderTime;

  ActionDraft copyWith({
    String? title,
    int? minutes,
    String? smallTitle,
    int? smallMinutes,
    List<int>? weekdays,
    int? perWeek,
    String? reminderTime,
    bool clearReminder = false,
    bool clearSmall = false,
    bool? monthly,
  }) => ActionDraft(
    title: title ?? this.title,
    type: type,
    target: type == TrackingType.duration && minutes != null
        ? minutes.toDouble()
        : target,
    unit: unit,
    subTasks: subTasks,
    minutes: minutes ?? this.minutes,
    smallTitle: clearSmall ? null : smallTitle ?? this.smallTitle,
    smallMinutes: clearSmall ? null : smallMinutes ?? this.smallMinutes,
    weekdays: weekdays ?? this.weekdays,
    perWeek: perWeek ?? this.perWeek,
    reminderTime: clearReminder ? null : reminderTime ?? this.reminderTime,
    monthly: monthly ?? this.monthly,
  );
}

/// A starting plan: what "Review your plan" shows before anything is saved.
class GoalPlan {
  const GoalPlan({
    required this.title,
    required this.kind,
    required this.actions,
    this.area = LifeArea.other,
    this.deadline,
    this.targetAmount,
    this.unit = '',
    this.resolution = '',
    this.outcome = '',
    this.measure = Measure.none,
    this.baseline,
    this.limit,
    this.answers = const {},
    this.milestones = const [],
  });

  final String title;
  final GoalKind kind;
  final LifeArea area;
  final List<ActionDraft> actions;
  final DateTime? deadline;
  final double? targetAmount;
  final String unit;
  final String resolution;
  final String outcome;
  final Measure measure;
  final double? baseline;
  final double? limit;
  final Map<String, String> answers;
  final List<Milestone> milestones;

  GoalPlan copyWith({
    String? title,
    List<ActionDraft>? actions,
    DateTime? deadline,
    double? targetAmount,
    String? outcome,
  }) => GoalPlan(
    title: title ?? this.title,
    kind: kind,
    area: area,
    actions: actions ?? this.actions,
    deadline: deadline ?? this.deadline,
    targetAmount: targetAmount ?? this.targetAmount,
    unit: unit,
    resolution: resolution,
    outcome: outcome ?? this.outcome,
    measure: measure,
    baseline: baseline,
    limit: limit,
    answers: answers,
    milestones: milestones,
  );
}

class GoalAction {
  const GoalAction({
    required this.id,
    required this.goalId,
    required this.userId,
    required this.title,
    required this.scheduledFrom,
    this.type = TrackingType.yesNo,
    this.target = 1,
    this.unit = '',
    this.subTasks = const [],
    this.minutes,
    this.smallTitle,
    this.smallMinutes,
    this.weekdays = const [],
    this.perWeek = 7,
    this.reminderTime,
    this.monthly = false,
    this.position = 0,
  });

  final String id;
  final String goalId;
  final String userId;
  final String title;
  final TrackingType type;
  final double target;
  final String unit;
  final List<String> subTasks;
  final int? minutes;
  final String? smallTitle;
  final int? smallMinutes;
  final List<int> weekdays;
  final int perWeek;
  final String? reminderTime;
  final bool monthly;
  final int position;

  /// The current plan applies from this day. Moved forward when the plan
  /// changes or a goal resumes, so old days never turn into misses.
  final DateTime scheduledFrom;

  /// Chosen weekdays, as opposed to "any day, N times a week".
  bool get hasFixedDays => weekdays.isNotEmpty;
  int get timesPerWeek => hasFixedDays ? weekdays.length : perWeek;

  ActionDraft toDraft() => ActionDraft(
    title: title,
    type: type,
    target: target,
    unit: unit,
    subTasks: subTasks,
    minutes: minutes,
    smallTitle: smallTitle,
    smallMinutes: smallMinutes,
    weekdays: weekdays,
    perWeek: perWeek,
    reminderTime: reminderTime,
    monthly: monthly,
  );

  /// Replaces everything the user can edit with [d].
  GoalAction apply(ActionDraft d, {DateTime? scheduledFrom}) => GoalAction(
    id: id,
    goalId: goalId,
    userId: userId,
    title: d.title,
    type: d.type,
    target: d.target,
    unit: d.unit,
    subTasks: d.subTasks,
    minutes: d.minutes,
    smallTitle: d.smallTitle,
    smallMinutes: d.smallMinutes,
    weekdays: d.weekdays,
    perWeek: d.perWeek,
    reminderTime: d.reminderTime,
    monthly: d.monthly,
    position: position,
    scheduledFrom: scheduledFrom ?? this.scheduledFrom,
  );

  GoalAction copyWith({String? userId, DateTime? scheduledFrom}) => GoalAction(
    id: id,
    goalId: goalId,
    userId: userId ?? this.userId,
    title: title,
    type: type,
    target: target,
    unit: unit,
    subTasks: subTasks,
    minutes: minutes,
    smallTitle: smallTitle,
    smallMinutes: smallMinutes,
    weekdays: weekdays,
    perWeek: perWeek,
    reminderTime: reminderTime,
    monthly: monthly,
    position: position,
    scheduledFrom: scheduledFrom ?? this.scheduledFrom,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'goal_id': goalId,
    'user_id': userId,
    'title': title,
    'tracking_type': type.wire,
    'daily_target': target,
    'unit': unit,
    'sub_tasks': subTasks,
    'minutes': minutes,
    'small_title': smallTitle,
    'small_minutes': smallMinutes,
    'weekdays': weekdays,
    'per_week': perWeek,
    'reminder_time': reminderTime,
    'monthly': monthly,
    'position': position,
    'scheduled_from': dateKey(scheduledFrom),
  };

  factory GoalAction.fromJson(Map<String, dynamic> j) {
    final reminder = j['reminder_time'] as String?;
    return GoalAction(
      id: j['id'] as String,
      goalId: j['goal_id'] as String,
      userId: j['user_id'] as String,
      title: j['title'] as String,
      type: TrackingType.fromWire(j['tracking_type'] as String?),
      target: _num(j['daily_target'], 1),
      unit: j['unit'] as String? ?? '',
      subTasks: _strings(j['sub_tasks']),
      minutes: _int(j['minutes']),
      smallTitle: j['small_title'] as String?,
      smallMinutes: _int(j['small_minutes']),
      weekdays: _ints(j['weekdays']),
      perWeek: _int(j['per_week']) ?? 7,
      // Postgres returns "HH:mm:ss".
      reminderTime: reminder?.substring(0, 5),
      monthly: j['monthly'] as bool? ?? false,
      position: _int(j['position']) ?? 0,
      scheduledFrom: parseDateKey(j['scheduled_from'] as String),
    );
  }
}

/// One action on one day.
class ActionLog {
  const ActionLog({
    required this.id,
    required this.actionId,
    required this.userId,
    required this.date,
    this.value = 0,
    this.doneSubTasks = const [],
    this.status = LogStatus.open,
    this.movedTo,
    this.note,
  });

  final String id;
  final String actionId;
  final String userId;
  final DateTime date;

  /// The effort actually recorded: minutes, a count, or an amount.
  final double value;
  final List<int> doneSubTasks;
  final LogStatus status;
  final DateTime? movedTo;

  /// Optional reason for skipping. Never required.
  final String? note;

  String get key => keyFor(actionId, date);
  static String keyFor(String actionId, DateTime date) =>
      '$actionId|${dateKey(date)}';

  bool get isDone => status == LogStatus.done;

  /// The user showed up: finished it or did the smaller version.
  bool get showedUp => status == LogStatus.done || status == LogStatus.small;

  bool get hasEffort => showedUp || value > 0 || doneSubTasks.isNotEmpty;

  ActionLog copyWith({
    String? userId,
    double? value,
    List<int>? doneSubTasks,
    LogStatus? status,
    DateTime? movedTo,
    String? note,
  }) {
    final next = status ?? this.status;
    // A note written before anything happened stays. A reason or marker tied
    // to an earlier status does not outlive it.
    final stale = next != this.status && this.status != LogStatus.open;
    return ActionLog(
      id: id,
      actionId: actionId,
      userId: userId ?? this.userId,
      date: date,
      value: value ?? this.value,
      doneSubTasks: doneSubTasks ?? this.doneSubTasks,
      status: next,
      movedTo: next == LogStatus.moved ? movedTo ?? this.movedTo : null,
      note: next == LogStatus.moved
          ? null
          : note ?? (stale ? null : this.note),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'action_id': actionId,
    'user_id': userId,
    'log_date': dateKey(date),
    'logged_value': value,
    'completed_sub_tasks': doneSubTasks,
    'status': status.name,
    'moved_to': movedTo == null ? null : dateKey(movedTo!),
    'note': note,
  };

  factory ActionLog.fromJson(Map<String, dynamic> j) => ActionLog(
    id: j['id'] as String,
    actionId: j['action_id'] as String,
    userId: j['user_id'] as String,
    date: parseDateKey(j['log_date'] as String),
    value: _num(j['logged_value']),
    doneSubTasks: _ints(j['completed_sub_tasks']),
    status: LogStatus.fromWire(j['status'] as String?),
    movedTo: _date(j['moved_to']),
    note: j['note'] as String?,
  );
}

/// Server-owned account facts. The app only reads these.
class Profile {
  const Profile({
    required this.id,
    this.email = '',
    this.isPro = false,
    this.proExpiresAt,
    this.aiTrialUsed = 0,
    this.aiMonth,
    this.aiMonthCount = 0,
  });

  final String id;
  final String email;
  final bool isPro;
  final DateTime? proExpiresAt;

  /// Free trial AI requests used.
  final int aiTrialUsed;

  /// "yyyy-MM" of [aiMonthCount].
  final String? aiMonth;
  final int aiMonthCount;

  /// Pro flag from the server, ignoring an already-expired subscription in case
  /// the expiry webhook is late.
  bool get hasActivePro =>
      isPro && (proExpiresAt == null || proExpiresAt!.isAfter(DateTime.now()));

  Profile copyWith({
    bool? isPro,
    int? aiTrialUsed,
    String? aiMonth,
    int? aiMonthCount,
  }) => Profile(
    id: id,
    email: email,
    isPro: isPro ?? this.isPro,
    proExpiresAt: proExpiresAt,
    aiTrialUsed: aiTrialUsed ?? this.aiTrialUsed,
    aiMonth: aiMonth ?? this.aiMonth,
    aiMonthCount: aiMonthCount ?? this.aiMonthCount,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'is_pro': isPro,
    'pro_expires_at': proExpiresAt?.toIso8601String(),
    'ai_trial_used': aiTrialUsed,
    'ai_month': aiMonth,
    'ai_month_count': aiMonthCount,
  };

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
    id: j['id'] as String,
    email: j['email'] as String? ?? '',
    isPro: j['is_pro'] as bool? ?? false,
    proExpiresAt: j['pro_expires_at'] == null
        ? null
        : DateTime.parse(j['pro_expires_at'] as String),
    aiTrialUsed: _int(j['ai_trial_used']) ?? 0,
    aiMonth: j['ai_month'] as String?,
    aiMonthCount: _int(j['ai_month_count']) ?? 0,
  );
}
