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
import '../goals/measure_sheet.dart';
import '../review/review_screen.dart';
import 'action_card.dart';
import 'today_sheets.dart';

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  bool _showDone = false;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(DateFormat('EEEE, d MMMM').format(data.today)),
        actions: const [
          ProfileButton(),
          SizedBox(width: Gap.s),
        ],
      ),
      body: data.goals.isEmpty
          ? EmptyState(
              icon: Icons.flag_outlined,
              title: 'What would you like to change?',
              message: 'Answer a few questions and get a plan that fits you.',
              action: PrimaryButton(
                label: 'Get started',
                onPressed: () => context.push('/welcome'),
              ),
            )
          : RefreshIndicator(
              onRefresh: () => ref.read(appProvider.notifier).refresh(),
              child: ListView(
                padding: const EdgeInsets.all(Gap.m),
                children: _todayView(data),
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

    final word = numberWord(open.length);
    final minutes = minutesFor(open.map((i) => i.action));
    final summary = data.activeGoals.isEmpty
        ? 'Nothing is running yet.'
        : items.isEmpty
        ? 'Nothing planned today.'
        : open.isEmpty
        ? 'That is today covered.'
        : '${word[0].toUpperCase()}${word.substring(1)} small '
              '${open.length == 1 ? 'step' : 'steps'} for today'
              '${minutes > 0 ? ' · About $minutes minutes' : ''}';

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
      ..._reviewOffer(data),
      if (open.isNotEmpty) ...[
        AppCard(
          borderColor: context.colors.accent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Start here', style: context.texts.titleMedium),
              const SizedBox(height: Gap.xs),
              Text(open.first.action.title),
              Text(
                'One step at a time. If today is busy, we can make this easier.',
                style: context.texts.bodySmall,
              ),
              TextButton.icon(
                onPressed: () => showAdjustSheet(context, open.first.action),
                icon: const Icon(Icons.auto_awesome_outlined),
                label: const Text('Get help with this step'),
              ),
            ],
          ),
        ),
        const SizedBox(height: Gap.card),
      ],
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
      if (data.activeGoals.isEmpty)
        OutlinedButton.icon(
          onPressed: () => context.push('/add'),
          icon: const Icon(Icons.add),
          label: const Text('Start a resolution'),
        ),
      ..._resolutions(data, planner),
    ];
  }

  /// Once a week, from the weekend, for anything running a few days.
  List<Widget> _reviewOffer(AppData data) {
    final actions = ref.read(appProvider.notifier);
    final key = reviewKey(data.today);
    final weekend = data.today.weekday >= 6 || data.today.weekday == 1;
    final ready = data.activeGoals.any(
      (g) => daysBetween(g.startDate, data.today) >= 5,
    );
    if (!weekend || !ready || actions.dismissed(key)) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: Gap.card),
        child: AppCard(
          borderColor: context.colors.accent,
          padding: const EdgeInsets.all(Gap.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Your weekly review', style: context.texts.titleMedium),
              const Text('Two minutes to keep or adjust next week.'),
              const SizedBox(height: Gap.s),
              Wrap(
                spacing: Gap.s,
                children: [
                  FilledButton(
                    style: compactButton,
                    onPressed: () => context.push('/review'),
                    child: const Text('Start review'),
                  ),
                  TextButton(
                    onPressed: () => actions.dismiss(key),
                    child: const Text('Not this week'),
                  ),
                ],
              ),
            ],
          ),
        ),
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
                    child: const Text('Make this easier'),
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

  /// A compact look at each resolution; nobody has to open them every day.
  List<Widget> _resolutions(AppData data, Planner planner) => [
    if (data.activeGoals.isNotEmpty) const SectionTitle('Your resolutions'),
    for (final g in data.activeGoals)
      Padding(
        padding: const EdgeInsets.only(bottom: Gap.s),
        child: AppCard(
          onTap: () => openGoal(context, g.id),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Text(goalEmoji(g), style: context.texts.titleLarge),
              ),
              const SizedBox(width: Gap.card),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(g.title, style: context.texts.titleSmall),
                    Text(goalNote(planner, g), style: context.texts.bodySmall),
                  ],
                ),
              ),
              if (g.measure == Measure.screenTime ||
                  g.measure == Measure.spending)
                IconButton(
                  tooltip: measureAction(g),
                  icon: const Icon(Icons.edit_note),
                  onPressed: () => logMeasurement(context, ref, g),
                ),
            ],
          ),
        ),
      ),
  ];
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
                  if (item.goal.kind == GoalKind.target &&
                      item.action.type == TrackingType.targetNumber) {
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
