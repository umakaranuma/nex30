import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/core/database/local_store.dart';
import 'package:nex30/domain/catalog.dart';
import 'package:nex30/domain/review.dart';
import 'package:nex30/domain/schedule.dart';
import 'package:nex30/models/models.dart';
import 'package:nex30/services/notification_service.dart';
import 'package:nex30/state/app_controller.dart';

import 'support.dart';

void main() {
  // A Monday.
  final monday = DateTime(2027, 1, 4);

  group('catalog', () {
    test('every resolution offers a plan that can be saved', () {
      for (final r in [
        ...catalog(includeDrinking: true),
        customResolution('Publish my app'),
        customResolution('Save for a trip'),
        customResolution('Practise drawing'),
      ]) {
        final offer = r.offer(const {}, const AboutMe(), monday);
        final actions = [
          ...?offer.firstSteps.firstOrNull?.actions,
          for (final s in offer.suggested)
            if (s.on) s.action,
        ];
        expect(actions, isNotEmpty, reason: r.title);
        expect(offer.outcome.length, lessThanOrEqualTo(200), reason: r.title);
        for (final a in [
          ...actions,
          for (final s in offer.firstSteps) ...s.actions,
          for (final s in offer.suggested) s.action,
        ]) {
          expect(a.title.length, inInclusiveRange(1, 80), reason: a.title);
          expect(a.perWeek, inInclusiveRange(1, 7), reason: a.title);
        }
      }
    });

    test('answers shape the plan', () {
      final screen = screenTime.offer(
        const {'current': 'About 5 hours', 'limit': '3 hours'},
        const AboutMe(),
        monday,
      );
      expect(screen.baseline, 5);
      expect(screen.limit, 3);
      expect(screen.outcome, contains('3 hours'));

      final saving = money.offer(
        const {'aim': 'Save more', 'amount': '50,000', 'currency': 'lkr'},
        const AboutMe(),
        monday,
      );
      expect(saving.kind, GoalKind.target);
      expect(saving.targetAmount, 50000);
      expect(saving.unit, 'LKR');

      final spending = money.offer(
        const {'aim': 'Spend less'},
        const AboutMe(),
        monday,
      );
      expect(spending.kind, GoalKind.routine);
      expect(spending.measure, Measure.spending);
    });

    test(
      'an original resolution can define its own area, plan and first step',
      () {
        final resolution = customResolution('Create a community garden');
        const answers = {
          'mode': 'Finish something',
          'area': 'Relationships',
          'outcome': 'Open a garden with my neighbours',
          'first_action': 'Ask three neighbours if they are interested',
        };
        final offer = resolution.offer(answers, const AboutMe(), monday);
        final plan = resolutionPlan(resolution, offer, answers, [
          for (final s in offer.suggested)
            if (s.on) s.action,
        ]);
        expect(plan.kind, GoalKind.project);
        expect(plan.area, LifeArea.relationships);
        expect(plan.outcome, 'Open a garden with my neighbours');
        expect(
          plan.actions.first.title,
          'Ask three neighbours if they are interested',
        );
      },
    );

    test('someone taking on too much is given less', () {
      const busy = AboutMe(difficulties: ['Taking on too much']);
      int ticked(AboutMe me) => screenTime
          .offer(const {}, me, monday)
          .suggested
          .where((s) => s.on)
          .length;
      expect(ticked(busy), lessThan(ticked(const AboutMe())));
    });

    test('drinking is recognised, other drinks are not', () {
      for (final text in [
        'Stop drinking',
        'drink less',
        'Cut down on beer',
        'Stay sober',
        'My alcohol habit',
      ]) {
        expect(mentionsAlcohol(text), isTrue, reason: text);
      }
      for (final text in [
        'Drink more water',
        'Drink less coffee',
        'Drinking enough water',
        'Sleep better',
      ]) {
        expect(mentionsAlcohol(text), isFalse, reason: text);
      }
    });
  });

  group('schedules', () {
    final goal = Goal(
      id: 'g',
      userId: 'u',
      title: 'Wardrobe',
      kind: GoalKind.routine,
      startDate: monday,
    );
    final monthly = GoalAction(
      id: 'a',
      goalId: 'g',
      userId: 'u',
      title: 'Review my wardrobe',
      weekdays: const [6],
      monthly: true,
      scheduledFrom: monday,
    );
    Planner planner([Map<String, ActionLog> logs = const {}]) =>
        Planner(goals: [goal], actions: [monthly], logs: logs, today: monday);

    test('a monthly action appears only the first time that day comes', () {
      final p = planner();
      expect(p.isPlanned(goal, monthly, DateTime(2027, 2, 6)), isTrue);
      expect(p.isPlanned(goal, monthly, DateTime(2027, 2, 13)), isFalse);
      expect(p.week(goal, monthly, DateTime(2027, 2, 8)).planned, 0);
    });

    test('days still to come are not counted against anyone', () {
      final daily = GoalAction(
        id: 'd',
        goalId: 'g',
        userId: 'u',
        title: 'Walk',
        weekdays: const [1, 2, 3, 4, 5],
        scheduledFrom: monday,
      );
      final p = Planner(
        goals: [goal],
        actions: [daily],
        logs: const {},
        today: monday,
      );
      expect(p.week(goal, daily, monday).planned, 5);
      expect(p.week(goal, daily, monday, until: monday).planned, 1);
    });
  });

  group('progress and review', () {
    late MemoryStore store;
    late TestClock clock;
    late ProviderContainer container;

    AppController app() => container.read(appProvider.notifier);
    AppData data() => container.read(appProvider);

    ProviderContainer start() =>
        ProviderContainer.test(overrides: overrides(store, clock));

    setUp(() {
      store = MemoryStore();
      clock = TestClock(DateTime(2027, 1, 4, 9));
      container = start();
    });

    Future<Goal> startScreenTime() async {
      const answers = {'current': 'About 5 hours', 'limit': '3 hours'};
      final offer = screenTime.offer(answers, data().about, data().today);
      return (await app().createGoal(
        resolutionPlan(screenTime, offer, answers, [
          ...offer.firstSteps.first.actions,
          offer.suggested[2].action,
        ]),
      ))!;
    }

    test('steps done are never read as the result improving', () async {
      final goal = await startScreenTime();
      await app().toggleDone(data().actions.first);
      expect(
        closerToResult(data().planner, goal, data().measurementsOf(goal.id)),
        'Log your progress to see the trend.',
      );

      await app().logMeasure(goal, 4);
      clock.now = DateTime(2027, 1, 5, 9);
      await app().refresh();
      await app().logMeasure(goal, 3);
      expect(
        closerToResult(data().planner, goal, data().measurementsOf(goal.id)),
        contains('decreased from about 5 h to 3.5 h'),
      );
    });

    test('records survive a restart and leave with their resolution', () async {
      final goal = await startScreenTime();
      await app().logMeasure(goal, 4);
      await app().setAbout(const AboutMe(minutes: 20));
      container = start();
      expect(data().measurementsOf(goal.id), hasLength(1));
      expect(data().about.minutes, 20);

      await app().deleteGoal(data().goals.single);
      expect(data().measurements, isEmpty);
    });

    test('saved for later has no steps and no limit', () async {
      await app().saveForLater([
        for (final r in [screenTime, english, money, dressing])
          GoalPlan(
            title: r.title,
            kind: GoalKind.routine,
            actions: const [],
            resolution: r.id,
          ),
      ]);
      expect(data().goals, hasLength(4));
      expect(data().activeGoals, isEmpty);
      expect(data().canAddGoal, isTrue);

      final later = data().goals.first;
      await app().createGoal(
        const GoalPlan(
          title: 'Reduce phone screen time',
          kind: GoalKind.routine,
          actions: [ActionDraft(title: 'Phone-free meal')],
        ),
        replaceId: later.id,
      );
      expect(data().goals, hasLength(4));
      expect(data().goal(later.id)!.isActive, isTrue);
    });

    test('a hard week proposes less, an easy one changes nothing', () async {
      final goal = await startScreenTime();
      clock.now = DateTime(2027, 1, 10, 9);
      await app().refresh();
      final from = reviewWeek(data().today);

      final hard = reviewChange(data().planner, goal, from, Felt.difficult)!;
      expect(hard.perWeek, lessThan(hard.action.timesPerWeek));

      final easy = reviewChange(data().planner, goal, from, Felt.easy)!;
      expect(easy.hasChange, isFalse);
    });

    test('nothing about drinking reaches the lock screen', () async {
      final offer = drinking.offer(const {}, data().about, data().today);
      await app().createGoal(
        resolutionPlan(drinking, offer, const {}, [
          for (final s in offer.suggested) s.action,
        ]),
      );
      final reminders = buildReminders(
        data().planner,
        overviewTime: '10:00',
        now: clock.now,
      );
      expect(reminders, isNotEmpty);
      for (final r in reminders) {
        expect(mentionsAlcohol('${r.title} ${r.body}'), isFalse);
        expect(r.body, isNot(contains('support')));
        expect(r.title, isNot(contains('support')));
      }
    });
  });
}
