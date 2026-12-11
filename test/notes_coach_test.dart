import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/app.dart';
import 'package:nex30/core/database/local_store.dart';
import 'package:nex30/core/router/app_router.dart';
import 'package:nex30/domain/coach.dart';
import 'package:nex30/domain/sprint.dart';
import 'package:nex30/models/models.dart';
import 'package:nex30/state/app_controller.dart';

import 'support.dart';

GoalPlan plan(String title, String step) => GoalPlan(
  title: title,
  kind: GoalKind.routine,
  actions: [ActionDraft.timed(step, 10)],
);

void main() {
  testWidgets('a note added after ticking is kept under My notes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides(MemoryStore(), TestClock(DateTime(2027, 1, 4, 9))),
        child: const Nex30App(),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    await container
        .read(appProvider.notifier)
        .createGoal(
          GoalPlan(
            title: 'Read more',
            kind: GoalKind.routine,
            actions: [const ActionDraft(title: 'Read one page')],
          ),
        );
    container.read(routerProvider).go('/today');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Done: Read one page'));
    await tester.pumpAndSettle();
    expect(find.text('Day one is done.'), findsOneWidget);
    await tester.tap(find.text('Add a note'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Easier before breakfast');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    // On the finished row straight away.
    await tester.scrollUntilVisible(
      find.text('Easier before breakfast'),
      200,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    expect(find.text('Easier before breakfast'), findsOneWidget);

    container.read(routerProvider).go('/journey');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('My notes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My notes'));
    await tester.pumpAndSettle();
    expect(find.text('Easier before breakfast'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete note'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('No notes yet'), findsOneWidget);
  });

  test('status comes from last week and this one, not from today', () async {
    final clock = TestClock(DateTime(2027, 1, 4, 9));
    final container = ProviderContainer.test(
      overrides: overrides(MemoryStore(), clock),
    );
    final app = container.read(appProvider.notifier);
    AppData data() => container.read(appProvider);

    final goal = (await app.createGoal(plan('Run', 'Run step')))!;
    // The first day: nothing has been due yet.
    expect(checkGoal(data().planner, goal).percent, isNull);

    final step = data().planner.actions.single;
    await app.toggleDone(step);
    clock.now = DateTime(2027, 1, 6, 9);
    await app.refresh();
    final check = checkGoal(data().planner, data().goal(goal.id)!);
    // Only the days that have passed since it started are counted.
    // Done on Monday, missed on Tuesday; Wednesday is still open.
    expect((check.did, check.planned), (1, 2));
    expect(check.pace, Pace.offRoute);
  });

  test('the coach is asked once, kept, and applied only on request', () async {
    final clock = TestClock(DateTime(2027, 1, 4, 9));
    final store = MemoryStore();
    final container = ProviderContainer.test(
      overrides: overrides(store, clock),
    );
    final app = container.read(appProvider.notifier);
    AppData data() => container.read(appProvider);

    await app.createGoal(plan('Run', 'Run step'));
    clock.now = DateTime(2027, 1, 13, 9);
    await app.refresh();
    final before = data().aiRequestsLeft;
    expect(app.coachReport, isNull);

    final report = await app.askCoach();
    expect(data().aiRequestsLeft, before - 1);
    expect(app.coachReport!.summary, report.summary);

    final item = report.items.single;
    expect(item.hasChange, isTrue);
    expect(data().planner.actions.single.timesPerWeek, 7);
    await app.applyCoach(item);
    expect(data().planner.actions.single.timesPerWeek, item.perWeek);
    expect(app.coachReport!.items.single.hasChange, isFalse);
  });

  test('a later week counts only the days that have passed', () async {
    // Monday the 4th, then Tuesday of the following week.
    final clock = TestClock(DateTime(2027, 1, 4, 9));
    final container = ProviderContainer.test(
      overrides: overrides(MemoryStore(), clock),
    );
    final app = container.read(appProvider.notifier);
    final goal = (await app.createGoal(plan('Run', 'Run step')))!;
    clock.now = DateTime(2027, 1, 12, 9);
    await app.refresh();
    final data = container.read(appProvider);
    // Seven days last week, and Monday this week.
    expect(checkGoal(data.planner, data.goal(goal.id)!).planned, 8);
  });
}
