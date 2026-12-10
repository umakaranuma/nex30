import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/app.dart';
import 'package:nex30/core/database/local_store.dart';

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
        child: const Nex30App(useGoogleFonts: false),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Digital balance'));
    await tester.tap(find.text('Continue'));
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

  testWidgets('Pro choice continues through account creation to pricing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides(MemoryStore(), TestClock(DateTime(2027, 1, 4))),
        child: const Nex30App(useGoogleFonts: false),
      ),
    );
    await tester.pumpAndSettle();

    for (var i = 0; i < 5; i++) {
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
    }
    expect(find.text('A year of progress, one day at a time'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -450));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pro'));
    await tester.pumpAndSettle();
    expect(find.text('Continue with Free without an account'), findsOneWidget);
    await tester.tap(find.text('Create my account'));
    await tester.pumpAndSettle();

    expect(find.text('Create your account'), findsOneWidget);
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
}
