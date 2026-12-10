import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/ui.dart';
import '../../domain/schedule.dart';
import '../../models/models.dart';
import '../../services/ai.dart';
import '../../state/app_controller.dart';
import '../goals/adjust_sheet.dart';
import 'action_card.dart';
import 'today_sheets.dart';

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  bool _week = false;
  bool _showDone = false;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appProvider);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Today'),
            Text(
              DateFormat('EEEE, d MMMM').format(data.today),
              style: context.texts.bodySmall,
            ),
          ],
        ),
        actions: const [
          ProfileButton(),
          SizedBox(width: Gap.s),
        ],
      ),
      body: data.goals.isEmpty
          ? EmptyState(
              icon: Icons.flag_outlined,
              title: 'What do you want to achieve?',
              message: 'Add one goal and get a small step you can take today.',
              action: PrimaryButton(
                label: 'Add a goal',
                onPressed: () => context.push('/new'),
              ),
            )
          : RefreshIndicator(
              onRefresh: () => ref.read(appProvider.notifier).refresh(),
              child: ListView(
                padding: const EdgeInsets.all(Gap.m),
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: false, label: Text('Today')),
                        ButtonSegment(value: true, label: Text('This week')),
                      ],
                      selected: {_week},
                      onSelectionChanged: (s) =>
                          setState(() => _week = s.first),
                    ),
                  ),
                  const SizedBox(height: Gap.m),
                  if (_week) ..._weekView(data) else ..._todayView(data),
                ],
              ),
            ),
    );
  }

  List<Widget> _todayView(AppData data) {
    final planner = data.planner;
    final items = planner.itemsOn(data.today);
    final open = [
      for (final i in items)
        if (!i.completed && !i.skipped) i,
    ];
    final closed = [
      for (final i in items)
        if (i.completed || i.skipped) i,
    ];
    final done = closed.where((i) => i.log!.status == LogStatus.done).length;
    final small = closed.where((i) => i.log!.status == LogStatus.small).length;
    final planned = items.where((i) => !i.skipped).length;
    final missed = planner.missedYesterday();

    final summary = items.isEmpty
        ? 'Nothing planned today.'
        : open.isEmpty
        ? 'That is today covered.'
        : open.length == 1
        ? 'You have one small step today.'
        : 'You have ${numberWord(open.length)} small steps today.';

    return [
      Text(summary, style: context.texts.titleLarge),
      if (done + small > 0)
        Text(
          [
            '$done of $planned completed',
            if (small > 0) plural(small, 'small step'),
          ].join(' · '),
          style: context.texts.bodySmall,
        ),
      const SizedBox(height: Gap.m),
      ..._welcomeBack(data, planner, items),
      for (final item in open)
        Padding(
          padding: const EdgeInsets.only(bottom: Gap.card),
          child: ActionCard(key: ValueKey(item.action.id), item: item),
        ),
      if (missed.isNotEmpty) ...[
        const SectionTitle('From yesterday'),
        for (final item in missed)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.card),
            child: _MissedCard(
              item: item,
              plannedToday: items.any((i) => i.action.id == item.action.id),
            ),
          ),
      ],
      if (closed.isNotEmpty) ...[
        TextButton.icon(
          onPressed: () => setState(() => _showDone = !_showDone),
          icon: Icon(_showDone ? Icons.expand_less : Icons.expand_more),
          label: Text('Completed and skipped (${closed.length})'),
        ),
        if (_showDone)
          for (final item in closed)
            DoneTile(key: ValueKey(item.action.id), item: item),
      ],
      // Below the actions: they matter more than a setting.
      ..._reminderOffer(data),
      if (items.isEmpty && missed.isEmpty)
        OutlinedButton.icon(
          onPressed: () => context.go('/goals'),
          icon: const Icon(Icons.flag_outlined),
          label: const Text('See my goals'),
        ),
    ];
  }

  /// After a break: an easy way back, with no judgement attached.
  List<Widget> _welcomeBack(
    AppData data,
    Planner planner,
    List<DayItem> items,
  ) {
    final actions = ref.read(appProvider.notifier);
    final quiet = planner.quietGoals().firstOrNull;
    if (quiet == null) return const [];
    final key = 'resume:${quiet.id}:${dateKey(weekStart(data.today))}';
    if (actions.dismissed(key)) return const [];
    final action = quiet.kind == GoalKind.project
        ? planner.nextTask(quiet)
        : planner.actionsOf(quiet).firstOrNull;
    if (action == null) return const [];

    return [
      Padding(
        padding: const EdgeInsets.only(bottom: Gap.card),
        child: AppCard(
          borderColor: context.colors.warning,
          padding: const EdgeInsets.all(Gap.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Welcome back', style: context.texts.titleMedium),
              Text('Ready to pick up "${quiet.title}" again?'),
              const SizedBox(height: Gap.s),
              Wrap(
                spacing: Gap.s,
                children: [
                  FilledButton(
                    style: compactButton,
                    onPressed: () async {
                      // Bring it to today if it was not already there.
                      if (!items.any((i) => i.goal.id == quiet.id)) {
                        await actions.move(
                          action,
                          from: addDays(data.today, -1),
                          to: data.today,
                        );
                      }
                      await actions.dismiss(key);
                    },
                    child: const Text('Continue today'),
                  ),
                  TextButton(
                    onPressed: () async {
                      await actions.dismiss(key);
                      if (mounted) {
                        await showAdjustSheet(
                          context,
                          action,
                          mode: AdviceMode.resume,
                        );
                      }
                    },
                    child: const Text('Adjust my plan'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ];
  }

  /// Reminders are offered after the first goal, never required before it.
  List<Widget> _reminderOffer(AppData data) {
    final actions = ref.read(appProvider.notifier);
    if (data.overviewTime != null || actions.dismissed('reminder-offer')) {
      return const [];
    }
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: Gap.card),
        child: AppCard(
          padding: const EdgeInsets.all(Gap.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('One reminder a day?', style: context.texts.titleSmall),
              Text(
                'A short morning overview. You can change it in settings.',
                style: context.texts.bodySmall,
              ),
              Wrap(
                spacing: Gap.s,
                children: [
                  TextButton(
                    onPressed: () async {
                      final allowed = await ref
                          .read(notificationProvider)
                          .requestPermission();
                      if (allowed) await actions.setOverviewTime('08:00');
                      await actions.dismiss('reminder-offer');
                      if (!allowed && mounted) {
                        showMessage(
                          context,
                          'Notifications are turned off for this app.',
                        );
                      }
                    },
                    child: const Text('Remind me at 8:00'),
                  ),
                  TextButton(
                    onPressed: () => actions.dismiss('reminder-offer'),
                    child: const Text('No thanks'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ];
  }

  List<Widget> _weekView(AppData data) {
    final planner = data.planner;
    final start = weekStart(data.today);
    return [
      for (var i = 0; i < 7; i++)
        () {
          final day = addDays(start, i);
          final items = planner.itemsOn(day);
          return Padding(
            padding: const EdgeInsets.only(bottom: Gap.s),
            child: AppCard(
              borderColor: day == data.today ? context.colors.accent : null,
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dayLabel(day, data.today),
                      style: context.texts.titleSmall,
                    ),
                    if (items.isEmpty)
                      Text('Nothing planned', style: context.texts.bodySmall),
                    for (final item in items)
                      InkWell(
                        onTap: () => openGoal(context, item.goal.id),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Icon(
                                item.completed
                                    ? Icons.check_circle
                                    : item.skipped
                                    ? Icons.remove_circle_outline
                                    : Icons.circle_outlined,
                                size: 18,
                                semanticLabel: item.completed
                                    ? 'Done'
                                    : item.skipped
                                    ? 'Skipped'
                                    : 'Not recorded',
                                color: item.completed
                                    ? context.colors.primary
                                    : context.colors.textMuted,
                              ),
                              const SizedBox(width: Gap.s),
                              Expanded(child: Text(item.action.title)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        }(),
    ];
  }
}

/// Yesterday's unrecorded action: do it, move it, skip it, or log it late.
class _MissedCard extends ConsumerWidget {
  const _MissedCard({required this.item, required this.plannedToday});

  final DayItem item;
  final bool plannedToday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.read(appProvider.notifier);
    final today = ref.watch(appProvider.select((d) => d.today));
    return AppCard(
      padding: const EdgeInsets.all(Gap.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.goal.title, style: context.texts.bodySmall),
          Text(item.action.title, style: context.texts.titleSmall),
          Wrap(
            spacing: Gap.xs,
            children: [
              if (!plannedToday) ...[
                TextButton(
                  onPressed: () =>
                      actions.move(item.action, from: item.date, to: today),
                  child: const Text('Do today'),
                ),
                TextButton(
                  onPressed: () => showMoveSheet(context, ref, item),
                  child: const Text('Move'),
                ),
              ],
              TextButton(
                onPressed: () => showSkipSheet(context, ref, item),
                child: const Text('Skip'),
              ),
              TextButton(
                onPressed: () async {
                  if (item.goal.kind == GoalKind.target) {
                    openGoal(context, item.goal.id);
                  } else {
                    await actions.toggleDone(item.action, date: item.date);
                  }
                },
                child: const Text('I did it yesterday'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
