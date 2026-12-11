import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/app.dart';
import 'package:nex30/core/database/local_store.dart';
import 'package:nex30/core/router/app_router.dart';
import 'package:nex30/models/models.dart';
import 'package:nex30/state/app_controller.dart';

import 'support.dart';

void main() {
  testWidgets('tapping a step on Today shows what was recorded', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // A Monday, then the day after.
    final clock = TestClock(DateTime(2027, 1, 4, 9));
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides(MemoryStore(), clock),
        child: const Nex30App(),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    final app = container.read(appProvider.notifier);

    await app.createGoal(
      GoalPlan(
        title: 'Sleep better',
        kind: GoalKind.routine,
        actions: [ActionDraft.timed('Phone-free meal', 10)],
      ),
    );
    final action = container.read(appProvider).planner.actions.single;
    await app.toggleDone(action);
    clock.now = DateTime(2027, 1, 5, 9);
    await app.refresh();
    container.read(routerProvider).go('/today');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Phone-free meal'));
    await tester.pumpAndSettle();

    expect(find.text('This week'), findsWidgets);
    expect(find.text('Your records'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.textContaining('1 of'), findsWidgets);

    await tester.ensureVisible(find.text('Edit or correct'));
    await tester.tap(find.text('Edit or correct'));
    await tester.pumpAndSettle();
    expect(find.text('My chosen steps'), findsOneWidget);
  });
}
