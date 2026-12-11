import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../domain/cheer.dart';
import '../../domain/coach.dart';
import '../../domain/schedule.dart';
import '../../domain/sprint.dart';
import '../../models/models.dart';
import '../../services/ai.dart';
import '../../state/app_controller.dart';
import '../goals/adjust_sheet.dart';
import '../home/focus_header.dart';
import '../review/review_screen.dart';
import 'action_card.dart';
import 'limit_card.dart';
import 'praise_screen.dart';
import 'today_sheets.dart';

/// One resolution, one step to do now, and little else.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appProvider);
    final goal = data.focus;
    final hour = ref.read(clockProvider)().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
        ? 'Good afternoon'
        : 'Good evening';

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            FocusHeader(
              overline:
                  '$greeting · ${DateFormat('EEE d MMM').format(data.today)}',
              fallback: 'Today',
            ),
            Expanded(
              child: goal == null
                  ? EmptyState(
                      icon: Icons.flag_outlined,
                      title: 'What would you like to change?',
                      message:
                          'Choose one resolution and get a plan you can shape.',
                      action: PrimaryButton(
                        label: data.goals.isEmpty
                            ? 'Get started'
                            : 'Start a resolution',
                        onPressed: () => context.push(
                          data.goals.isEmpty ? '/welcome' : '/add',
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () => ref.read(appProvider.notifier).refresh(),
                      child: PageWidth(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(
                            Gap.m,
                            0,
                            Gap.m,
                            Gap.xl,
                          ),
                          children: _content(context, ref, data, goal),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    WidgetRef ref,
    AppData data,
    Goal goal,
  ) {
    final c = context.colors;
    final planner = data.planner;
    final all = planner.itemsOn(data.today);
    final items = [
      for (final i in all)
        if (i.goal.id == goal.id) i,
    ];
    // Timed steps first, in the order of the day.
    final open =
        [
          for (final i in items)
            if (!i.completed && !i.skipped) i,
        ]..sort(
          (a, b) => (a.action.reminderTime ?? '99').compareTo(
            b.action.reminderTime ?? '99',
          ),
        );
    final closed = [
      for (final i in items)
        if (i.completed || i.skipped) i,
    ];
    final consistency = data.consistencyOf(goal);
    final day = consistency.sprint.day;
    final pace = checkGoal(planner, goal).pace;
    final why = goal.visionWhy ?? '';
    // A greeting after a break comes first. Everything else waits under the
    // step, so the button is always in view.
    final welcome = _welcomeBack(context, ref, data, planner, goal, items);
    final notice = welcome != null
        ? null
        : _yesterday(context, ref, data, planner, goal) ??
              _reviewOffer(context, ref, data) ??
              _reminderOffer(context, ref, data);
    final elsewhere = {
      for (final g in data.activeGoals)
        if (g.id != goal.id)
          g: all
              .where((i) => i.goal.id == g.id && !i.completed && !i.skipped)
              .length,
    }..removeWhere((_, n) => n == 0);

    return [
      // Their reason, in their words, above everything they have to do.
      InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => editWhy(context, ref, goal),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Gap.xs),
          child: Row(
            children: [
              Icon(
                why.isEmpty ? Icons.add : Icons.favorite_outline,
                size: 18,
                color: c.primary,
              ),
              const SizedBox(width: Gap.s),
              Expanded(
                child: Text(
                  why.isEmpty ? 'Add why this matters to you' : why,
                  style: context.texts.bodyMedium?.copyWith(
                    color: why.isEmpty ? c.primary : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: Gap.s),
      LinearProgressIndicator(
        value: day / sprintLength,
        minHeight: 8,
        borderRadius: BorderRadius.circular(99),
        backgroundColor: c.border,
        semanticsLabel: 'Day $day of $sprintLength',
      ),
      const SizedBox(height: Gap.xs),
      Text(
        'Day $day of $sprintLength · ${howItGoes(pace).headline}',
        style: context.texts.bodySmall,
      ),
      const SizedBox(height: Gap.m),
      if (welcome != null) ...[welcome, const SizedBox(height: Gap.card)],
      if (open.isNotEmpty)
        NextStepCard(key: ValueKey(open.first.action.id), item: open.first)
      else
        _Quiet(done: closed.any((i) => i.completed)),
      if (notice != null) ...[const SizedBox(height: Gap.card), notice],
      for (final g in [goal])
        if (g.measure.hasDailyLimit) ...[
          const SizedBox(height: Gap.card),
          LimitCard(goal: g),
        ],
      if (open.length > 1) ...[
        const SectionTitle('After that'),
        for (final item in open.skip(1))
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.s),
            child: StepRow(key: ValueKey(item.action.id), item: item),
          ),
      ],
      if (closed.isNotEmpty) ...[
        const SectionTitle('Done today'),
        GroupCard(
          children: [
            for (final item in closed)
              DoneTile(key: ValueKey(item.action.id), item: item),
          ],
        ),
      ],
      if (elsewhere.isNotEmpty) ...[
        const SectionTitle('Also today'),
        for (final e in elsewhere.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.s),
            child: AppCard(
              onTap: () => ref.read(appProvider.notifier).setFocus(e.key.id),
              padding: const EdgeInsets.all(Gap.card),
              borderColor: c.border.withValues(alpha: 0.45),
              child: Row(
                children: [
                  Icon(goalIcon(e.key), color: c.primary, size: 22),
                  const SizedBox(width: Gap.card),
                  Expanded(
                    child: Text(e.key.title, style: context.texts.titleSmall),
                  ),
                  const SizedBox(width: Gap.s),
                  Text(plural(e.value, 'step'), style: context.texts.bodySmall),
                  Icon(Icons.chevron_right, color: c.textMuted),
                ],
              ),
            ),
          ),
      ],
    ];
  }

  /// After a break: an easy way back, with no judgement attached.
  Widget? _welcomeBack(
    BuildContext context,
    WidgetRef ref,
    AppData data,
    Planner planner,
    Goal goal,
    List<DayItem> items,
  ) {
    final app = ref.read(appProvider.notifier);
    if (!planner.quietGoals().any((g) => g.id == goal.id)) return null;
    final key = 'resume:${goal.id}:${dateKey(weekStart(data.today))}';
    if (app.dismissed(key)) return null;
    final action = goal.kind == GoalKind.project
        ? planner.nextTask(goal)
        : planner.actionsOf(goal).firstOrNull;
    if (action == null) return null;

    return NoticeCard(
      icon: Icons.waving_hand_outlined,
      color: context.colors.primary,
      title: 'Welcome back',
      message: 'One small step is enough to start again.',
      actions: [
        FilledButton(
          style: compactButton,
          onPressed: () async {
            // Bring it to today if it was not already there.
            if (items.isEmpty) {
              await app.move(
                action,
                from: addDays(data.today, -1),
                to: data.today,
              );
            }
            await app.dismiss(key);
          },
          child: const Text('Continue today'),
        ),
        TextButton(
          onPressed: () async {
            await app.dismiss(key);
            if (context.mounted) {
              await showAdjustSheet(context, action, mode: AdviceMode.resume);
            }
          },
          child: const Text('Make this easier'),
        ),
      ],
    );
  }

  /// Yesterday's unrecorded step: record it, make it up, or let it go.
  Widget? _yesterday(
    BuildContext context,
    WidgetRef ref,
    AppData data,
    Planner planner,
    Goal goal,
  ) {
    final item = planner
        .missedYesterday()
        .where((i) => i.goal.id == goal.id)
        .firstOrNull;
    if (item == null) return null;
    final app = ref.read(appProvider.notifier);
    // An amount cannot be made up on someone's behalf.
    final amount =
        goal.kind == GoalKind.target &&
        item.action.type == TrackingType.targetNumber;
    return NoticeCard(
      icon: Icons.history,
      color: context.colors.warning,
      title: 'Did you do this yesterday?',
      message: item.action.title,
      actions: [
        FilledButton(
          style: compactButton,
          onPressed: () async {
            if (amount) {
              openGoal(context, goal.id);
            } else {
              await runStep(
                context,
                item,
                () => app.toggleDone(item.action, date: item.date),
              );
            }
          },
          child: const Text('Yes, I did'),
        ),
        if (!amount)
          TextButton(
            onPressed: () async {
              if (!await app.recover(item.action, item.date) &&
                  context.mounted) {
                await context.push('/paywall');
              }
            },
            child: Text(
              data.canRecover ? 'Make it up today' : 'Make it up with Pro',
            ),
          ),
        TextButton(
          onPressed: () => showSkipSheet(context, ref, item),
          child: const Text('No'),
        ),
      ],
    );
  }

  /// Once a week, from the weekend, for anything running a few days.
  Widget? _reviewOffer(BuildContext context, WidgetRef ref, AppData data) {
    final app = ref.read(appProvider.notifier);
    final key = reviewKey(data.today);
    final weekend = data.today.weekday >= 6 || data.today.weekday == 1;
    final ready = data.activeGoals.any(
      (g) => daysBetween(g.startDate, data.today) >= 5,
    );
    if (!weekend || !ready || app.dismissed(key)) return null;
    return NoticeCard(
      icon: Icons.insights,
      color: context.colors.accent,
      title: 'Your weekly review',
      message: 'Two minutes to keep or adjust next week.',
      actions: [
        FilledButton(
          style: compactButton,
          onPressed: () => context.push('/review'),
          child: const Text('Start review'),
        ),
        TextButton(
          onPressed: () => app.dismiss(key),
          child: const Text('Not this week'),
        ),
      ],
    );
  }

  /// Reminders are offered after the first goal, never required before it.
  Widget? _reminderOffer(BuildContext context, WidgetRef ref, AppData data) {
    final app = ref.read(appProvider.notifier);
    if (data.overviewTime != null ||
        data.eveningTime != null ||
        app.dismissed('reminder-offer')) {
      return null;
    }
    return NoticeCard(
      icon: Icons.notifications_outlined,
      color: context.colors.primary,
      title: 'Want a nudge?',
      detail:
          'Your plan at 8:00 and a check-in at 20:00. Change them any time '
          'in My plan.',
      actions: [
        FilledButton(
          style: compactButton,
          onPressed: () async {
            final allowed = await ref
                .read(notificationProvider)
                .requestPermission();
            if (allowed) {
              await app.setOverviewTime('08:00');
              await app.setEveningTime('20:00');
            }
            await app.dismiss('reminder-offer');
            if (!allowed && context.mounted) {
              showMessage(
                context,
                'Notifications are turned off for this app.',
              );
            }
          },
          child: const Text('Remind me'),
        ),
        TextButton(
          onPressed: () => app.dismiss('reminder-offer'),
          child: const Text('No thanks'),
        ),
      ],
    );
  }
}

/// Asks for, or changes, why this resolution matters to them.
Future<void> editWhy(BuildContext context, WidgetRef ref, Goal goal) async {
  final app = ref.read(appProvider.notifier);
  final text = await askText(
    context,
    title: 'Why does this matter to you?',
    initial: goal.visionWhy ?? '',
    maxLength: 140,
  );
  if (text != null) await app.updateGoal(goal.copyWith(visionWhy: text));
}

/// Nothing left to do: say so warmly, and stop.
class _Quiet extends StatelessWidget {
  const _Quiet({required this.done});

  /// Whether something was done today, as opposed to nothing planned.
  final bool done;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(Gap.l),
      borderColor: c.primary.withValues(alpha: 0.4),
      child: Column(
        children: [
          Icon(
            done ? Icons.emoji_events_outlined : Icons.spa_outlined,
            size: 44,
            color: c.primary,
          ),
          const SizedBox(height: Gap.card),
          Text(
            done ? 'All done for today' : 'Nothing planned today',
            textAlign: TextAlign.center,
            style: context.texts.titleLarge,
          ),
          const SizedBox(height: Gap.xs),
          Text(
            done
                ? 'You kept your word to yourself. See you tomorrow.'
                : 'Rest is part of the plan.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
