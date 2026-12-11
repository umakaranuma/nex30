import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/env.dart';
import '../core/database/outbox.dart';
import '../models/models.dart';
import 'ai.dart';
import 'goal_builder.dart';

class RemoteSnapshot {
  RemoteSnapshot(
    this.profile,
    this.goals,
    this.actions,
    this.logs, [
    this.measurements = const [],
  ]);
  final Profile? profile;
  final List<Goal> goals;
  final List<GoalAction> actions;
  final List<ActionLog> logs;
  final List<Measurement> measurements;
}

/// Thrown when the server says the user needs Pro for this action.
class ProRequired implements Exception {
  const ProRequired();
}

/// AI runs on the server, which needs to know who is asking.
class SignInRequired implements Exception {
  const SignInRequired();
}

class BackendError implements Exception {
  const BackendError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Everything that talks to Supabase.
class SupabaseService {
  SupabaseService({this.client});

  final SupabaseClient? client;
  SupabaseClient get _db => client ?? Supabase.instance.client;

  static Future<void> init() => Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabaseAnonKey,
  );

  String? get userId => _db.auth.currentUser?.id;
  String? get email => _db.auth.currentUser?.email;

  Future<void> sendOtp(String email) =>
      _db.auth.signInWithOtp(email: email, shouldCreateUser: true);

  /// Sends the "Reset Password" email. Says nothing if there is no account.
  Future<void> sendResetCode(String email) =>
      _db.auth.resetPasswordForEmail(email);

  Future<void> verifyOtp(
    String email,
    String code, {
    bool reset = false,
  }) async {
    final result = await _db.auth.verifyOTP(
      type: reset ? OtpType.recovery : OtpType.email,
      email: email,
      token: code,
    );
    if (result.session == null ||
        result.user?.email?.toLowerCase() != email.toLowerCase()) {
      throw const BackendError(
        'Could not confirm this email. Request a new code and try again.',
      );
    }
  }

  Future<void> signInWithPassword(String email, String password) =>
      _db.auth.signInWithPassword(email: email, password: password);

  /// Needs the session that [verifyOtp] creates.
  Future<void> setPassword(String password) async {
    try {
      await _db.auth.updateUser(UserAttributes(password: password));
    } on AuthException catch (e) {
      // Resetting to the password they already have is fine.
      if (e.code != 'same_password') rethrow;
    }
  }

  Future<void> signOut() => _db.auth.signOut();

  Stream<void> get signedOut => _db.auth.onAuthStateChange.where(
    (e) => e.event == AuthChangeEvent.signedOut,
  );

  Future<void> push(SyncOp op) async {
    if (op.isDelete) {
      // Daily logs and measurements are keyed by day, not by their id.
      await _db.from(op.table).delete().eq('id', op.row['id'] ?? op.key);
    } else if (op.table == 'daily_logs') {
      await _db.from(op.table).upsert(op.row, onConflict: 'action_id,log_date');
    } else if (op.table == 'measurements') {
      await _db.from(op.table).upsert(op.row, onConflict: 'goal_id,log_date');
    } else {
      await _db.from(op.table).upsert(op.row);
    }
  }

  /// True when retrying the same write can never succeed.
  static bool isPermanent(Object e) {
    if (e is! PostgrestException) return false;
    final code = e.code ?? '';
    return code.startsWith('22') || // bad data
        code.startsWith('23') || // constraint
        code == '42501' || // row-level security
        code == 'P0001'; // raised by our triggers
  }

  Future<RemoteSnapshot> pull() async {
    final uid = userId!;
    final profile = await _db
        .from('profiles')
        .select()
        .eq('id', uid)
        .maybeSingle();
    final goals = await _all('goals');
    final actions = await _all('actions');
    final logs = await _all('daily_logs');
    final measurements = await _all('measurements');
    return RemoteSnapshot(
      profile == null ? null : Profile.fromJson(profile),
      goals.map(Goal.fromJson).toList(),
      actions.map(GoalAction.fromJson).toList(),
      logs.map(ActionLog.fromJson).toList(),
      measurements.map(Measurement.fromJson).toList(),
    );
  }

  /// Pages past PostgREST's row cap. RLS limits rows to the signed-in user.
  Future<List<Map<String, dynamic>>> _all(String table) async {
    const page = 1000;
    final rows = <Map<String, dynamic>>[];
    while (true) {
      final batch = await _db
          .from(table)
          .select()
          .order('id')
          .range(rows.length, rows.length + page - 1);
      rows.addAll(batch);
      if (batch.length < page) return rows;
    }
  }

  Future<AiPlan> plan(GoalAnswers a) async {
    final data = await _invoke('ai-plan', {
      'goal_text': a.goal,
      'kind': a.kind.name,
      'minutes': a.minutes,
      'weekdays': a.weekdays,
      'per_week': a.perWeek,
      'target_amount': a.targetAmount,
      'unit': a.unit,
      'clarification': a.clarification,
      'about': a.about,
    });
    final question = data['question'] as String?;
    if (question != null) {
      return AiPlan(
        question: question,
        options: [for (final o in data['options'] as List? ?? const []) '$o'],
      );
    }
    // The model proposes the actions; the user's own answers set the schedule.
    final base = buildPlan(a);
    final perWeek = a.weekdays.isEmpty ? a.perWeek : a.weekdays.length;
    return AiPlan(
      plan: base.copyWith(
        title: data['title'] as String?,
        actions: [
          for (final raw in data['actions'] as List)
            _draft(Map<String, dynamic>.from(raw as Map), a, perWeek),
        ],
      ),
    );
  }

  ActionDraft _draft(Map<String, dynamic> j, GoalAnswers a, int perWeek) {
    final title = j['title'] as String;
    final smallTitle = j['small_title'] as String?;
    if (a.kind == GoalKind.target) {
      return ActionDraft(
        title: title,
        type: TrackingType.targetNumber,
        unit: a.unit,
        weekdays: a.weekdays,
        perWeek: perWeek,
      );
    }
    final minutes = (j['minutes'] as num?)?.round() ?? a.minutes;
    final small = (j['small_minutes'] as num?)?.round();
    if (a.kind == GoalKind.routine) {
      return ActionDraft.timed(
        title,
        minutes,
        smallTitle: smallTitle,
        smallMinutes: small,
        weekdays: a.weekdays,
        perWeek: perWeek,
      );
    }
    return ActionDraft(
      title: title,
      minutes: minutes,
      smallTitle: smallTitle,
      smallMinutes: small,
      weekdays: a.weekdays,
      perWeek: perWeek,
    );
  }

  Future<List<Habit>> breakdown(String text, int minutes, String about) async {
    final data = await _invoke('ai-plan', {
      'mode': 'breakdown',
      'goal_text': text,
      'minutes': minutes,
      'about': about,
    });
    return [
      for (final raw in data['habits'] as List? ?? const [])
        Habit(
          title: raw['title'] as String,
          minutes: (raw['minutes'] as num).round(),
          area: LifeArea.fromWire(raw['area'] as String?),
          smallTitle: raw['small_title'] as String?,
        ),
    ];
  }

  Future<Advice> advice(
    AdviceMode mode,
    List<ActionFacts> facts,
    String? note,
  ) async {
    final data = await _invoke('ai-adjust', {
      'mode': mode.name,
      'actions': [for (final f in facts) f.toJson()],
      'note': note,
    });
    return Advice(
      message: data['message'] as String,
      index: (data['index'] as num?)?.round() ?? 0,
      perWeek: (data['per_week'] as num?)?.round(),
      minutes: (data['minutes'] as num?)?.round(),
      smallTitle: data['small_title'] as String?,
    );
  }

  Future<CoachReport> coach(String date, List<CoachFacts> goals) async {
    final data = await _invoke('ai-coach', {
      'goals': [for (final g in goals) g.toJson()],
    });
    final items = <CoachItem>[];
    for (final raw in data['goals'] as List? ?? const []) {
      final index = (raw['index'] as num?)?.round() ?? -1;
      if (index < 0 || index >= goals.length) continue;
      final goal = goals[index];
      final step = (raw['action_index'] as num?)?.round();
      items.add(
        CoachItem(
          goalId: goal.goalId,
          message: raw['message'] as String,
          tip: raw['tip'] as String? ?? '',
          actionId: step != null && step >= 0 && step < goal.actionIds.length
              ? goal.actionIds[step]
              : null,
          perWeek: (raw['per_week'] as num?)?.round(),
          minutes: (raw['minutes'] as num?)?.round(),
          smallTitle: raw['small_title'] as String?,
        ),
      );
    }
    return CoachReport(
      date: date,
      summary: data['summary'] as String? ?? '',
      items: items,
    );
  }

  Future<void> deleteAccount() => _invoke('delete-account', const {});

  Future<Map<String, dynamic>> _invoke(
    String name,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _db.functions.invoke(name, body: body);
      return Map<String, dynamic>.from(res.data as Map);
    } on FunctionException catch (e) {
      if (e.status == 402) throw const ProRequired();
      if (e.status == 422) {
        throw const BackendError(
          'AI help is not offered for this topic. Please talk to a doctor or '
          'a local support service.',
        );
      }
      if (e.status == 429) {
        throw const BackendError(
          'The AI allowance is used up for now. Try again later.',
        );
      }
      throw const BackendError(
        'The server could not complete that. Try again.',
      );
    }
  }
}
