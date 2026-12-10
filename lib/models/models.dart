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
  done;

  static GoalStatus fromWire(String? v) => GoalStatus.values.firstWhere(
    (s) => s.name == v,
    orElse: () => GoalStatus.active,
  );
}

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

class Goal {
  const Goal({
    required this.id,
    required this.userId,
    required this.title,
    required this.kind,
    required this.startDate,
    this.category = 'Custom',
    this.status = GoalStatus.active,
    this.deadline,
    this.targetAmount,
    this.unit = '',
  });

  final String id;
  final String userId;
  final String title;
  final GoalKind kind;
  final String category;
  final GoalStatus status;
  final DateTime startDate;

  /// Optional: most goals do not need one.
  final DateTime? deadline;

  /// Only for [GoalKind.target]: the total to reach.
  final double? targetAmount;
  final String unit;

  bool get isActive => status == GoalStatus.active;

  Goal copyWith({
    String? userId,
    String? title,
    GoalStatus? status,
    DateTime? deadline,
    bool clearDeadline = false,
    double? targetAmount,
  }) => Goal(
    id: id,
    userId: userId ?? this.userId,
    title: title ?? this.title,
    kind: kind,
    category: category,
    status: status ?? this.status,
    startDate: startDate,
    deadline: clearDeadline ? null : deadline ?? this.deadline,
    targetAmount: targetAmount ?? this.targetAmount,
    unit: unit,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'user_id': userId,
    'title': title,
    'kind': kind.name,
    'category': category,
    'status': status.name,
    'start_date': dateKey(startDate),
    'deadline': deadline == null ? null : dateKey(deadline!),
    'target_amount': targetAmount,
    'unit': unit,
  };

  factory Goal.fromJson(Map<String, dynamic> j) => Goal(
    id: j['id'] as String,
    userId: j['user_id'] as String,
    title: j['title'] as String,
    kind: GoalKind.fromWire(j['kind'] as String?),
    category: j['category'] as String? ?? 'Custom',
    status: GoalStatus.fromWire(j['status'] as String?),
    startDate: parseDateKey(j['start_date'] as String),
    deadline: _date(j['deadline']),
    targetAmount: j['target_amount'] == null ? null : _num(j['target_amount']),
    unit: j['unit'] as String? ?? '',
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
  );
}

/// A starting plan: what "Review your plan" shows before anything is saved.
class GoalPlan {
  const GoalPlan({
    required this.title,
    required this.kind,
    required this.actions,
    this.category = 'Custom',
    this.deadline,
    this.targetAmount,
    this.unit = '',
  });

  final String title;
  final GoalKind kind;
  final String category;
  final List<ActionDraft> actions;
  final DateTime? deadline;
  final double? targetAmount;
  final String unit;

  GoalPlan copyWith({
    String? title,
    List<ActionDraft>? actions,
    DateTime? deadline,
    bool clearDeadline = false,
    double? targetAmount,
    String? unit,
  }) => GoalPlan(
    title: title ?? this.title,
    kind: kind,
    category: category,
    actions: actions ?? this.actions,
    deadline: clearDeadline ? null : deadline ?? this.deadline,
    targetAmount: targetAmount ?? this.targetAmount,
    unit: unit ?? this.unit,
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
    return ActionLog(
      id: id,
      actionId: actionId,
      userId: userId ?? this.userId,
      date: date,
      value: value ?? this.value,
      doneSubTasks: doneSubTasks ?? this.doneSubTasks,
      status: next,
      movedTo: next == LogStatus.moved ? movedTo ?? this.movedTo : null,
      note: next == LogStatus.skipped ? note ?? this.note : null,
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
