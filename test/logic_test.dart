import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/core/database/local_store.dart';
import 'package:nex30/core/config/env.dart';
import 'package:nex30/core/database/outbox.dart';
import 'package:nex30/core/utils/dates.dart';
import 'package:nex30/models/models.dart';
import 'package:nex30/models/templates.dart';
import 'package:nex30/services/ai.dart';
import 'package:nex30/services/goal_builder.dart';
import 'package:nex30/services/notification_service.dart';
import 'package:nex30/services/supabase_service.dart';
import 'package:nex30/state/app_controller.dart';

import 'support.dart';

/// 2027-01-04 is a Monday.
final monday = DateTime(2027, 1, 4, 9);

GoalPlan routine({List<int> days = const [], int perWeek = 7}) => GoalPlan(
  title: 'English',
  kind: GoalKind.routine,
  actions: [
    ActionDraft.timed(
      'Speak',
      10,
      smallTitle: 'Five sentences',
      smallMinutes: 5,
      weekdays: days,
      perWeek: perWeek,
    ),
  ],
);

const savings = GoalPlan(
  title: 'Save',
  kind: GoalKind.target,
  targetAmount: 50000,
  unit: 'LKR',
  actions: [
    ActionDraft(
      title: 'Put money aside',
      type: TrackingType.targetNumber,
      unit: 'LKR',
    ),
  ],
);

const app_ = GoalPlan(
  title: 'App',
  kind: GoalKind.project,
  actions: [
    ActionDraft(title: 'Home screen'),
    ActionDraft(title: 'Test it'),
  ],
);

void main() {
  late TestClock clock;
  late ProviderContainer container;
  late MemoryStore store;
  late SilentNotifications notifications;

  AppController app() => container.read(appProvider.notifier);
  AppData data() => container.read(appProvider);

  void open() {
    container = ProviderContainer.test(
      overrides: overrides(store, clock, notifications),
    );
  }

  setUp(() {
    clock = TestClock(monday);
    store = MemoryStore();
    notifications = SilentNotifications();
    open();
  });

  /// Creates a goal and returns its first action.
  Future<GoalAction> make(GoalPlan plan) async {
    final goal = (await app().createGoal(plan))!;
    return data().planner.actionsOf(goal).first;
  }

  Goal goalOf(GoalAction a) => data().goal(a.goalId)!;
  ActionLog? today(GoalAction a) => data().logFor(a.id, data().today);
  List<String> todayTitles() => [
    for (final i in data().planner.itemsOn(data().today)) i.action.title,
  ];

  Future<void> goTo(DateTime now) async {
    clock.now = now;
    await app().refresh();
  }

  test('works with no account and survives a restart', () async {
    final a = await make(routine());
    await app().toggleDone(a);
    expect(data().isGuest, isTrue);
    open();
    expect(data().goals.single.title, 'English');
    expect(today(a)!.status, LogStatus.done);
  });

  group('busy days', () {
    test(
      'a smaller step records its real effort, not the full action',
      () async {
        final a = await make(routine());
        await app().markSmall(a);
        expect(today(a)!.status, LogStatus.small);
        expect(today(a)!.value, 5);
        final w = data().planner.week(goalOf(a), a, data().today);
        expect((w.done, w.small), (0, 1));
      },
    );

    test('the user can continue from a small step to the full one', () async {
      final a = await make(routine());
      await app().markSmall(a);
      await app().toggleTimer(a);
      clock.now = clock.now.add(const Duration(hours: 5));
      await app().toggleTimer(a);
      expect(today(a)!.value, 10, reason: 'a forgotten timer stops at target');
      expect(today(a)!.status, LogStatus.done);
    });

    test('a short timer keeps what was actually done', () async {
      final a = await make(routine());
      await app().toggleTimer(a);
      clock.now = clock.now.add(const Duration(minutes: 4));
      await app().toggleTimer(a);
      expect(today(a)!.value, 4);
      expect(today(a)!.status, LogStatus.open);
    });

    test('move takes it off today and puts it on the chosen day', () async {
      final a = await make(routine(days: [1, 3]));
      final tomorrow = addDays(data().today, 1);
      expect(
        data().planner.movableTo(goalOf(a), a, data().today),
        isNot(contains(addDays(data().today, 2))),
        reason: 'already planned on Wednesday',
      );
      await app().move(a, to: tomorrow);
      expect(todayTitles(), isEmpty);
      await goTo(DateTime(2027, 1, 5, 9));
      expect(todayTitles(), ['Speak']);
    });

    test('skip needs no reason', () async {
      final a = await make(routine());
      await app().skip(a);
      expect(today(a)!.status, LogStatus.skipped);
      expect(today(a)!.note, isNull);
    });
  });

  group('missed days', () {
    test('only yesterday is offered, and it can be logged late', () async {
      final a = await make(routine(days: [1, 2, 3, 4, 5]));
      await goTo(DateTime(2027, 1, 7, 9));
      final missed = data().planner.missedYesterday();
      expect(missed.single.date, DateTime(2027, 1, 6));
      await app().toggleDone(a, date: missed.single.date);
      expect(data().planner.missedYesterday(), isEmpty);
      expect(data().planner.week(goalOf(a), a, DateTime(2027, 1, 4)).done, 1);
    });

    test('pausing and resuming never creates misses', () async {
      final a = await make(routine());
      await app().setStatus(goalOf(a), GoalStatus.paused);
      await goTo(DateTime(2027, 1, 20, 9));
      expect(todayTitles(), isEmpty);
      expect(data().planner.missedYesterday(), isEmpty);
      await app().setStatus(goalOf(a), GoalStatus.active);
      expect(data().planner.missedYesterday(), isEmpty);
      expect(todayTitles(), ['Speak']);
    });

    test('a quiet goal is offered a way back', () async {
      final a = await make(routine());
      expect(data().planner.quietGoals(), isEmpty);
      await goTo(DateTime(2027, 1, 9, 9));
      expect(data().planner.quietGoals().single.id, a.goalId);
      await app().markSmall(a);
      expect(data().planner.quietGoals(), isEmpty);
    });
  });

  test('a weekly frequency stops asking once it is met', () async {
    final a = await make(routine(perWeek: 2));
    await app().toggleDone(a);
    await goTo(DateTime(2027, 1, 5, 9));
    await app().toggleDone(a);
    await goTo(DateTime(2027, 1, 6, 9));
    expect(todayTitles(), isEmpty);
    await goTo(DateTime(2027, 1, 11, 9));
    expect(todayTitles(), ['Speak']);
  });

  test('a target goal shows real units', () async {
    final a = await make(savings);
    await app().addAmount(a, 8000);
    final p = data().planner;
    expect(p.total(goalOf(a)), 8000);
    expect(today(a)!.status, LogStatus.done);
    await app().addAmount(a, 42000);
    expect(data().planner.reached(goalOf(a)), isTrue);
  });

  test('a project offers one next task a day', () async {
    final a = await make(app_);
    expect(todayTitles(), ['Home screen']);
    await app().toggleDone(a);
    expect(todayTitles(), ['Home screen']);
    expect(data().planner.nextTask(goalOf(a))!.title, 'Test it');
    await goTo(DateTime(2027, 1, 5, 9));
    expect(todayTitles(), ['Test it']);
  });

  group('weekly review', () {
    test('suggests a lighter week from last week\'s facts', () async {
      final a = await make(routine(days: [1, 2, 3, 4, 5]));
      await app().toggleDone(a);
      await goTo(DateTime(2027, 1, 5, 9));
      await app().toggleDone(a);
      await goTo(DateTime(2027, 1, 11, 9));
      final s = data().planner.suggestion(monday.copyWith(hour: 0))!;
      expect((s.planned, s.did, s.perWeek), (5, 2, 3));
      await app().adjust(a, perWeek: s.perWeek);
      final next = data().action(a.id)!;
      expect(next.weekdays, [1, 2, 4]);
      expect(next.scheduledFrom, data().today);
      expect(data().planner.suggestion(DateTime(2027, 1, 4)), isNull);
    });

    test('a goal started mid-week is not measured before it existed', () async {
      clock.now = DateTime(2027, 1, 8, 9);
      open();
      final a = await make(routine());
      expect(
        data().planner.week(goalOf(a), a, DateTime(2027, 1, 4)).planned,
        3,
      );
    });
  });

  group('plans and limits', () {
    test(
      'free plan stops at three active goals; pausing frees a slot',
      () async {
        for (var i = 0; i < 3; i++) {
          await make(routine());
        }
        expect(await app().createGoal(routine()), isNull);
        await app().setStatus(data().goals.first, GoalStatus.paused);
        expect(await app().createGoal(routine()), isNotNull);
        expect(
          await app().setStatus(data().goals.first, GoalStatus.active),
          isFalse,
        );
      },
    );

    test('the AI trial ends, manual changes stay free', () async {
      const answers = GoalAnswers(goal: 'walk more', kind: GoalKind.routine);
      for (var i = 0; i < AppConfig.freeAiTrial; i++) {
        await app().aiPlan(answers);
      }
      expect(() => app().aiPlan(answers), throwsA(isA<ProRequired>()));
      final a = await make(routine());
      await app().adjust(a, minutes: 5);
      expect(data().action(a.id)!.target, 5);
    });

    test('a follow-up question costs nothing', () async {
      final result = await app().aiPlan(
        const GoalAnswers(goal: 'improve my English', kind: GoalKind.routine),
      );
      expect(result.question, isNotNull);
      expect(data().aiRequestsLeft, AppConfig.freeAiTrial);
    });

    test('advice only ever proposes a lighter plan', () async {
      final advice = demoAdvice(AdviceMode.easier, const [
        ActionFacts(goal: 'g', action: 'a', perWeek: 5, minutes: 20),
      ]);
      expect(advice.minutes, 10);
    });
  });

  group('accounts', () {
    test('signing in keeps what was made without an account', () async {
      final a = await make(routine());
      await app().toggleDone(a);
      await app().logIn('a@b.co', 'secret123');
      expect(data().signedIn, isTrue);
      expect(data().goals.single.userId, data().ownerId);
      expect(today(a)!.userId, data().ownerId);
    });

    test('another account never sees the previous data', () async {
      await app().logIn('a@b.co', 'secret123');
      await make(routine());
      await app().signOut();
      expect(data().goals, isEmpty);
      await app().logIn('someone@else.co', 'secret123');
      expect(data().goals, isEmpty);
    });
  });

  group('reminders', () {
    test('one daily overview, only while something is open', () async {
      final a = await make(routine(days: [1, 2]));
      await app().setOverviewTime('18:00');
      expect(notifications.scheduled.map((r) => r.at.day), [4, 5, 11, 12]);
      await app().toggleDone(a);
      expect(notifications.scheduled.first.at.day, 5);
    });

    test('nothing is scheduled unless asked for', () async {
      await make(routine());
      expect(
        buildReminders(data().planner, overviewTime: null, now: clock.now),
        isEmpty,
      );
    });
  });

  group('plan building', () {
    test('reads a goal the way the user wrote it', () {
      expect(goalTitle('I want to improve my English.'), 'Improve my English');
      expect(guessKind('save money'), GoalKind.target);
      expect(guessKind('publish an app'), GoalKind.project);
      expect(guessKind('exercise'), GoalKind.routine);
    });

    test('uses the answers over the template defaults', () {
      final plan = buildPlan(
        const GoalAnswers(
          goal: 'improve my English',
          kind: GoalKind.routine,
          minutes: 5,
          weekdays: [6, 7],
        ),
      );
      final a = plan.actions.single;
      expect(a.target, 5);
      expect(a.weekdays, [6, 7]);
      expect(a.smallMinutes, 5);
    });

    test('every template is usable', () {
      for (final t in goalTemplates) {
        expect(t.actions, isNotEmpty, reason: t.title);
        if (t.kind == GoalKind.target) {
          expect(t.targetAmount, greaterThan(0), reason: t.title);
        }
      }
    });
  });

  group('Outbox', () {
    SyncOp op(String key, int v) => SyncOp(table: 't', key: key, row: {'v': v});

    test('newer write replaces older one and keeps its place', () async {
      final box = Outbox(MemoryStore());
      await box.add(op('a', 1));
      await box.add(op('b', 1));
      await box.add(op('a', 2));
      expect(box.pending.map((o) => '${o.key}${o.row['v']}'), ['a2', 'b1']);
    });

    test('network errors retry, refusals are set aside', () async {
      final saved = MemoryStore();
      final box = Outbox(saved);
      await box.add(op('a', 1));
      await box.add(op('b', 1));
      await box.flush((_) async => throw Exception('offline'), (_) => false);
      expect(box.pending, hasLength(2));
      await box.flush(
        (o) async => o.key == 'a' ? throw Exception('refused') : null,
        (_) => true,
      );
      expect(box.pending, isEmpty);
      expect(box.rejected.single.key, 'a');
      expect(Outbox(saved).rejected, hasLength(1), reason: 'persisted');
    });

    test('a write made while sending is not lost', () async {
      final box = Outbox(MemoryStore());
      await box.add(op('a', 1));
      final sent = <int>[];
      await box.flush((o) async {
        sent.add(o.row['v'] as int);
        if (sent.length == 1) await box.add(op('a', 2));
      }, (_) => false);
      expect(sent, [1, 2]);
    });

    test('merge keeps unsynced local rows and honours deletes', () {
      final merged = mergeRows<String>(
        local: {'a': 'local-a', 'b': 'local-b', 'gone': 'x'},
        remote: {'a': 'remote-a', 'b': 'remote-b', 'c': 'remote-c'},
        unsynced: [
          op('a', 1),
          SyncOp(table: 't', key: 'c', row: const {}, isDelete: true),
        ],
      );
      expect(merged, {'a': 'local-a', 'b': 'remote-b'});
    });
  });
}
