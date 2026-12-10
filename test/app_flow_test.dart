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
    testWidgets('first goal to weekly review (${mode.name}, text x$scale)', (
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

      // No sign-in wall: the first screen asks about the goal.
      expect(find.text('What do you want to achieve?'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('goal-field')),
        'I want to improve my English.',
      );
      await tap(find.text('Continue'));

      // The AI asks one question, then proposes.
      await tap(find.text('Help me make a plan'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await tap(find.text('Speaking'));
      await tap(find.text('Help me make a plan'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Your starting plan'), findsOneWidget);
      await tap(find.text('Start goal'));

      expect(find.text('You have one small step today.'), findsOneWidget);
      await tap(find.text('No thanks'));

      // Busy day: the smaller step is recorded as exactly that.
      await tap(find.text('Smaller step'));
      await tap(find.text('I did the small step'));
      expect(find.text('0 of 1 completed · 1 small step'), findsOneWidget);
      await tap(find.text('Completed and skipped (1)'));
      expect(find.textContaining('Small step completed'), findsOneWidget);
      await tap(find.byIcon(Icons.undo));
      await tap(find.text('Done'));
      expect(find.text('1 of 1 completed'), findsOneWidget);

      // A savings goal and a project.
      await tap(find.text('Goals'));
      await tap(find.text('New goal'));
      await tap(find.text('Save money'));
      await tap(find.text('Continue'));
      await enter(find.byKey(const Key('target-amount')), '50000');
      await enter(find.byKey(const Key('target-unit')), 'LKR');
      await tap(find.text('Show my plan'));
      await tap(find.text('Start goal'));
      await tap(find.text('Add amount'));
      await tester.enterText(find.byKey(const Key('amount-field')), '8000');
      await tap(find.text('Add'));

      await tap(find.text('Goals'));
      expect(find.text('LKR 8,000 of LKR 50,000'), findsOneWidget);
      await tap(find.text('New goal'));
      await tap(find.text('Choose a template'));
      await tap(find.text('Work'));
      await tap(find.widgetWithText(ListTile, 'Publish an app'));
      await tap(find.text('Start goal'));
      expect(find.text('Complete task'), findsWidgets);

      // Move and make easier from a card.
      await tap(find.text('Move'));
      await tap(find.text('Tomorrow'));
      await toTop();
      await tap(find.text('This week'));
      await scroll();
      await toTop();
      await tap(
        find.descendant(
          of: find.byType(SegmentedButton<bool>),
          matching: find.text('Today'),
        ),
      );

      // A fourth goal meets the free limit.
      await tap(find.text('Goals'));
      await tap(find.text('New goal'));
      expect(find.text('Start 7-Day Free Trial'), findsOneWidget);
      await tap(find.byType(CloseButton));

      // Goal page: plan, history, adjust.
      await tap(find.text('Improve my English'));
      await scroll();
      await tap(find.byTooltip('Options for Speak about your day'));
      await tap(find.text('Make this easier'));
      await tap(find.text('Suggest for me'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await tap(find.text('Use this'));
      await tap(find.byType(BackButton));

      await clearMessages();
      await tap(find.text('Progress'));
      await tap(find.text('Review my week'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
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
      await tap(find.text('Adjust my plan'));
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
      await tap(find.text('Send my code'));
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
