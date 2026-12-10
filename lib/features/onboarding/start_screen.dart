import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/ui.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';

/// The handoff from answering questions to actually following a daily plan.
class StartScreen extends ConsumerStatefulWidget {
  const StartScreen({super.key});

  @override
  ConsumerState<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends ConsumerState<StartScreen> {
  bool _pro = false;
  bool _busy = false;

  Future<void> _continueAsGuest() async {
    setState(() => _busy = true);
    await ref.read(appProvider.notifier).finishOnboarding();
    if (mounted) context.go('/today');
  }

  Future<void> _account() async {
    setState(() => _busy = true);
    await ref.read(appProvider.notifier).finishOnboarding();
    if (!mounted) return;
    if (ref.read(appProvider).signedIn) {
      context.go('/today');
      if (_pro) context.push('/paywall');
    } else {
      context.push(_pro ? '/register?next=paywall' : '/register');
    }
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appProvider);
    final later = data.goals
        .where((g) => g.status == GoalStatus.later)
        .toList();
    final active = data.activeGoals;
    final today = data.planner.itemsOn(data.today);
    final plannedMinutes = minutesFor(today.map((item) => item.action));

    return Scaffold(
      appBar: AppBar(title: const Text('Your starting plan')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(Gap.m),
                children: [
                  Text(
                    'A year of progress, one day at a time',
                    style: context.texts.headlineSmall,
                  ),
                  const SizedBox(height: Gap.s),
                  Text(
                    'We will bring your chosen steps together each day, help '
                    'you adjust when life changes, and review your progress weekly.',
                    style: context.texts.bodyMedium,
                  ),
                  const SizedBox(height: Gap.m),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your focus now',
                          style: context.texts.titleMedium,
                        ),
                        const SizedBox(height: Gap.s),
                        if (active.isEmpty)
                          const Text(
                            'No active resolutions yet. Add one whenever you are ready.',
                          ),
                        for (final goal in active)
                          Padding(
                            padding: const EdgeInsets.only(bottom: Gap.xs),
                            child: Text('${goal.area.emoji}  ${goal.title}'),
                          ),
                        if (later.isNotEmpty) ...[
                          const SizedBox(height: Gap.s),
                          Text(
                            '${later.length} more saved for later',
                            style: context.texts.bodySmall,
                          ),
                        ],
                        const SizedBox(height: Gap.s),
                        Text(
                          today.isEmpty
                              ? 'Your daily list will appear when a plan starts.'
                              : '${today.length} ${today.length == 1 ? 'step' : 'steps'} '
                                    'on today\'s list${plannedMinutes == 0 ? '' : ' · about $plannedMinutes minutes'}',
                          style: context.texts.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Gap.m),
                  Text('Choose how to begin', style: context.texts.titleMedium),
                  const SizedBox(height: Gap.s),
                  _planCard(
                    title: 'Free',
                    detail:
                        'Up to ${AppConfig.freeActiveGoals} active resolutions, '
                        'a daily plan, reminders and weekly reviews.',
                    selected: !_pro,
                    onTap: () => setState(() => _pro = false),
                  ),
                  const SizedBox(height: Gap.s),
                  _planCard(
                    title: 'Pro',
                    detail:
                        'Unlimited active resolutions, more AI suggestions '
                        'and longer progress history. Store prices appear before purchase.',
                    selected: _pro,
                    onTap: () => setState(() => _pro = true),
                  ),
                  const SizedBox(height: Gap.s),
                  Text(
                    'Creating an account backs up your plans. You can also start '
                    'without one and add it later. Pro is optional.',
                    style: context.texts.bodySmall,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.m, Gap.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PrimaryButton(
                    label: data.signedIn
                        ? (_pro ? 'See Pro plans' : 'Go to my day')
                        : 'Create my account',
                    busy: _busy,
                    onPressed: _account,
                  ),
                  if (!data.signedIn)
                    TextButton(
                      onPressed: _busy ? null : _continueAsGuest,
                      child: Text(
                        _pro
                            ? 'Continue with Free without an account'
                            : 'Continue without an account',
                      ),
                    ),
                  if (!data.signedIn)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => context.push(
                              _pro ? '/login?next=paywall' : '/login',
                            ),
                      child: const Text('Already have an account? Sign in'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _planCard({
    required String title,
    required String detail,
    required bool selected,
    required VoidCallback onTap,
  }) => Semantics(
    selected: selected,
    button: true,
    child: AppCard(
      borderColor: selected ? context.colors.accent : null,
      padding: const EdgeInsets.symmetric(
        horizontal: Gap.m,
        vertical: Gap.card,
      ),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 72),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected
                  ? context.colors.accent
                  : context.colors.textMuted,
            ),
            const SizedBox(width: Gap.card),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.texts.titleSmall),
                  Text(detail, style: context.texts.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
