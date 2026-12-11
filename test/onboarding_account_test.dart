import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/app.dart';
import 'package:nex30/core/database/local_store.dart';
import 'package:nex30/core/router/app_router.dart';

import 'support.dart';

void main() {
  testWidgets('search finds other areas and accepts an original resolution', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides(MemoryStore(), TestClock(DateTime(2027, 1, 4))),
        child: const Nex30App(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Digital balance'));
    await tester.pumpAndSettle();

    final search = find.byKey(const Key('resolution-search'));
    await tester.enterText(search, 'career');
    await tester.pumpAndSettle();
    expect(find.text('Move my career forward'), findsOneWidget);

    await tester.enterText(search, 'Create a community garden');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use this as my resolution'));
    await tester.pumpAndSettle();
    expect(find.text('Create a community garden'), findsOneWidget);
  });

  testWidgets('every screen can be skipped, without an account', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides(MemoryStore(), TestClock(DateTime(2027, 1, 4))),
        child: const Nex30App(),
      ),
    );
    await tester.pumpAndSettle();

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Skip for now'));
      await tester.pumpAndSettle();
    }
    expect(find.text('What would you like to change?'), findsOneWidget);
  });

  testWidgets('an account made from the paywall returns to pricing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides(MemoryStore(), TestClock(DateTime(2027, 1, 4))),
        child: const Nex30App(),
      ),
    );
    await tester.pumpAndSettle();
    ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    ).read(routerProvider).push('/register?next=paywall');
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('email-field')),
      'person@example.com',
    );
    await tester.tap(find.text('Continue in demo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('otp-field')), '123456');
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('new-password')), 'secret123');
    await tester.enterText(
      find.byKey(const Key('confirm-password')),
      'secret123',
    );
    await tester.tap(find.text('Save and continue'));
    await tester.pumpAndSettle();

    expect(find.text('NEX30 PRO'), findsOneWidget);
  });

  testWidgets('a guest with an account logs in from the plans screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides(MemoryStore(), TestClock(DateTime(2027, 1, 4))),
        child: const Nex30App(),
      ),
    );
    await tester.pumpAndSettle();
    ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    ).read(routerProvider).push('/paywall');
    await tester.pumpAndSettle();

    // All three plans are listed before signing in.
    for (final plan in ['Annual', '90-Day New Year Pass', 'Monthly']) {
      expect(find.text(plan), findsOneWidget);
    }

    // Create account and log in link to each other.
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Already have an account? Log in'));
    await tester.pumpAndSettle();
    expect(find.text('Log in to get Pro'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('email-field')),
      'person@example.com',
    );
    await tester.enterText(find.byType(TextFormField).last, 'secret123');
    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    await tester.pumpAndSettle();

    expect(find.text('Start 7-Day Free Trial'), findsOneWidget);
  });
}
