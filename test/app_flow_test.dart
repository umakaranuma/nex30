import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/app.dart';
import 'package:nex30/core/database/local_store.dart';
import 'package:nex30/core/widgets/ui.dart';
import 'package:nex30/features/today/action_card.dart';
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
          child: const Nex30App(),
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
        // A focused field scrolls itself back into view.
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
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
          const Offset(0, 20000),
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
      expect(find.text('What are your 2027 resolutions?'), findsOneWidget);
      for (final area in ['Digital balance', 'Learning', 'Money']) {
        await tap(find.widgetWithText(FilterChip, area));
      }
      await tap(find.text('Reduce phone screen time'));
      await tap(find.text('Improve my English'));
      await tap(find.text('Manage my money'));
      await tap(find.text('Read more'));
      await tap(find.text('Continue'));
      await tap(find.text('Forgetting'));
      await tap(find.text('20 min'));
      await tap(find.text('Continue'));
      await tap(find.text('Clear bite-size steps'));
      await tap(find.text('See my plan'));

      /// Something on the plan card of one resolution.
      Future<void> onCard(String title, Finder what) async {
        await tester.scrollUntilVisible(
          find.text(title),
          200,
          scrollable: find.byType(Scrollable).hitTestable().first,
        );
        await tap(
          find.descendant(
            of: find.ancestor(
              of: find.text(title),
              matching: find.byType(AppCard),
            ),
            matching: what,
          ),
        );
      }

      // One screen holds every plan, ready to start as it is.
      expect(find.text('Your 30-day plan'), findsOneWidget);
      await tap(find.text('Discard'));
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Discard this plan?'), findsOneWidget);
      await tap(find.text('Keep editing'));
      expect(find.text('Your 30-day plan'), findsOneWidget);
      await tap(find.text('About 5 hours'));
      await onCard('Save money', find.byType(Switch));

      // Fine-tuning is there for those who want it.
      await onCard('Improve my English', find.text('Fine-tune'));
      await tap(find.text('Some basics'));
      await tap(find.text('3 days'));
      await tap(find.text('See my options'));
      expect(find.text('Which first step feels manageable?'), findsOneWidget);
      await tap(find.textContaining('Suggest steps'));
      await aiWait();
      await tap(find.text('Speaking'));
      await aiWait();
      await clearMessages();
      await tap(find.text('Use this plan'));
      await tap(find.text('Start my 30 days'));

      // Straight to the day: one resolution and one step to do now.
      expect(find.textContaining('Good morning'), findsOneWidget);
      expect(find.textContaining('Day 1 of 30'), findsOneWidget);
      expect(find.byTooltip('Switch resolution'), findsOneWidget);
      expect(find.byType(NextStepCard), findsOneWidget);

      /// Leaves the praise screen that follows a finished step.
      Future<void> carryOn() => tap(find.text('Continue'));

      // Busy day: the smaller step is recorded and praised as exactly that.
      await tap(find.byTooltip('More for Phone-free meal'));
      expect(find.byType(BottomSheet), findsOneWidget);
      await tap(find.text('Make it smaller'));
      await tap(find.text('I did the small step'));
      expect(find.text('A small step still counts.'), findsOneWidget);
      await carryOn();

      // A tick is praised, and asks how it went.
      await tap(find.byTooltip(RegExp('^Done: ')));
      expect(find.text('How did it feel?'), findsOneWidget);
      await tap(find.text('Hard'));
      await tester.pump();
      expect(find.text('Make it easier next time'), findsOneWidget);
      await carryOn();

      // Their own reason stays at the top of the day.
      await toTop();
      await tap(find.text('Add why this matters to you'));
      await enter(find.byType(TextField), 'To feel rested');
      await tap(find.text('Save'));
      await toTop();
      expect(find.text('To feel rested'), findsOneWidget);

      // A result is logged from its limit card.
      await tap(find.byTooltip('Log screen time'));
      expect(find.byType(BottomSheet), findsOneWidget);
      await tester.enterText(find.byKey(const Key('amount-field')), '4');
      await tap(find.text('Add'));
      await clearMessages();

      /// Chooses which resolution the tabs are about.
      Future<void> focusOn(String title) async {
        await tap(find.byTooltip('Switch resolution'));
        await tap(find.widgetWithText(ListTile, title));
      }

      await focusOn('Improve my English');
      await tap(find.byTooltip('More for Study English'));
      await tap(find.text('Move'));
      await tap(find.text('Tomorrow'));
      await clearMessages();

      // The one saved for later gets its plan when they are ready.
      await tap(find.text('My plan'));
      await tap(find.text('Manage my money'));
      await tap(find.text('Make my plan'));
      await tap(find.text('Fine-tune'));
      await tap(find.text('Save more'));
      await enter(find.byKey(const ValueKey('q-amount')), '50000');
      await enter(find.byKey(const ValueKey('q-currency')), 'LKR');
      await tap(find.text('See my options'));
      await tap(find.text('Use this plan'));
      await tap(find.text('Start my 30 days'));

      // A fourth resolution meets the free limit.
      await tap(find.text('My plan'));
      await toTop();
      await tap(find.text('Add a resolution'));
      await tap(find.text('Take care of my appearance'));
      // A guest can log in or create an account from the plans screen.
      expect(find.text('NEX30 PRO'), findsOneWidget);
      expect(find.text('Log in'), findsOneWidget);
      expect(find.text('Create account'), findsOneWidget);
      await tap(find.byType(CloseButton));
      await tap(find.byType(BackButton));

      // Everything is theirs to change: words and reminders.
      await toTop();
      await focusOn('Improve my English');
      await tap(find.text('My words'));
      await enter(find.byType(TextField), 'Speak English with ease');
      await tap(find.text('Save'));
      await toTop();
      expect(find.text('Speak English with ease'), findsWidgets);
      await tap(find.text('Morning plan'));
      await tap(find.text('Use this time'));
      expect(find.text('Every day at 08:00'), findsOneWidget);

      // One resolution in detail: outcome, steps, schedule, adjust.
      await tap(find.text('Finish, delete and history'));
      expect(find.text('My outcome'), findsOneWidget);
      await tap(find.text('Make this easier'));
      await tap(find.widgetWithText(ListTile, 'Study English'));
      await tap(find.text('Suggest for me'));
      await aiWait();
      await tap(find.text('Use this'));
      await clearMessages();
      await tap(find.byType(BackButton));

      // How it is going, one thing to improve, and the notes.
      await tap(find.text('Journey'));
      expect(find.text('Ask the AI coach'), findsOneWidget);
      await tap(find.text('My notes'));
      expect(find.text('No notes yet'), findsOneWidget);
      await tap(find.byType(BackButton));

      // The weekly conversation shows changes before making them.
      await tap(find.text('Review my week'));
      await tap(find.text('Continue'));
      await tap(find.text('Difficult'));
      await tap(find.text('Continue'));
      expect(find.text('Current plan'), findsWidgets);
      await tap(find.text('Accept changes'));
      await clearMessages();

      // Two weeks later: a welcome back, not a penalty.
      clock.now = DateTime(2027, 1, 20, 9);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp)),
      );
      await container.read(appProvider.notifier).refresh();
      await tester.pumpAndSettle();
      await tap(find.text('Today'));
      await toTop();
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
      expect(container.read(appProvider).goals, hasLength(4));
    });
  }
}
