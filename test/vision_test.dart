import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/app.dart';
import 'package:nex30/core/database/local_store.dart';
import 'package:nex30/domain/catalog.dart';
import 'package:nex30/domain/vision.dart';
import 'package:nex30/features/onboarding/setup_screen.dart';
import 'package:nex30/models/models.dart';
import 'package:nex30/services/revenuecat_service.dart';
import 'package:nex30/state/app_controller.dart';

import 'support.dart';

/// 2027-01-04 is a Monday.
final monday = DateTime(2027, 1, 4, 9);

GoalPlan plan(String title) => GoalPlan(
  title: title,
  kind: GoalKind.routine,
  actions: [ActionDraft.timed('$title step', 10)],
);

GoalPlan idea(String title) => savedForLater(customResolution(title));

void main() {
  group('rules', () {
    late ProviderContainer container;
    late MemoryStore store;

    AppController app() => container.read(appProvider.notifier);
    AppData data() => container.read(appProvider);

    void open() => container = ProviderContainer.test(
      overrides: overrides(store, TestClock(monday)),
    );

    setUp(() {
      store = MemoryStore();
      open();
    });

    Future<void> goPro() => app().purchase(
      const PlanOption(kind: PlanKind.annual, priceString: '', price: 0),
    );

    test('the board opens with the first sprint, not with an idea', () async {
      await app().saveForLater([idea('Visit Japan')]);
      expect(data().visionUnlocked, isFalse);
      await app().createGoal(plan('Run'));
      expect(data().visionUnlocked, isTrue);
    });

    test('a card survives a restart and can be removed', () async {
      final goal = (await app().createGoal(plan('Run')))!;
      expect(goal.toJson().containsKey('vision_image_url'), isFalse);

      await app().saveVision(goal, image: 'preset_fitness_01', why: ' Energy ');
      open();
      final saved = data().visionCards.single;
      expect(saved.visionImage, 'preset_fitness_01');
      expect(saved.visionWhy, 'Energy');

      await app().removeVision(saved);
      expect(data().visionCards, isEmpty);
      // Written as empty, so the removal reaches the server too.
      expect(data().goal(goal.id)!.toJson()['vision_image_url'], '');
    });

    test(
      'only a few ideas can wait, and starting one keeps its card',
      () async {
        await app().createGoal(plan('Run'));
        for (var i = 0; i < maxFutureCards; i++) {
          expect(
            await app().pinFutureIdea(
              idea('Idea $i'),
              image: 'preset_world_01',
              why: 'Because',
            ),
            VisionResult.saved,
          );
        }
        expect(
          await app().pinFutureIdea(
            idea('One more'),
            image: 'preset_world_01',
            why: '',
          ),
          VisionResult.backlogFull,
        );

        final waiting = data().goals.firstWhere((g) => g.title == 'Idea 0');
        await app().createGoal(plan('Idea 0'), replaceId: waiting.id);
        final started = data().goal(waiting.id)!;
        expect(started.isActive, isTrue);
        expect(started.visionImage, 'preset_world_01');
        expect(started.visionWhy, 'Because');
      },
    );

    test('free covers one own photo; Pro has no limit', () async {
      final a = (await app().createGoal(plan('Run')))!;
      final b = (await app().createGoal(plan('Read')))!;
      expect(
        await app().saveVision(a, image: 'local:one.jpg', why: ''),
        VisionResult.saved,
      );
      expect(
        await app().saveVision(b, image: 'local:two.jpg', why: ''),
        VisionResult.needsPro,
      );
      // Built-in covers stay free, and the first photo can be swapped.
      expect(
        await app().saveVision(b, image: 'preset_learn_01', why: ''),
        VisionResult.saved,
      );
      expect(
        await app().saveVision(a, image: 'local:three.jpg', why: ''),
        VisionResult.saved,
      );
      await goPro();
      expect(
        await app().saveVision(b, image: 'local:two.jpg', why: ''),
        VisionResult.saved,
      );
    });

    test('the badge comes from the sprint behind the card', () async {
      final goal = (await app().createGoal(plan('Run')))!;
      VisionBadge badge(Goal g) => visionBadge(g, data().consistencyOf(g));
      expect(badge(goal).text, 'Day 1/30 · Just started');
      expect(badge(goal.copyWith(status: GoalStatus.paused)).text, 'Paused');
    });
  });

  for (final (mode, scale) in [(ThemeMode.dark, 1.0), (ThemeMode.light, 1.6)]) {
    testWidgets('pin, check off and share (${mode.name}, text x$scale)', (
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
      await store.write('settings', {'theme': mode.name, 'onboarded': true});
      final all = overrides(store, TestClock(monday));
      final setup = ProviderContainer.test(overrides: all);
      await setup.read(appProvider.notifier).createGoal(plan('Run'));

      await tester.pumpWidget(
        ProviderScope(
          overrides: all,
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

      await tap(find.text('Goals'));
      await tap(find.text('Vision Board'));
      expect(find.text('PICTURE YOUR 2027 MILESTONES'), findsOneWidget);

      // A cover and a reason for the running sprint.
      await tap(find.text('Pin Vision Idea'));
      await tap(find.widgetWithText(ChoiceChip, 'Run'));
      await tap(find.byKey(const ValueKey('preset_fitness_02')));
      await tester.ensureVisible(find.byKey(const Key('vision-why')));
      await tester.enterText(
        find.byKey(const Key('vision-why')),
        'More energy',
      );
      await tester.pumpAndSettle();
      await tap(find.text('Save card'));
      expect(find.text('Day 1/30 · Just started'), findsOneWidget);

      // From the picture to today's step.
      await tap(find.text('Run'));
      expect(find.text('More energy'), findsOneWidget);
      await tap(find.byTooltip('Done: Run step'));
      expect(find.byTooltip('Undo Run step'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      // Something for later.
      await tap(find.text('Pin Vision Idea'));
      await tap(find.widgetWithText(ChoiceChip, 'A future idea'));
      await tester.enterText(
        find.byKey(const Key('idea-title')),
        'Visit Japan',
      );
      // The field scrolls itself into view a frame later.
      await tester.pumpAndSettle();
      await tap(find.text('Save card'));
      await tap(find.text('Visit Japan'));
      expect(find.text('Start this sprint'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      // Sharing is a Pro feature.
      await tap(find.text('Share with Pro'));
      expect(find.text('NEX30 PRO'), findsOneWidget);
    });
  }
}
