import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/core/database/local_store.dart';
import 'package:nex30/core/utils/dates.dart';
import 'package:nex30/domain/sprint.dart';
import 'package:nex30/models/models.dart';
import 'package:nex30/state/app_controller.dart';

import 'support.dart';

/// 2027-01-04 is a Monday.
final monday = DateTime(2027, 1, 4, 9);

const walk = GoalPlan(
  title: 'Move',
  kind: GoalKind.routine,
  actions: [
    ActionDraft(title: 'Walk', weekdays: [1, 2, 3, 5], perWeek: 4),
  ],
);

void main() {
  late TestClock clock;
  late ProviderContainer container;

  setUp(() {
    clock = TestClock(monday);
    container = ProviderContainer.test(
      overrides: overrides(MemoryStore(), clock),
    );
  });

  AppController app() => container.read(appProvider.notifier);
  AppData data() => container.read(appProvider);

  Future<GoalAction> start([GoalPlan plan = walk]) async {
    final goal = (await app().createGoal(plan))!;
    return data().actions.firstWhere((a) => a.goalId == goal.id);
  }

  Future<void> on(int day) async {
    clock.now = DateTime(2027, 1, day, 9);
    await app().refresh();
  }

  List<DayMark> week() => data().consistency.marks(dateOnly(monday), 7);

  test('rest days neither break a streak nor count as misses', () async {
    final a = await start();
    for (final day in [4, 5, 6]) {
      await on(day);
      await app().toggleDone(a);
    }
    await on(8); // Thursday was a rest day.
    await app().toggleDone(a);
    expect(week(), [
      DayMark.completed,
      DayMark.completed,
      DayMark.completed,
      DayMark.rest,
      DayMark.completed,
      DayMark.upcoming,
      DayMark.upcoming,
    ]);
    expect(data().consistency.streak, 4);
    final stats = data().consistency.stats(dateOnly(monday), sprintLength);
    expect((stats.met, stats.due, stats.pace), (4, 4, 100));
  });

  test('a miss shows, and coming back is a bounce-back', () async {
    final a = await start();
    await app().toggleDone(a);
    await on(6); // Tuesday was missed.
    await app().toggleDone(a);
    expect(week()[1], DayMark.missed);
    expect(week()[2], DayMark.recovered);
    expect(data().consistency.streak, 1);
    final stats = data().consistency.stats(dateOnly(monday), sprintLength);
    expect((stats.met, stats.due, stats.bounceBacks), (2, 3, 1));
    expect(stats.pace, 67);
    expect(Pace.of(stats.pace!), Pace.needsFocus);
  });

  test('free accounts can make up one missed day a month', () async {
    final a = await start();
    await on(6);
    expect(await app().recover(a, DateTime(2027, 1, 5)), isTrue);
    expect(week()[1], DayMark.recovered);
    expect(data().canRecover, isFalse);
    expect(await app().recover(a, DateTime(2027, 1, 4)), isFalse);

    clock.now = DateTime(2027, 2, 3, 9);
    await app().refresh();
    expect(data().canRecover, isTrue);
  });

  test('a day under the person\'s own limit counts', () async {
    await app().createGoal(
      const GoalPlan(
        title: 'Smoke less',
        kind: GoalKind.routine,
        measure: Measure.count,
        limit: 2,
        actions: [],
      ),
    );
    final goal = data().goals.single;
    await app().logMeasure(goal, 2);
    expect(week().first, DayMark.completed);
    await app().logMeasure(goal, 3);
    expect(week().first, DayMark.rest);
  });

  test('the sprint rolls over every thirty days', () {
    final first = dateOnly(monday);
    expect(Sprint.at(first, addDays(first, 29)).day, 30);
    final next = Sprint.at(first, addDays(first, 30));
    expect((next.day, next.start), (1, addDays(first, 30)));
  });
}
