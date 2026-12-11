import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../core/config/env.dart';
import '../core/database/local_store.dart';
import '../core/database/outbox.dart';
import '../core/utils/dates.dart';
import '../domain/catalog.dart';
import '../domain/coach.dart';
import '../domain/schedule.dart';
import '../domain/sprint.dart';
import '../domain/vision.dart';
import '../models/models.dart';
import '../services/ai.dart';
import '../services/goal_builder.dart';
import '../services/notification_service.dart';
import '../services/revenuecat_service.dart';
import '../services/supabase_service.dart';
import '../services/vision_photos.dart';

final localStoreProvider = Provider<LocalStore>(
  (_) => throw UnimplementedError('override in main'),
);

/// Null in demo mode.
final supabaseProvider = Provider<SupabaseService?>(
  (_) => Env.hasSupabase ? SupabaseService() : null,
);

final billingProvider = Provider((_) => BillingService());
final notificationProvider = Provider((_) => NotificationService());

/// Injectable clock for tests.
final clockProvider = Provider<DateTime Function()>((_) => DateTime.now);

final appProvider = NotifierProvider<AppController, AppData>(AppController.new);

class AppData {
  const AppData({
    required this.today,
    required this.ownerId,
    this.email,
    this.signedIn = false,
    this.profile,
    this.goals = const [],
    this.actions = const [],
    this.logs = const {},
    this.about = const AboutMe(),
    this.measurements = const {},
    this.blockers = const {},
    this.timers = const {},
    this.themeMode = ThemeMode.system,
    this.overviewTime,
    this.showStreaks = false,
    this.storePro = false,
    this.syncing = false,
    this.unsynced = 0,
    this.focusId,
    this.eveningTime,
    this.praise = true,
    this.feelings = const {},
  });

  final DateTime today;

  /// Stamped on every row: a random id until the user signs in.
  final String ownerId;

  /// Null for someone who has never signed in.
  final String? email;
  final bool signedIn;
  final Profile? profile;
  final List<Goal> goals;
  final List<GoalAction> actions;

  /// Keyed by `actionId|yyyy-MM-dd`.
  final Map<String, ActionLog> logs;

  /// What onboarding learned. Stays on this phone.
  final AboutMe about;

  /// Recorded outcomes, keyed by `goalId|yyyy-MM-dd`.
  final Map<String, Measurement> measurements;

  /// What got in the way, keyed by the Monday of that week.
  final Map<String, List<String>> blockers;

  /// Running timers: action id to start time.
  final Map<String, DateTime> timers;
  final ThemeMode themeMode;

  /// "HH:mm" of the daily overview notification, or null when off.
  final String? overviewTime;
  final bool showStreaks;

  /// Entitlement reported by the store SDK (ahead of the server webhook).
  final bool storePro;
  final bool syncing;

  /// Changes the server refused.
  final int unsynced;

  /// The resolution they chose to look at.
  final String? focusId;

  /// "HH:mm" of the evening "did you do it?" notification, or null when off.
  final String? eveningTime;

  /// Whether a good day is mentioned in the next morning's notification.
  final bool praise;

  /// How a step felt ("easy", "okay" or "hard"), keyed like [logs]. Stays on
  /// this phone.
  final Map<String, String> feelings;

  /// The one resolution Today, Journey and My plan are about.
  Goal? get focus =>
      activeGoals.where((g) => g.id == focusId).firstOrNull ??
      activeGoals.firstOrNull;

  bool get isGuest => email == null;
  bool get isPro => storePro || (profile?.hasActivePro ?? false);

  List<Goal> get activeGoals => [
    for (final g in goals)
      if (g.isActive) g,
  ];

  bool get canAddGoal =>
      isPro || activeGoals.length < AppConfig.freeActiveGoals;

  /// Missed days made up in the current month.
  int get recoveriesUsed {
    final month = dateKey(today).substring(0, 7);
    return logs.values
        .where(
          (l) =>
              l.note == recoveredNote &&
              // The record is for the day before it was made up.
              dateKey(addDays(l.date, 1)).startsWith(month),
        )
        .length;
  }

  bool get canRecover => isPro || recoveriesUsed < AppConfig.freeRecoveries;

  /// The board opens once there has been a sprint to put on it.
  bool get visionUnlocked => goals.any((g) => g.status != GoalStatus.later);

  /// Running sprints first, then waiting ideas, then the rest.
  List<Goal> get visionCards {
    int rank(Goal g) => switch (g.status) {
      GoalStatus.active => 0,
      GoalStatus.later => 1,
      GoalStatus.paused => 2,
      GoalStatus.done => 3,
    };
    return goals.where((g) => g.hasVision).toList()
      ..sort((a, b) => rank(a).compareTo(rank(b)));
  }

  /// What stops [goal] having [image] as its cover, if anything.
  VisionResult? visionBlock(Goal goal, String image) {
    final others = visionCards.where((g) => g.id != goal.id);
    if (goal.status == GoalStatus.later &&
        others.where((g) => g.status == GoalStatus.later).length >=
            maxFutureCards) {
      return VisionResult.backlogFull;
    }
    // A photo they already have stays theirs, whatever their plan is now.
    if (!isPro &&
        image != goal.visionImage &&
        image.startsWith(photoPrefix) &&
        others.where((g) => g.visionImage!.startsWith(photoPrefix)).length >=
            freePhotoCards) {
      return VisionResult.needsPro;
    }
    return null;
  }

  Consistency get consistency =>
      Consistency(planner, measurements: measurements);

  Consistency consistencyOf(Goal goal) =>
      Consistency(planner, measurements: measurements, only: goal);

  int get aiRequestsLeft {
    if (isPro) {
      final month = dateKey(today).substring(0, 7);
      final used = profile?.aiMonth == month ? profile!.aiMonthCount : 0;
      return math.max(0, AppConfig.proAiMonthly - used);
    }
    return math.max(0, AppConfig.freeAiTrial - (profile?.aiTrialUsed ?? 0));
  }

  Planner get planner =>
      Planner(goals: goals, actions: actions, logs: logs, today: today);

  /// Outcomes recorded for one resolution, oldest first.
  List<Measurement> measurementsOf(String goalId) =>
      measurements.values.where((m) => m.goalId == goalId).toList()
        ..sort((a, b) => a.date.compareTo(b.date));

  Goal? goal(String id) => goals.where((g) => g.id == id).firstOrNull;
  GoalAction? action(String id) => actions.where((a) => a.id == id).firstOrNull;
  ActionLog? logFor(String actionId, DateTime date) =>
      logs[ActionLog.keyFor(actionId, date)];

  AppData copyWith({
    DateTime? today,
    String? ownerId,
    String? email,
    bool? signedIn,
    Profile? profile,
    List<Goal>? goals,
    List<GoalAction>? actions,
    Map<String, ActionLog>? logs,
    AboutMe? about,
    Map<String, Measurement>? measurements,
    Map<String, List<String>>? blockers,
    Map<String, DateTime>? timers,
    ThemeMode? themeMode,
    String? overviewTime,
    bool clearOverview = false,
    bool? showStreaks,
    bool? storePro,
    bool? syncing,
    int? unsynced,
    String? focusId,
    String? eveningTime,
    bool clearEvening = false,
    bool? praise,
    Map<String, String>? feelings,
  }) => AppData(
    today: today ?? this.today,
    ownerId: ownerId ?? this.ownerId,
    email: email ?? this.email,
    signedIn: signedIn ?? this.signedIn,
    profile: profile ?? this.profile,
    goals: goals ?? this.goals,
    actions: actions ?? this.actions,
    logs: logs ?? this.logs,
    about: about ?? this.about,
    measurements: measurements ?? this.measurements,
    blockers: blockers ?? this.blockers,
    timers: timers ?? this.timers,
    themeMode: themeMode ?? this.themeMode,
    overviewTime: clearOverview ? null : overviewTime ?? this.overviewTime,
    showStreaks: showStreaks ?? this.showStreaks,
    storePro: storePro ?? this.storePro,
    syncing: syncing ?? this.syncing,
    unsynced: unsynced ?? this.unsynced,
    focusId: focusId ?? this.focusId,
    eveningTime: clearEvening ? null : eveningTime ?? this.eveningTime,
    praise: praise ?? this.praise,
    feelings: feelings ?? this.feelings,
  );
}

class AppController extends Notifier<AppData> {
  static const _uuid = Uuid();

  late LocalStore _store;
  late Outbox _outbox;
  SupabaseService? _remote;

  DateTime get _now => ref.read(clockProvider)();

  @override
  AppData build() {
    _store = ref.watch(localStoreProvider);
    _remote = ref.watch(supabaseProvider);
    _outbox = Outbox(_store);

    final data = _load();
    // A verified OTP can survive an app restart while password setup is open.
    // Any unrelated Supabase session is discarded before the next auth action.
    if (!data.signedIn &&
        _remote?.userId != null &&
        pendingVerifiedEmail == null) {
      unawaited(
        _remote!.signOut().catchError((Object e) {
          debugPrint('Could not clear an unfinished auth session: $e');
        }),
      );
    }
    // Server-side sign-out (revoked session). Everything stays on the phone and
    // keeps queueing until the same account signs in again.
    final expiry = _remote?.signedOut.listen((_) {
      if (!state.signedIn) return;
      state = state.copyWith(signedIn: false, syncing: false);
      unawaited(_saveSession());
    });
    ref.onDispose(() => expiry?.cancel());
    // Network and plugin work must not delay the first frame.
    Future.microtask(data.signedIn ? _afterSignIn : refresh);
    return data;
  }

  Map<String, dynamic> get _settings => _store.read('settings') ?? const {};

  Future<void> _setting(String key, Object? value) =>
      _store.write('settings', {..._settings, key: value});

  /// The cached session and rows. A first launch gets a random local owner.
  AppData _load() {
    final session = _store.read('session');
    var ownerId = session?['ownerId'] as String?;
    if (ownerId == null) {
      ownerId = _uuid.v4();
      unawaited(_store.write('session', {'ownerId': ownerId}));
    }
    var email = session?['email'] as String?;
    var signedIn = session?['signedIn'] as bool? ?? false;
    // A demo sign-in never reached a server. Once there is one, that person is
    // still a guest, so their first real sign-in keeps what they made.
    final fromDemo =
        _remote != null &&
        email != null &&
        ownerId == _uuid.v5(Namespace.url.value, email.toLowerCase());
    if (fromDemo) email = null;
    if (signedIn && _remote != null && _remote!.userId != ownerId) {
      signedIn = false;
    }

    final saved = _store.read('data');
    // Never show one account's cache to another.
    final data = saved?['userId'] == ownerId ? saved : null;
    List<T> rows<T>(String key, T Function(Map<String, dynamic>) parse) => [
      for (final r in (data?[key] as List? ?? const []))
        parse(Map<String, dynamic>.from(r as Map)),
    ];
    final profile = data?['profile'] as Map?;
    final timers = _store.read('timers') ?? const {};
    final settings = _settings;
    return AppData(
      today: dateOnly(_now),
      ownerId: ownerId,
      email: email,
      signedIn: signedIn,
      themeMode: ThemeMode.values.firstWhere(
        (m) => m.name == settings['theme'],
        orElse: () => ThemeMode.system,
      ),
      overviewTime: settings['overview'] as String?,
      showStreaks: settings['streaks'] as bool? ?? true,
      // A simulated purchase must not carry over either.
      profile: profile != null && !fromDemo
          ? Profile.fromJson(Map<String, dynamic>.from(profile))
          : Profile(id: ownerId, email: email ?? ''),
      goals: rows('goals', Goal.fromJson),
      actions: rows('actions', GoalAction.fromJson),
      logs: {for (final l in rows('logs', ActionLog.fromJson)) l.key: l},
      about: AboutMe.fromJson(
        Map<String, dynamic>.from(data?['about'] as Map? ?? const {}),
      ),
      measurements: {
        for (final m in rows('measurements', Measurement.fromJson)) m.key: m,
      },
      blockers: {
        for (final e in (data?['blockers'] as Map? ?? const {}).entries)
          '${e.key}': [for (final v in e.value as List) '$v'],
      },
      timers: {
        for (final e in timers.entries) e.key: DateTime.parse('${e.value}'),
      },
      unsynced: _outbox.rejected.length,
      focusId: settings['focus'] as String?,
      eveningTime: settings['evening'] as String?,
      praise: settings['praise'] as bool? ?? true,
      feelings: {
        for (final e in (data?['feelings'] as Map? ?? const {}).entries)
          '${e.key}': '${e.value}',
      },
    );
  }

  Future<void> _saveSession() => _store.write('session', {
    'ownerId': state.ownerId,
    'email': state.email,
    'signedIn': state.signedIn,
  });

  Future<void> _persist() => _store.write('data', {
    'userId': state.ownerId,
    'profile': state.profile?.toJson(),
    'goals': [for (final g in state.goals) g.toJson()],
    'actions': [for (final a in state.actions) a.toJson()],
    'logs': [for (final l in state.logs.values) l.toJson()],
    'about': state.about.toJson(),
    'measurements': [for (final m in state.measurements.values) m.toJson()],
    'blockers': state.blockers,
    'feelings': state.feelings,
  });

  /// Someone who never signed in has nothing to queue: sign-in uploads it all.
  Future<void> _queue(
    String table,
    String key,
    Map<String, dynamic> row, {
    bool delete = false,
  }) async {
    if (_remote == null || state.isGuest) return;
    await _outbox.add(
      SyncOp(table: table, key: key, row: row, isDelete: delete),
    );
  }

  Future<void> _queueGoal(Goal g) => _queue('goals', g.id, g.toJson());
  Future<void> _queueAction(GoalAction a) =>
      _queue('actions', a.id, a.toJson());

  // ---------------------------------------------------------------- session

  Future<void> sendOtp(String email, {bool reset = false}) async {
    _requireBackend();
    if (!state.signedIn && _remote?.userId != null) {
      await _remote!.signOut();
    }
    await _setting('verifiedEmail', null);
    await _setting('verifiedNextPlan', null);
    final address = email.trim().toLowerCase();
    if (reset) {
      await _remote?.sendResetCode(address);
    } else {
      await _remote?.sendOtp(address);
    }
  }

  /// Without a server, sign-in only exists in demo builds.
  void _requireBackend() {
    if (_remote == null && !Env.isDemo) {
      throw const BackendError('Sign-in is not configured.');
    }
  }

  /// Proves the email address. [setPassword] finishes signing in.
  Future<void> verifyCode(
    String email,
    String code, {
    bool reset = false,
    bool nextPlan = false,
  }) async {
    _requireBackend();
    final address = email.trim().toLowerCase();
    await _remote?.verifyOtp(address, code, reset: reset);
    if (_remote != null &&
        (_remote!.userId == null || _remote!.email?.toLowerCase() != address)) {
      throw const BackendError(
        'Could not confirm this email. Request a new code and try again.',
      );
    }
    if (_remote != null) {
      await _setting('verifiedEmail', address);
      await _setting('verifiedNextPlan', nextPlan);
    }
  }

  String? get pendingVerifiedEmail {
    final address = _settings['verifiedEmail'] as String?;
    if (address == null || _remote?.userId == null) return null;
    return _remote!.email?.toLowerCase() == address ? address : null;
  }

  bool get pendingNextPlan => _settings['verifiedNextPlan'] == true;

  /// Both return how many goals had to be paused to fit the free plan.
  Future<int> setPassword(String email, String password) async {
    _requireBackend();
    if (_remote != null && pendingVerifiedEmail != email.trim().toLowerCase()) {
      throw const BackendError('Verify your email before setting a password.');
    }
    await _remote?.setPassword(password);
    final paused = await _connect(email);
    await _setting('verifiedEmail', null);
    await _setting('verifiedNextPlan', null);
    return paused;
  }

  Future<int> logIn(String email, String password) async {
    _requireBackend();
    await _remote?.signInWithPassword(email, password);
    return _connect(email);
  }

  /// A verified email with no password saved yet: drop that session.
  Future<void> abandonSignIn() async {
    if (state.signedIn) return;
    await _setting('verifiedEmail', null);
    await _setting('verifiedNextPlan', null);
    try {
      await _remote?.signOut();
    } catch (e) {
      debugPrint('Sign-out cleanup failed: $e');
    }
  }

  Future<int> _connect(String email) async {
    final remote = _remote;
    final userId = remote != null
        ? remote.userId!
        : _uuid.v5(Namespace.url.value, email.toLowerCase());

    var paused = 0;
    if (state.isGuest) {
      paused = await _adopt(userId, email);
    } else if (state.ownerId != userId) {
      // A different account on this phone starts from a clean slate.
      await _wipe();
      await _store.write('session', {
        'ownerId': userId,
        'email': email,
        'signedIn': true,
      });
      state = _load().copyWith(signedIn: true, syncing: remote != null);
    } else {
      state = state.copyWith(signedIn: true, email: email);
    }
    await _saveSession();
    await _persist();
    await _afterSignIn();
    return paused;
  }

  /// Moves everything made before signing in over to the account.
  Future<int> _adopt(String userId, String email) async {
    var existingActive = 0;
    var pro = state.isPro;
    final remote = _remote;
    if (remote != null) {
      try {
        final snap = await remote.pull();
        existingActive = snap.goals.where((g) => g.isActive).length;
        pro = pro || (snap.profile?.hasActivePro ?? false);
      } catch (e) {
        debugPrint('Could not check the account before upload: $e');
      }
    }

    var room = AppConfig.freeActiveGoals - existingActive;
    var paused = 0;
    final goals = <Goal>[];
    for (final g in state.goals) {
      var next = g.copyWith(userId: userId);
      if (next.isActive && !pro) {
        if (room > 0) {
          room--;
        } else {
          next = next.copyWith(status: GoalStatus.paused);
          paused++;
        }
      }
      goals.add(next);
    }
    state = state.copyWith(
      ownerId: userId,
      email: email,
      signedIn: true,
      syncing: remote != null,
      profile: Profile(
        id: userId,
        email: email,
        isPro: state.profile?.isPro ?? false,
        aiTrialUsed: state.profile?.aiTrialUsed ?? 0,
      ),
      goals: goals,
      actions: [for (final a in state.actions) a.copyWith(userId: userId)],
      logs: {
        for (final e in state.logs.entries)
          e.key: e.value.copyWith(userId: userId),
      },
      measurements: {
        for (final e in state.measurements.entries)
          e.key: e.value.copyWith(userId: userId),
      },
    );
    // Parents first.
    for (final g in state.goals) {
      await _queueGoal(g);
    }
    for (final a in state.actions) {
      await _queueAction(a);
    }
    for (final l in state.logs.values) {
      await _queue('daily_logs', l.key, l.toJson());
    }
    for (final m in state.measurements.values) {
      await _queue('measurements', m.key, m.toJson());
    }
    return paused;
  }

  Future<void> _afterSignIn() async {
    if (!ref.mounted || !state.signedIn) return;
    final userId = state.ownerId;
    try {
      await ref.read(billingProvider).logIn(userId, (isPro) {
        if (state.ownerId == userId) state = state.copyWith(storePro: isPro);
      });
    } catch (e) {
      debugPrint('Billing unavailable: $e');
    }
    if (ref.mounted) await refresh();
  }

  Future<void> signOut() async {
    await sync();
    try {
      await ref.read(billingProvider).logOut();
      await _remote?.signOut();
    } catch (e) {
      debugPrint('Sign-out cleanup failed: $e');
    }
    await _reset();
  }

  Future<void> deleteAccount() async {
    await _remote?.deleteAccount();
    try {
      await ref.read(billingProvider).logOut();
      await _remote?.signOut();
    } catch (e) {
      debugPrint('Sign-out cleanup failed: $e');
    }
    await _reset();
  }

  /// Local writes that have not reached the server yet.
  int get pendingChanges => _outbox.pending.length;

  /// Removes everything from this phone and starts as a new person.
  Future<void> _reset() async {
    await _wipe();
    await _store.write('session', {'ownerId': _uuid.v4()});
    state = _load();
    await _reschedule();
  }

  /// "Erase everything" for someone without an account.
  Future<void> eraseDevice() => _reset();

  Future<void> _wipe() async {
    final settings = _store.read('settings');
    await _outbox.clear();
    await _store.clear();
    // Their photos go with everything else.
    await _photos.clear();
    if (settings != null) await _store.write('settings', settings);
  }

  // ------------------------------------------------------------------- sync

  /// Called on launch and whenever the app returns to the foreground.
  Future<void> refresh() async {
    if (!ref.mounted) return;
    state = state.copyWith(today: dateOnly(_now));
    await sync(pull: true);
    if (!ref.mounted) return;
    await _reschedule();
  }

  Future<void> sync({bool pull = false}) async {
    final remote = _remote;
    if (remote == null || !state.signedIn) return;
    final userId = state.ownerId;
    state = state.copyWith(syncing: true);
    try {
      await _outbox.flush(remote.push, SupabaseService.isPermanent);
      if (pull) {
        final snap = await remote.pull();
        if (!ref.mounted || state.ownerId != userId) return;
        _merge(snap);
        await _persist();
      }
    } catch (e) {
      // Offline is normal here; queued writes retry on the next sync.
      debugPrint('Sync postponed: $e');
    } finally {
      if (ref.mounted && state.ownerId == userId) {
        state = state.copyWith(
          syncing: false,
          unsynced: _outbox.rejected.length,
        );
      }
    }
  }

  void _merge(RemoteSnapshot snap) {
    Iterable<SyncOp> unsynced(String table) => [
      ..._outbox.pending,
      ..._outbox.rejected,
    ].where((o) => o.table == table);

    state = state.copyWith(
      profile: snap.profile,
      goals: mergeRows<Goal>(
        local: {for (final g in state.goals) g.id: g},
        remote: {for (final g in snap.goals) g.id: g},
        unsynced: unsynced('goals'),
      ).values.toList()..sort((a, b) => a.startDate.compareTo(b.startDate)),
      actions: mergeRows<GoalAction>(
        local: {for (final a in state.actions) a.id: a},
        remote: {for (final a in snap.actions) a.id: a},
        unsynced: unsynced('actions'),
      ).values.toList(),
      logs: mergeRows<ActionLog>(
        local: state.logs,
        remote: {for (final l in snap.logs) l.key: l},
        unsynced: unsynced('daily_logs'),
      ),
      measurements: mergeRows<Measurement>(
        local: state.measurements,
        remote: {for (final m in snap.measurements) m.key: m},
        unsynced: unsynced('measurements'),
      ),
    );
  }

  Future<void> _reschedule() async {
    if (!ref.mounted) return;
    try {
      await ref
          .read(notificationProvider)
          .reschedule(
            buildReminders(
              state.planner,
              weeklyPlanning: state.about.wantsWeeklyPlan,
              overviewTime: state.overviewTime,
              eveningTime: state.eveningTime,
              praise: _praiseLine(),
              now: _now,
            ),
          );
    } catch (e) {
      debugPrint('Reminders not scheduled: $e');
    }
  }

  void _syncSoon() => unawaited(sync());

  /// What tomorrow morning can honestly say about today, or null.
  String? _praiseLine() {
    final goal = state.focus;
    if (!state.praise || goal == null) return null;
    final shown = state.planner
        .itemsOn(state.today)
        .any((i) => i.goal.id == goal.id && i.completed);
    if (!shown) return null;
    final streak = state.consistencyOf(goal).streak;
    return state.showStreaks && streak > 1
        ? 'Brilliant. $streak days in a row.'
        : 'Well done yesterday.';
  }

  /// Chooses the resolution the screens are about.
  Future<void> setFocus(String goalId) async {
    state = state.copyWith(focusId: goalId);
    await _setting('focus', goalId);
    await _reschedule();
  }

  Future<void> setFeeling(GoalAction a, DateTime date, String feeling) async {
    state = state.copyWith(
      feelings: {...state.feelings, ActionLog.keyFor(a.id, date): feeling},
    );
    await _persist();
  }

  Future<void> setEveningTime(String? time) async {
    state = time == null
        ? state.copyWith(clearEvening: true)
        : state.copyWith(eveningTime: time);
    await _setting('evening', time);
    await _reschedule();
  }

  Future<void> setPraise(bool praise) async {
    state = state.copyWith(praise: praise);
    await _setting('praise', praise);
    await _reschedule();
  }

  // ------------------------------------------------------------------ goals

  Future<void> setAbout(AboutMe about) async {
    state = state.copyWith(about: about);
    await _persist();
    await _reschedule();
  }

  Goal _goalFrom(GoalPlan plan, String id, GoalStatus status) => Goal(
    id: id,
    userId: state.ownerId,
    title: _clip(plan.title, 80),
    kind: plan.kind,
    area: plan.area,
    status: status,
    startDate: state.today,
    deadline: plan.deadline,
    targetAmount: plan.targetAmount,
    unit: plan.unit,
    resolution: plan.resolution,
    outcome: _clip(plan.outcome, 200),
    measure: plan.measure,
    baseline: plan.baseline,
    limit: plan.limit,
    answers: plan.answers,
    milestones: plan.milestones,
  );

  /// Starts a resolution, or returns null when the free limit is reached.
  /// [replaceId] starts one that was saved for later.
  Future<Goal?> createGoal(GoalPlan plan, {String? replaceId}) async {
    if (!state.canAddGoal) return null;
    final before = replaceId == null ? null : state.goal(replaceId);
    final goal = _goalFrom(
      plan,
      replaceId ?? _uuid.v4(),
      GoalStatus.active,
    ).copyWith(visionImage: before?.visionImage, visionWhy: before?.visionWhy);
    final actions = [
      for (var i = 0; i < plan.actions.length; i++)
        _actionFrom(plan.actions[i], goal.id, i),
    ];
    state = state.copyWith(
      goals: [
        for (final g in state.goals)
          if (g.id != goal.id) g,
        goal,
      ],
      actions: [...state.actions, ...actions],
    );
    await _persist();
    await _queueGoal(goal);
    for (final a in actions) {
      await _queueAction(a);
    }
    await _setting('onboarded', true);
    await _reschedule();
    _syncSoon();
    return goal;
  }

  // ------------------------------------------------------------ vision board

  VisionPhotos get _photos => ref.read(visionPhotosProvider);

  /// Puts a cover and a reason on a resolution.
  Future<VisionResult> saveVision(
    Goal goal, {
    required String image,
    required String why,
  }) async {
    final current = state.goal(goal.id) ?? goal;
    final blocked = state.visionBlock(current, image);
    if (blocked != null) return blocked;
    await updateGoal(
      current.copyWith(visionImage: image, visionWhy: _clip(why.trim(), 140)),
    );
    if (current.visionImage != image) {
      await _photos.delete(current.visionImage);
    }
    return VisionResult.saved;
  }

  /// A card for something not started: it is saved for later.
  Future<VisionResult> pinFutureIdea(
    GoalPlan idea, {
    required String image,
    required String why,
  }) async {
    final goal = _goalFrom(idea, _uuid.v4(), GoalStatus.later);
    final blocked = state.visionBlock(goal, image);
    if (blocked != null) return blocked;
    final pinned = goal.copyWith(
      visionImage: image,
      visionWhy: _clip(why.trim(), 140),
    );
    state = state.copyWith(goals: [...state.goals, pinned]);
    await _persist();
    await _queueGoal(pinned);
    _syncSoon();
    return VisionResult.saved;
  }

  /// Takes the card off the board. The resolution stays.
  Future<void> removeVision(Goal goal) async {
    final current = state.goal(goal.id) ?? goal;
    // The reason stays: it is also shown on Today and in praise.
    await updateGoal(current.copyWith(visionImage: ''));
    await _photos.delete(current.visionImage);
  }

  /// The weekly check-in's answer to "what got in the way?".
  Future<void> saveBlockers(DateTime week, List<String> reasons) async {
    state = state.copyWith(
      blockers: {...state.blockers, dateKey(weekStart(week)): reasons},
    );
    await _persist();
  }

  /// Makes up a missed day. False when this month's free one is used.
  Future<bool> recover(GoalAction a, DateTime date) async {
    if (!state.canRecover) return false;
    final log = _logOn(a, date);
    await _saveLog(
      log.copyWith(
        status: LogStatus.done,
        note: recoveredNote,
        value: switch (a.type) {
          TrackingType.duration ||
          TrackingType.targetNumber => math.max(log.value, a.target),
          _ => log.value,
        },
        doneSubTasks: a.type == TrackingType.subTasks
            ? [for (var i = 0; i < a.subTasks.length; i++) i]
            : null,
      ),
    );
    return true;
  }

  /// An optional note on one day's record.
  Future<void> addNote(GoalAction a, String note, {DateTime? date}) {
    final log = _logOn(a, date);
    // The marker for a made-up day stays.
    if (log.note == recoveredNote) return Future.value();
    return _saveLog(log.copyWith(note: _clip(note.trim(), 200)));
  }

  /// Keeps resolutions for another time: no plan, no daily steps, no limit.
  Future<void> saveForLater(List<GoalPlan> plans) async {
    final known = {for (final g in state.goals) g.title.toLowerCase()};
    final added = [
      for (final p in plans)
        if (known.add(p.title.toLowerCase()))
          _goalFrom(p, _uuid.v4(), GoalStatus.later),
    ];
    if (added.isEmpty) return;
    state = state.copyWith(goals: [...state.goals, ...added]);
    await _persist();
    for (final g in added) {
      await _queueGoal(g);
    }
    _syncSoon();
  }

  Future<void> toggleMilestone(Goal goal, int index) {
    final m = goal.milestones[index];
    return updateGoal(
      goal.copyWith(
        milestones: [
          for (var i = 0; i < goal.milestones.length; i++)
            i == index
                ? Milestone(m.title, doneOn: m.done ? null : state.today)
                : goal.milestones[i],
        ],
      ),
    );
  }

  Future<void> addMilestone(Goal goal, String title) => updateGoal(
    goal.copyWith(
      milestones: [...goal.milestones, Milestone(_clip(title.trim(), 80))],
    ),
  );

  /// Records how things are: hours, an amount, or a 1-5 answer. Null removes
  /// the day's record.
  Future<void> logMeasure(Goal goal, double? value, {DateTime? date}) async {
    final day = date ?? state.today;
    final key = Measurement.keyFor(goal.id, day);
    final id = _uuid.v5(
      Namespace.url.value,
      '${goal.id}/measure/${dateKey(day)}',
    );
    final next = {...state.measurements};
    Measurement? entry;
    if (value == null) {
      next.remove(key);
    } else {
      entry = Measurement(
        id: id,
        goalId: goal.id,
        userId: state.ownerId,
        date: day,
        value: value,
      );
      next[key] = entry;
    }
    state = state.copyWith(measurements: next);
    await _persist();
    await _queue(
      'measurements',
      key,
      entry?.toJson() ?? {'id': id},
      delete: entry == null,
    );
    _syncSoon();
  }

  static String _clip(String text, int max) =>
      text.length > max ? text.substring(0, max) : text;

  GoalAction _actionFrom(ActionDraft d, String goalId, int position) =>
      GoalAction(
        id: _uuid.v4(),
        goalId: goalId,
        userId: state.ownerId,
        title: '',
        position: position,
        scheduledFrom: state.today,
      ).apply(d.copyWith(title: _clip(d.title, 80)));

  Future<void> updateGoal(Goal goal) async {
    state = state.copyWith(
      goals: [for (final g in state.goals) g.id == goal.id ? goal : g],
    );
    await _persist();
    await _queueGoal(goal);
    await _reschedule();
    _syncSoon();
  }

  /// Pause, resume or finish. Returns false when resuming would pass the free
  /// limit.
  Future<bool> setStatus(Goal goal, GoalStatus status) async {
    final resuming = status == GoalStatus.active && !goal.isActive;
    if (resuming && !state.canAddGoal) return false;
    if (resuming) {
      // Start again from today, so the pause never shows up as misses.
      final restarted = [
        for (final a in state.actions)
          if (a.goalId == goal.id) a.copyWith(scheduledFrom: state.today),
      ];
      final byId = {for (final a in restarted) a.id: a};
      state = state.copyWith(
        actions: [for (final a in state.actions) byId[a.id] ?? a],
      );
      for (final a in restarted) {
        await _queueAction(a);
      }
    }
    await updateGoal(goal.copyWith(status: status));
    return true;
  }

  Future<void> deleteGoal(Goal goal) async {
    final ids = {
      for (final a in state.actions)
        if (a.goalId == goal.id) a.id,
    };
    state = state.copyWith(
      goals: state.goals.where((g) => g.id != goal.id).toList(),
      actions: state.actions.where((a) => a.goalId != goal.id).toList(),
      logs: {
        for (final e in state.logs.entries)
          if (!ids.contains(e.value.actionId)) e.key: e.value,
      },
      measurements: {
        for (final e in state.measurements.entries)
          if (e.value.goalId != goal.id) e.key: e.value,
      },
    );
    await _persist();
    await _outbox.discardWhere(
      (o) =>
          ids.contains(o.key) ||
          ids.contains(o.row['action_id']) ||
          o.row['goal_id'] == goal.id,
    );
    await _queue('goals', goal.id, const {}, delete: true);
    await _photos.delete(goal.visionImage);
    await _reschedule();
    _syncSoon();
  }

  Future<void> addAction(String goalId, ActionDraft draft) async {
    final positions = [
      for (final a in state.actions)
        if (a.goalId == goalId) a.position,
    ];
    final action = _actionFrom(
      draft,
      goalId,
      positions.isEmpty ? 0 : positions.reduce(math.max) + 1,
    );
    state = state.copyWith(actions: [...state.actions, action]);
    await _persist();
    await _queueAction(action);
    await _reschedule();
    _syncSoon();
  }

  Future<void> updateAction(GoalAction action, ActionDraft draft) async {
    final replanned =
        draft.perWeek != action.perWeek ||
        draft.weekdays.join() != action.weekdays.join();
    final next = action.apply(
      draft.copyWith(title: _clip(draft.title, 80)),
      scheduledFrom: replanned ? state.today : null,
    );
    state = state.copyWith(
      actions: [for (final a in state.actions) a.id == next.id ? next : a],
    );
    await _persist();
    await _queueAction(next);
    await _reschedule();
    _syncSoon();
  }

  Future<void> deleteAction(GoalAction action) async {
    state = state.copyWith(
      actions: state.actions.where((a) => a.id != action.id).toList(),
      logs: {
        for (final e in state.logs.entries)
          if (e.value.actionId != action.id) e.key: e.value,
      },
    );
    await _persist();
    await _outbox.discardWhere(
      (o) => o.table == 'daily_logs' && o.row['action_id'] == action.id,
    );
    await _queue('actions', action.id, const {}, delete: true);
    await _reschedule();
    _syncSoon();
  }

  /// A lighter (or different) plan: fewer days, less time, a smaller version.
  Future<void> adjust(
    GoalAction action, {
    int? perWeek,
    int? minutes,
    String? smallTitle,
  }) {
    var draft = action.toDraft().copyWith(
      minutes: minutes,
      smallTitle: smallTitle,
    );
    if (perWeek != null) {
      draft = action.hasFixedDays
          ? draft.copyWith(
              weekdays: thinDays(action.weekdays, perWeek),
              perWeek: perWeek,
            )
          : draft.copyWith(perWeek: perWeek);
    }
    return updateAction(action, draft);
  }

  // -------------------------------------------------------------- check-ins

  ActionLog _logOn(GoalAction a, DateTime? date) {
    final day = date ?? state.today;
    return state.logFor(a.id, day) ??
        ActionLog(
          // Deterministic, so two devices create the same row.
          id: _uuid.v5(Namespace.url.value, '${a.id}/${dateKey(day)}'),
          actionId: a.id,
          userId: state.ownerId,
          date: day,
        );
  }

  Future<void> _saveLog(ActionLog log) async {
    // State first: the UI updates before any disk or network work.
    state = state.copyWith(logs: {...state.logs, log.key: log});
    await _persist();
    await _queue('daily_logs', log.key, log.toJson());
    await _reschedule();
    _syncSoon();
  }

  /// One tap: mark done, or undo.
  Future<void> toggleDone(GoalAction a, {DateTime? date}) {
    final log = _logOn(a, date);
    if (log.isDone) return clear(a, date: date);
    return _saveLog(
      log.copyWith(
        status: LogStatus.done,
        value: switch (a.type) {
          TrackingType.duration ||
          TrackingType.targetNumber => math.max(log.value, a.target),
          _ => log.value,
        },
        doneSubTasks: a.type == TrackingType.subTasks
            ? [for (var i = 0; i < a.subTasks.length; i++) i]
            : null,
      ),
    );
  }

  Future<void> clear(GoalAction a, {DateTime? date}) => _saveLog(
    _logOn(
      a,
      date,
    ).copyWith(status: LogStatus.open, value: 0, doneSubTasks: const []),
  );

  /// Adds minutes, a count, or an amount towards a target.
  Future<void> addAmount(GoalAction a, double delta, {DateTime? date}) {
    final log = _logOn(a, date);
    final value = (log.value + delta).clamp(0, 1e12).toDouble();
    final isTarget = state.goal(a.goalId)?.kind == GoalKind.target;
    // Any amount counts towards a target; a session needs its full size.
    final done = isTarget ? value > 0 : value >= a.target;
    return _saveLog(
      log.copyWith(
        value: value,
        status: done
            ? LogStatus.done
            : log.status == LogStatus.small
            ? LogStatus.small
            : LogStatus.open,
      ),
    );
  }

  Future<void> toggleSubTask(GoalAction a, int index, {DateTime? date}) {
    final log = _logOn(a, date);
    final done = log.doneSubTasks.toSet();
    done.contains(index) ? done.remove(index) : done.add(index);
    return _saveLog(
      log.copyWith(
        doneSubTasks: done.toList()..sort(),
        status: done.length >= a.subTasks.length
            ? LogStatus.done
            : LogStatus.open,
      ),
    );
  }

  /// The busy-day version: recorded as a small step, never as the full action.
  Future<void> markSmall(GoalAction a, {DateTime? date}) {
    final log = _logOn(a, date);
    if (log.isDone) return Future.value();
    final extra = a.type == TrackingType.duration ? a.smallMinutes ?? 0 : 0;
    final value = log.value + extra;
    return _saveLog(
      log.copyWith(
        value: value,
        status: extra > 0 && value >= a.target
            ? LogStatus.done
            : LogStatus.small,
      ),
    );
  }

  Future<void> skip(GoalAction a, {DateTime? date, String? note}) => _saveLog(
    _logOn(a, date).copyWith(
      status: LogStatus.skipped,
      note: note == null || note.trim().isEmpty
          ? null
          : _clip(note.trim(), 200),
    ),
  );

  Future<void> move(GoalAction a, {required DateTime to, DateTime? from}) =>
      _saveLog(_logOn(a, from).copyWith(status: LogStatus.moved, movedTo: to));

  /// Starts or stops a timer. Elapsed time is derived from the start timestamp,
  /// so it survives the app being backgrounded or killed.
  Future<void> toggleTimer(GoalAction a) async {
    final started = state.timers[a.id];
    final timers = {...state.timers};
    if (started == null) {
      timers[a.id] = _now;
    } else {
      timers.remove(a.id);
    }
    state = state.copyWith(timers: timers);
    await _store.write('timers', {
      for (final e in timers.entries) e.key: e.value.toIso8601String(),
    });
    if (started == null) return;
    // Credit the day the timer started, never beyond the target: a forgotten
    // timer must not record hours.
    final day = dateOnly(started);
    final log = _logOn(a, day);
    final elapsed = _now.difference(started).inSeconds / 60;
    final room = math.max(0.0, a.target - log.value);
    await addAmount(a, math.min(elapsed, room), date: day);
  }

  // --------------------------------------------------------------------- AI

  void _requireAi() {
    if (_remote != null && !state.signedIn) throw const SignInRequired();
    if (state.aiRequestsLeft > 0) return;
    if (!state.isPro) throw const ProRequired();
    throw const BackendError('This month\'s AI requests are used up.');
  }

  Future<void> _countAi() async {
    final p = state.profile!;
    final month = dateKey(state.today).substring(0, 7);
    state = state.copyWith(
      profile: state.isPro
          ? p.copyWith(
              aiMonth: month,
              aiMonthCount: (p.aiMonth == month ? p.aiMonthCount : 0) + 1,
            )
          : p.copyWith(aiTrialUsed: p.aiTrialUsed + 1),
    );
    await _persist();
  }

  static Future<T> _pretend<T>(T Function() value) =>
      Future.delayed(const Duration(milliseconds: 600), value);

  Future<AiPlan> aiPlan(GoalAnswers answers) async {
    _requireAi();
    final result = _remote != null
        ? await _remote!.plan(answers)
        : await _pretend(() => demoPlan(answers));
    // A follow-up question is not charged.
    if (result.plan != null) await _countAi();
    return result;
  }

  /// Plain words to a few small habits, for the person to accept or not.
  Future<List<Habit>> aiBreakdown(String text) async {
    _requireAi();
    final about = state.about;
    final minutes = about.minutes ?? 15;
    final result = _remote != null
        ? await _remote!.breakdown(text, minutes, about.difficulties.join(', '))
        : await _pretend(() => demoBreakdown(text, minutes));
    if (result.isNotEmpty) await _countAi();
    return result;
  }

  Future<Advice> aiAdvice(
    AdviceMode mode,
    List<ActionFacts> facts, {
    String? note,
  }) async {
    _requireAi();
    final result = _remote != null
        ? await _remote!.advice(mode, facts, note)
        : await _pretend(() => demoAdvice(mode, facts));
    await _countAi();
    return result;
  }

  // ------------------------------------------------------------------ coach

  /// The last advice this account was given, kept on the phone so reading it
  /// again costs nothing.
  CoachReport? get coachReport {
    final saved = _store.read('coach');
    if (saved == null || saved['owner'] != state.ownerId) return null;
    return CoachReport.fromJson(saved);
  }

  Future<void> _saveCoach(CoachReport report) =>
      _store.write('coach', {...report.toJson(), 'owner': state.ownerId});

  /// The facts the coach is given: counts for the last two weeks and the
  /// person's own notes, for each resolution it may discuss.
  List<CoachFacts> coachFacts() {
    final planner = state.planner;
    final since = addDays(state.today, -13);
    final result = <CoachFacts>[];
    for (final goal in state.activeGoals) {
      final actions = planner.actionsOf(goal).take(6).toList();
      if (actions.isEmpty || !aiMayDiscuss(goal, actions)) continue;
      final check = checkGoal(planner, goal);
      final notes = <ActionLog>[];
      final facts = <ActionFacts>[];
      for (final a in actions) {
        var done = 0, small = 0, skipped = 0;
        for (final l in planner.logsOf(a)) {
          if (l.date.isBefore(since)) continue;
          if (l.status == LogStatus.done) done++;
          if (l.status == LogStatus.small) small++;
          if (l.status == LogStatus.skipped) skipped++;
          final note = l.note;
          if (note != null &&
              note.isNotEmpty &&
              note != recoveredNote &&
              !mentionsAlcohol(note)) {
            notes.add(l);
          }
        }
        facts.add(
          ActionFacts(
            goal: goal.title,
            action: a.title,
            perWeek: a.timesPerWeek,
            minutes: a.minutes,
            done: done,
            small: small,
            skipped: skipped,
          ),
        );
      }
      notes.sort((a, b) => b.date.compareTo(a.date));
      result.add(
        CoachFacts(
          goalId: goal.id,
          goal: goal.title,
          status: check.pace?.label ?? 'Just started',
          percent: check.percent,
          actions: facts,
          actionIds: [for (final a in actions) a.id],
          notes: [for (final l in notes.take(5)) l.note!],
        ),
      );
    }
    return result.take(6).toList();
  }

  Future<CoachReport> askCoach() async {
    _requireAi();
    final facts = coachFacts();
    if (facts.isEmpty) {
      throw const BackendError(
        'There is nothing the AI coach can look at yet. Start a resolution '
        'with a daily step first.',
      );
    }
    final date = dateKey(state.today);
    final report = _remote != null
        ? await _remote!.coach(date, facts)
        : await _pretend(() => demoCoach(date, facts));
    await _saveCoach(report);
    await _countAi();
    return report;
  }

  /// Takes the coach's one change for a resolution, once the person agrees.
  Future<void> applyCoach(CoachItem item) async {
    final report = coachReport;
    final action = state.planner.actions
        .where((a) => a.id == item.actionId)
        .firstOrNull;
    if (report == null || action == null) return;
    await adjust(
      action,
      perWeek: item.perWeek,
      minutes: item.minutes,
      smallTitle: item.smallTitle,
    );
    await _saveCoach(
      CoachReport(
        date: report.date,
        summary: report.summary,
        items: [
          for (final i in report.items)
            if (i.goalId == item.goalId) i.withoutChange() else i,
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- billing

  Future<bool> purchase(PlanOption plan) async {
    if (plan.package == null) {
      if (!Env.isDemo) return false;
      state = state.copyWith(profile: state.profile!.copyWith(isPro: true));
      await _persist();
      return true;
    }
    final isPro = await ref.read(billingProvider).purchase(plan);
    if (isPro) {
      state = state.copyWith(storePro: true);
      unawaited(sync(pull: true));
    }
    return isPro;
  }

  Future<bool> restorePurchases() async {
    final isPro = await ref.read(billingProvider).restore();
    state = state.copyWith(storePro: isPro);
    return isPro;
  }

  // --------------------------------------------------------------- settings

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _setting('theme', mode.name);
  }

  /// Null turns the daily overview off.
  Future<void> setOverviewTime(String? time) async {
    state = state.copyWith(overviewTime: time, clearOverview: time == null);
    await _setting('overview', time);
    await _reschedule();
  }

  Future<void> setShowStreaks(bool show) async {
    state = state.copyWith(showStreaks: show);
    await _setting('streaks', show);
  }

  bool get onboardingDone => _settings['onboarded'] == true;

  Future<void> finishOnboarding() => _setting('onboarded', true);

  /// Small dismissals ("continue today", "keep my plan") remembered per period.
  bool dismissed(String key) => _settings['dismissed:$key'] == true;

  Future<void> dismiss(String key) async {
    await _setting('dismissed:$key', true);
    // Same data, new object: listeners re-read what is dismissed.
    state = state.copyWith();
  }
}
