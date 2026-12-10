import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/app.dart';
import 'package:nex30/core/database/local_store.dart';
import 'package:nex30/state/app_controller.dart';

import 'support.dart';

/// Drives every screen on a small phone; layout overflows fail the test.
void main() {
  for (final (mode, scale) in [
    (ThemeMode.dark, 1.0),
    (ThemeMode.light, 1.0),
    (ThemeMode.light, 1.6),
  ]) {
    testWidgets('onboarding to weekly review (${mode.name}, text x$scale)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );

      final store = MemoryStore();
      await store.write('settings', {'theme': mode.name});
      final clock = TestClock(DateTime(2027, 1, 4, 9));

      await tester.pumpWidget(
        ProviderScope(
          overrides: overrides(store, clock),
          child: const Nex30App(useGoogleFonts: false),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> tap(Finder f) async {
        // Lazy lists only build what is near the screen.
        if (f.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            f,
            200,
            scrollable: find.byType(Scrollable).hitTestable().first,
          );
        }
        await tester.ensureVisible(f.first);
        await tester.pumpAndSettle();
        await tester.tap(f.first);
        await tester.pumpAndSettle();
      }

      Future<void> enter(Finder f, String text) async {
        if (f.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            f,
            200,
            scrollable: find.byType(Scrollable).hitTestable().first,
          );
        }
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.enterText(f, text);
      }

      /// Lets a snack bar leave so it covers nothing.
      Future<void> clearMessages() async {
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      }

      Future<void> toTop() async {
        await tester.drag(
          find.byType(ListView).hitTestable().first,
          const Offset(0, 3000),
        );
        await tester.pumpAndSettle();
      }

      Future<void> scroll() async {
        await tester.drag(
          find.byType(ListView).hitTestable().first,
          const Offset(0, -1500),
        );
        await tester.pumpAndSettle();
      }

      Future<void> aiWait() async {
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
      }

      // No sign-in wall: it starts by getting to know the person.
      expect(
        find.text('What would you like to improve this year?'),
        findsOneWidget,
      );
      for (final area in ['Digital balance', 'Learning', 'Money']) {
        await tap(find.textContaining(area));
      }
      await tap(find.text('Continue'));
      await tap(find.text('Reduce phone screen time'));
      await tap(find.text('Improve my English'));
      await tap(find.text('Manage my money'));
      await tap(find.text('Continue'));
      await tap(find.text('Forgetting'));
      await tap(find.text('Continue'));
      await tap(find.text('20 minutes'));
      await tap(find.text('Continue'));
      await tap(find.text('Clear daily steps'));
      await tap(find.text('Continue'));
      expect(find.text('Which would you like to start with?'), findsOneWidget);
      await tap(find.text('Help me choose'));
      await clearMessages();
      await tap(find.text('Plan these'));

      // Each resolution asks its own questions and offers its own plan.
      await tap(find.text('About 5 hours'));
      await tap(find.text('3 hours'));
      await tap(find.text('See my options'));
      expect(find.text('Which first step feels manageable?'), findsOneWidget);
      await tap(find.text('Start this plan'));

      await tap(find.text('Some basics'));
      await tap(find.text('3 days'));
      await tap(find.text('See my options'));
      await tap(find.textContaining('Suggest steps'));
      await aiWait();
      await tap(find.text('Speaking'));
      await aiWait();
      await clearMessages();
      await tap(find.text('Start this plan'));

      expect(
        find.text('A year of progress, one day at a time'),
        findsOneWidget,
      );
      await tap(find.text('Continue without an account'));

      // Today: a short list with an honest time estimate.
      expect(find.text('Monday, 4 January'), findsOneWidget);
      expect(
        find.textContaining('Three small steps for today'),
        findsOneWidget,
      );
      await tap(find.text('No thanks'));
      await toTop();

      // Busy day: the smaller step is recorded as exactly that.
      await tap(find.byTooltip('More for Phone-free meal'));
      await tap(find.text('Make it smaller'));
      await tap(find.text('I did the small step'));
      await toTop();
      expect(find.text('0 of 3 completed · 1 small step'), findsOneWidget);
      await tap(find.text('Done'));
      await toTop();
      await tap(find.byTooltip('More for Study English'));
      await tap(find.text('Move'));
      await tap(find.text('Tomorrow'));

      // A glance at each resolution, and one result logged.
      await scroll();
      expect(find.text('Your resolutions'), findsOneWidget);
      expect(find.text('Next milestone: Finish lesson one'), findsOneWidget);
      await tap(find.byTooltip('Log screen time'));
      await tester.enterText(find.byKey(const Key('amount-field')), '4');
      await tap(find.text('Add'));
      await clearMessages();

      // The one saved for later gets its plan when they are ready.
      await tap(find.text('Resolutions'));
      await tap(find.text('Manage my money'));
      await tap(find.text('Make my plan'));
      await tap(find.text('Save more'));
      await enter(find.byKey(const ValueKey('q-amount')), '50000');
      await enter(find.byKey(const ValueKey('q-currency')), 'LKR');
      await tap(find.text('See my options'));
      await tap(find.text('Start this plan'));

      await tap(find.text('My Week'));
      expect(find.textContaining('over the next seven days'), findsOneWidget);
      await scroll();

      // A fourth resolution meets the free limit.
      await tap(find.text('Resolutions'));
      await tap(find.text('Add'));
      await tap(find.text('Take care of my appearance'));
      expect(find.text('Start 7-Day Free Trial'), findsOneWidget);
      await tap(find.byType(CloseButton));
      await tap(find.byType(BackButton));

      // One resolution: outcome, steps, schedule, progress, adjust.
      await toTop();
      await tap(find.text('Improve my English'));
      expect(find.text('My outcome'), findsOneWidget);
      await tap(find.text('Make this easier'));
      await tap(find.widgetWithText(ListTile, 'Study English'));
      await tap(find.text('Suggest for me'));
      await aiWait();
      await tap(find.text('Use this'));
      await clearMessages();
      await tap(find.byType(BackButton));

      // The weekly conversation shows changes before making them.
      await tap(find.text('Progress'));
      expect(find.text('Following my plan'), findsWidgets);
      await tap(find.text('Review my week'));
      await tap(find.text('Continue'));
      await tap(find.text('Difficult'));
      await tap(find.text('Continue'));
      expect(find.text('Current plan'), findsWidgets);
      await tap(find.textContaining('Review my progress'));
      await aiWait();
      await tap(find.text('Accept changes'));
      await clearMessages();
      await tap(find.text('View details'));
      await scroll();

      // Two weeks later: a welcome back, not a penalty.
      clock.now = DateTime(2027, 1, 20, 9);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp)),
      );
      await container.read(appProvider.notifier).refresh();
      await tester.pumpAndSettle();
      await tap(find.text('Today'));
      expect(find.text('Welcome back'), findsOneWidget);
      await tap(find.text('Make this easier'));
      expect(find.text('Save changes'), findsOneWidget);
      // The system back button closes the sheet.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await tap(find.byTooltip('Profile and settings'));
      expect(find.text('Saved on this phone only'), findsOneWidget);
      await scroll();

      // Optional sign-in keeps the goals.
      await toTop();
      await tap(find.text('Sign in'));
      expect(find.text('Forgot password?'), findsOneWidget);
      await tap(find.text('New here? Create an account'));
      await tester.enterText(
        find.byKey(const Key('email-field')).last,
        'me@example.com',
      );
      await tap(find.text('Continue in demo'));
      await tester.enterText(find.byKey(const Key('otp-field')), '123456');
      await tester.pumpAndSettle();
      expect(container.read(appProvider).signedIn, isFalse);

      // A weak or mistyped password is refused.
      await tester.enterText(find.byKey(const Key('new-password')), 'short');
      await tap(find.text('Save and continue'));
      expect(find.text('Use at least 8 characters'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('new-password')),
        'secret123',
      );
      await tester.enterText(
        find.byKey(const Key('confirm-password')),
        'secret123',
      );
      await tap(find.text('Save and continue'));
      expect(container.read(appProvider).signedIn, isTrue);
      expect(container.read(appProvider).goals, hasLength(3));
    });
  }
}
