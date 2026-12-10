import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/core/database/local_store.dart';
import 'package:nex30/core/database/outbox.dart';
import 'package:nex30/models/models.dart';
import 'package:nex30/services/supabase_service.dart';
import 'package:nex30/state/app_controller.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import 'support.dart';

class FakeSupabase extends SupabaseService {
  String? current;
  bool online = true;
  final pushed = <SyncOp>[];
  final goals = <Goal>[];

  @override
  String? get userId => current;
  @override
  String? get email => 'a@b.co';
  @override
  Stream<void> get signedOut => const Stream.empty();
  String? password;
  bool signedOutCalled = false;
  final sent = <String>[];
  bool? verifiedAsReset;

  @override
  Future<void> sendOtp(String email) async => sent.add('code');
  @override
  Future<void> sendResetCode(String email) async => sent.add('reset');
  @override
  Future<void> verifyOtp(
    String email,
    String code, {
    bool reset = false,
  }) async {
    verifiedAsReset = reset;
    current = 'u1';
  }

  @override
  Future<void> setPassword(String value) async => password = value;
  @override
  Future<void> signInWithPassword(String email, String value) async {
    if (value != password && password != null) {
      throw const AuthException('Invalid login credentials');
    }
    current = 'u1';
  }

  @override
  Future<void> signOut() async {
    signedOutCalled = true;
    current = null;
  }

  @override
  Future<void> push(SyncOp op) async {
    if (!online) throw Exception('offline');
    pushed.add(op);
    if (op.table == 'goals' && !op.isDelete) {
      goals
        ..removeWhere((g) => g.id == op.key)
        ..add(Goal.fromJson(op.row));
    }
  }

  @override
  Future<RemoteSnapshot> pull() async {
    // Measurements are not echoed: the tests only check what was pushed.
    if (!online) throw Exception('offline');
    return RemoteSnapshot(null, goals, const [], const []);
  }
}

const plan = GoalPlan(
  title: 'Read',
  kind: GoalKind.routine,
  actions: [ActionDraft(title: 'x')],
);

void main() {
  late FakeSupabase remote;
  late ProviderContainer container;
  late MemoryStore store;

  AppController app() => container.read(appProvider.notifier);
  AppData data() => container.read(appProvider);

  Goal existing(String id) => Goal(
    id: id,
    userId: 'u1',
    title: 'Existing $id',
    kind: GoalKind.routine,
    startDate: DateTime(2027, 1, 1),
  );

  setUp(() {
    remote = FakeSupabase();
    store = MemoryStore();
    container = ProviderContainer.test(
      overrides: [
        ...overrides(store, TestClock(DateTime(2027, 1, 1, 9))),
        supabaseProvider.overrideWithValue(remote),
      ],
    );
  });

  test('guest work is uploaded parent first on sign-in', () async {
    await app().createGoal(plan);
    await app().toggleDone(data().actions.single);
    expect(app().pendingChanges, 0, reason: 'nothing queued for a guest');

    await app().logIn('a@b.co', 'secret123');
    expect(remote.pushed.map((o) => o.table), [
      'goals',
      'actions',
      'daily_logs',
    ]);
    expect(remote.pushed.every((o) => o.row['user_id'] == 'u1'), isTrue);
  });

  test('guest goals over the account limit arrive paused', () async {
    remote.goals.addAll([existing('a'), existing('b'), existing('c')]);
    await app().createGoal(plan);
    expect(await app().logIn('a@b.co', 'secret123'), 1);
    final pushed = remote.pushed.firstWhere((o) => o.table == 'goals');
    expect(pushed.row['status'], 'paused');
    expect(data().goals, hasLength(4));
  });

  test('offline writes are queued and sent later', () async {
    await app().logIn('a@b.co', 'secret123');
    remote.online = false;
    await app().createGoal(plan);
    await app().toggleDone(data().actions.single);
    await app().sync();
    expect(remote.pushed, isEmpty);
    expect(app().pendingChanges, 3);

    remote.online = true;
    await app().sync();
    expect(remote.pushed, hasLength(3));
    expect(app().pendingChanges, 0);
  });

  test('a verified email is not signed in until it has a password', () async {
    await app().verifyCode('a@b.co', '123456');
    expect(data().signedIn, isFalse);
    expect(data().isGuest, isTrue);

    await app().setPassword('a@b.co', 'secret123');
    expect(data().signedIn, isTrue);
    expect(remote.password, 'secret123');
  });

  test('verified email setup resumes after a restart', () async {
    await app().verifyCode('a@b.co', '123456', nextPlan: true);
    expect(app().pendingVerifiedEmail, 'a@b.co');
    container.dispose();

    container = ProviderContainer.test(
      overrides: [
        ...overrides(store, TestClock(DateTime(2027, 1, 1, 9))),
        supabaseProvider.overrideWithValue(remote),
      ],
    );
    expect(app().pendingVerifiedEmail, 'a@b.co');
    expect(app().pendingNextPlan, isTrue);
    expect(data().signedIn, isFalse);

    await app().setPassword('a@b.co', 'secret123');
    expect(data().signedIn, isTrue);
    expect(app().pendingVerifiedEmail, isNull);
  });

  test(
    'a code for a different email cannot set this account password',
    () async {
      await expectLater(
        () => app().verifyCode('different@example.com', '123456'),
        throwsA(isA<BackendError>()),
      );
      expect(app().pendingVerifiedEmail, isNull);
      await expectLater(
        () => app().setPassword('different@example.com', 'secret123'),
        throwsA(isA<BackendError>()),
      );
      expect(remote.password, isNull);
    },
  );

  test('forgot password uses the reset email and its own code type', () async {
    await app().sendOtp('a@b.co', reset: true);
    await app().verifyCode('a@b.co', '123456', reset: true);
    expect(remote.sent, ['reset']);
    expect(remote.verifiedAsReset, isTrue);

    await app().setPassword('a@b.co', 'newpass123');
    expect(data().signedIn, isTrue);
    expect(remote.password, 'newpass123');
  });

  test('backing out of the password step drops the session', () async {
    await app().verifyCode('a@b.co', '123456');
    await app().abandonSignIn();
    expect(remote.signedOutCalled, isTrue);
    expect(data().signedIn, isFalse);
  });

  test('a wrong password does not sign in or upload anything', () async {
    remote.password = 'secret123';
    await app().createGoal(plan);
    await expectLater(
      () => app().logIn('a@b.co', 'nope'),
      throwsA(isA<AuthException>()),
    );
    expect(data().signedIn, isFalse);
    expect(remote.pushed, isEmpty);
  });

  test('a result record is uploaded, and its removal names its row', () async {
    await app().logIn('a@b.co', 'secret123');
    await app().createGoal(plan);
    final goal = data().goals.single;
    await app().logMeasure(goal, 4);
    await app().sync();
    await app().logMeasure(goal, null);
    await app().sync();
    final sent = remote.pushed.where((o) => o.table == 'measurements').toList();
    expect(sent.map((o) => o.isDelete), [false, true]);
    expect(sent.last.row['id'], sent.first.row['id']);
  });

  test('a demo sign-in becomes a guest, so nothing is wiped', () async {
    final store = MemoryStore();
    final clock = TestClock(DateTime(2027, 1, 1, 9));
    final demo = ProviderContainer.test(overrides: overrides(store, clock));
    await demo.read(appProvider.notifier).logIn('a@b.co', 'secret123');
    await demo.read(appProvider.notifier).createGoal(plan);

    final real = ProviderContainer.test(
      overrides: [
        ...overrides(store, clock),
        supabaseProvider.overrideWithValue(remote),
      ],
    );
    expect(real.read(appProvider).isGuest, isTrue);
    await real.read(appProvider.notifier).logIn('a@b.co', 'secret123');
    expect(real.read(appProvider).goals, hasLength(1));
    expect(remote.pushed.first.row['user_id'], 'u1');
  });

  test('AI asks for an account when there is a server', () async {
    await expectLater(
      () => app().aiAdvice(.easier, const []),
      throwsA(isA<SignInRequired>()),
    );
  });
}
