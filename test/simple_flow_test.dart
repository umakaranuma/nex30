import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/core/database/local_store.dart';
import 'package:nex30/domain/cheer.dart';
import 'package:nex30/models/models.dart';
import 'package:nex30/state/app_controller.dart';

import 'support.dart';

GoalPlan plan(String title, String step) => GoalPlan(
  title: title,
  kind: GoalKind.routine,
  actions: [ActionDraft(title: step)],
);

void main() {
  test('praise marks the days worth marking, and claims no result', () {
    Cheer at(int kept, int? streak, {String why = '', bool small = false}) =>
        cheerFor(
          resolution: 'Run',
          why: why,
          kept: kept,
          streak: streak,
          allDone: false,
          small: small,
        );
    expect(at(1, 1).headline, 'Day one is done.');
    expect(at(3, 3).headline, 'Brilliant. 3 days in a row.');
    expect(at(14, null).headline, 'You have shown up 14 days.');
    expect(at(5, 5, small: true).headline, 'A small step still counts.');
    expect(at(5, 5, why: 'More energy').message, contains('More energy'));
  });

  test('check-in and praise reminders follow what was done', () async {
    final clock = TestClock(DateTime(2027, 1, 4, 9));
    final store = MemoryStore();
    final notes = SilentNotifications();
    final container = ProviderContainer.test(
      overrides: overrides(store, clock, notes),
    );
    final app = container.read(appProvider.notifier);
    AppData data() => container.read(appProvider);

    await app.createGoal(plan('Run', 'Run step'));
    await app.setOverviewTime('08:00');
    await app.setEveningTime('20:00');

    String at(int day, int hour) => notes.scheduled
        .where((r) => r.at == DateTime(2027, 1, day, hour))
        .map((r) => '${r.title} | ${r.body}')
        .join();

    expect(at(4, 20), contains('Run step is still open.'));

    await app.toggleDone(data().planner.actions.single);
    // Done today: no check-in tonight, and a good word tomorrow.
    expect(at(4, 20), isEmpty);
    expect(at(5, 8), contains('Well done yesterday.'));
    expect(at(6, 8), startsWith('Your plan for today'));

    await app.setPraise(false);
    expect(at(5, 8), startsWith('Your plan for today'));
  });

  test('the chosen resolution and how a step felt are remembered', () async {
    final clock = TestClock(DateTime(2027, 1, 4, 9));
    final store = MemoryStore();
    final container = ProviderContainer.test(
      overrides: overrides(store, clock),
    );
    final app = container.read(appProvider.notifier);
    AppData data() => container.read(appProvider);

    final first = (await app.createGoal(plan('Run', 'Run step')))!;
    final second = (await app.createGoal(plan('Read', 'Read a page')))!;
    expect(data().focus!.id, first.id);

    await app.setFocus(second.id);
    final step = data().planner.actionsOf(second).single;
    await app.setFeeling(step, data().today, 'hard');

    final again = ProviderContainer.test(overrides: overrides(store, clock));
    final reopened = again.read(appProvider);
    expect(reopened.focus!.id, second.id);
    expect(reopened.feelings.values.single, 'hard');

    // Pausing it falls back to one that is still running.
    await app.setStatus(second, GoalStatus.paused);
    expect(data().focus!.id, first.id);
  });
}
