import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../domain/coach.dart';
import '../../domain/sprint.dart';
import '../../services/ai.dart';
import '../../state/app_controller.dart';

/// On track, needs focus or off route: one colour each, everywhere.
Color paceColor(BuildContext context, Pace? pace) => switch (pace) {
  Pace.onTrack => context.colors.primary,
  Pace.needsFocus =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFFFBBF24)
        : const Color(0xFFB45309),
  Pace.offRoute => context.colors.danger,
  null => context.colors.textMuted,
};

/// Whether each resolution is on the right track, and how to correct it. The
/// status comes from the person's records; AI adds the explanation only when
/// they ask for it.
class CoachCard extends ConsumerStatefulWidget {
  const CoachCard({super.key});

  @override
  ConsumerState<CoachCard> createState() => _CoachCardState();
}

class _CoachCardState extends ConsumerState<CoachCard> {
  bool _busy = false;

  Future<void> _ask() async {
    setState(() => _busy = true);
    await runAi(
      context,
      () => ref.read(appProvider.notifier).askCoach(),
      go: (route) => context.push(route),
    );
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appProvider);
    final app = ref.read(appProvider.notifier);
    final c = context.colors;
    final saved = app.coachReport;
    // Advice older than a week no longer describes the records.
    final report =
        saved != null &&
            daysBetween(DateTime.parse(saved.date), data.today) <= 7
        ? saved
        : null;
    final checks = [
      for (final g in data.activeGoals) checkGoal(data.planner, g),
    ];
    final summary = report?.summary ?? standing(checks);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Gap.radius),
        border: Border.all(color: c.primary.withValues(alpha: 0.35)),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c.primary.withValues(alpha: 0.14), c.card],
        ),
      ),
      padding: const EdgeInsets.all(Gap.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.primary,
                ),
                child: Icon(Icons.auto_awesome, color: c.onPrimary, size: 20),
              ),
              const SizedBox(width: Gap.card),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Your coach', style: context.texts.titleMedium),
                    Text(
                      report == null
                          ? 'From your records'
                          : 'AI advice · '
                                '${dayLabel(DateTime.parse(report.date), data.today)}',
                      style: context.texts.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Gap.card),
          Text(summary),
          for (final check in checks)
            _GoalRow(check: check, item: report?.of(check.goal.id)),
          const SizedBox(height: Gap.m),
          FilledButton.icon(
            onPressed: _busy ? null : _ask,
            icon: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_awesome, size: 18),
            label: Text(report == null ? 'Ask AI coach' : 'Ask again'),
          ),
          const SizedBox(height: Gap.xs),
          // Said before it is sent, not after.
          Text(
            '${plural(data.aiRequestsLeft, 'AI request')} left. Asking sends '
            'your step names, results and recent notes to Google Gemini.',
            textAlign: TextAlign.center,
            style: context.texts.bodySmall,
          ),
          const SizedBox(height: Gap.s),
          OutlinedButton.icon(
            onPressed: () => context.push('/review'),
            icon: const Icon(Icons.tune),
            label: const Text('Review my week'),
          ),
        ],
      ),
    );
  }
}

class _GoalRow extends ConsumerWidget {
  const _GoalRow({required this.check, required this.item});

  final GoalCheck check;
  final CoachItem? item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final app = ref.read(appProvider.notifier);
    final goal = check.goal;
    final tone = paceColor(context, check.pace);
    final percent = check.percent;
    final suggestion = check.suggestion;

    // The coach's change if it has one, otherwise the records' own.
    String? change;
    Future<void> Function()? apply;
    final advice = item;
    if (advice != null) {
      if (advice.hasChange) {
        final step = ref
            .watch(appProvider.select((d) => d.actions))
            .where((a) => a.id == advice.actionId)
            .firstOrNull;
        if (step != null) {
          final parts = [
            if (advice.perWeek != null) '${advice.perWeek}× a week',
            if (advice.minutes != null) '${advice.minutes} min',
            if (advice.smallTitle != null) 'busy days: ${advice.smallTitle}',
          ].join(', ');
          change = '${step.title}, $parts';
          apply = () => app.applyCoach(advice);
        }
      }
    } else if (suggestion != null) {
      change = '${suggestion.action.title}, ${suggestion.perWeek}× a week';
      apply = () => app.adjust(suggestion.action, perWeek: suggestion.perWeek);
    }

    return Padding(
      padding: const EdgeInsets.only(top: Gap.card),
      child: Material(
        color: c.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Gap.control + 2),
          side: BorderSide(color: c.border.withValues(alpha: 0.5)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/goal/${goal.id}'),
          child: Padding(
            padding: const EdgeInsets.all(Gap.card),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    ExcludeSemantics(
                      child: Icon(goalIcon(goal), color: c.primary, size: 20),
                    ),
                    const SizedBox(width: Gap.s),
                    Expanded(
                      child: Text(goal.title, style: context.texts.titleSmall),
                    ),
                    const SizedBox(width: Gap.s),
                    Flexible(
                      child: Pill(
                        check.pace?.label ??
                            (percent == null ? 'Just started' : ''),
                        color: tone,
                      ),
                    ),
                  ],
                ),
                if (percent != null) ...[
                  const SizedBox(height: Gap.s),
                  LinearProgressIndicator(
                    value: percent / 100,
                    minHeight: 6,
                    color: tone,
                    borderRadius: BorderRadius.circular(99),
                    backgroundColor: c.border,
                    semanticsLabel: '$percent% of planned sessions',
                  ),
                  const SizedBox(height: Gap.xs),
                  Text(
                    '${math.min(check.did, check.planned)} of '
                    '${check.planned} planned, last week and this one',
                    style: context.texts.bodySmall,
                  ),
                ],
                if (advice != null) ...[
                  const SizedBox(height: Gap.s),
                  Text(advice.message),
                ],
                const SizedBox(height: Gap.s),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.lightbulb_outline, size: 18, color: tone),
                    const SizedBox(width: Gap.s),
                    Expanded(
                      child: Text(
                        advice != null && advice.tip.isNotEmpty
                            ? advice.tip
                            : check.tip,
                        style: context.texts.bodySmall,
                      ),
                    ),
                  ],
                ),
                if (change != null && goal.isActive) ...[
                  const SizedBox(height: Gap.s),
                  Text(
                    'Suggested change: $change',
                    style: context.texts.labelLarge,
                  ),
                  const SizedBox(height: Gap.xs),
                  FilledButton.tonalIcon(
                    style: compactButton,
                    onPressed: () async {
                      await apply!();
                      if (context.mounted) {
                        showMessage(context, 'Plan updated.');
                      }
                    },
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Apply change'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
