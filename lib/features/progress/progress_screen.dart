import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../domain/schedule.dart';
import '../../models/models.dart';
import '../../services/ai.dart';
import '../../state/app_controller.dart';

/// A short weekly review: what you did, what moved, and next week.
class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key});

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  bool _last = false;
  Advice? _advice;
  List<GoalAction> _advised = const [];
  bool _busy = false;

  Future<void> _review(AppData data, DateTime start) async {
    final planner = data.planner;
    final facts = <ActionFacts>[];
    final actions = <GoalAction>[];
    for (final goal in data.activeGoals) {
      for (final a in planner.actionsOf(goal)) {
        if (facts.length >= 12) break;
        if (goal.kind == GoalKind.project && planner.isFinished(a)) continue;
        final w = planner.week(goal, a, start);
        facts.add(
          ActionFacts(
            goal: goal.title,
            action: a.title,
            perWeek: a.timesPerWeek,
            minutes: a.minutes,
            done: w.done,
            small: w.small,
          ),
        );
        actions.add(a);
      }
    }
    if (facts.isEmpty) return;
    setState(() => _busy = true);
    final advice = await runAi(
      context,
      () => ref.read(appProvider.notifier).aiAdvice(AdviceMode.review, facts),
      go: context.push,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _advice = advice;
      _advised = actions;
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appProvider);
    final planner = data.planner;
    final thisWeek = weekStart(data.today);
    final start = _last ? addDays(thisWeek, -7) : thisWeek;
    final goals = [
      for (final g in data.goals)
        if (g.isActive ||
            planner
                .actionsOf(g)
                .any((a) => planner.week(g, a, start).showedUp > 0))
          g,
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Progress'),
        actions: const [
          ProfileButton(),
          SizedBox(width: Gap.s),
        ],
      ),
      body: data.goals.isEmpty
          ? const EmptyState(
              icon: Icons.insights_outlined,
              title: 'Nothing to review yet',
              message: 'Add a goal and your week shows up here.',
            )
          : ListView(
              padding: const EdgeInsets.all(Gap.m),
              children: [
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: false, label: Text('This week')),
                      ButtonSegment(value: true, label: Text('Last week')),
                    ],
                    selected: {_last},
                    onSelectionChanged: (s) => setState(() => _last = s.first),
                  ),
                ),
                const SectionTitle('What you did'),
                for (final g in goals)
                  _WeekCard(data: data, goal: g, start: start),
                const SectionTitle('Next week'),
                _nextWeek(data, thisWeek),
                const SizedBox(height: Gap.s),
                _aiReview(data, start),
                const SizedBox(height: Gap.s),
                _Details(data: data),
              ],
            ),
    );
  }

  /// One proposal at most, worked out from last week without any AI.
  Widget _nextWeek(AppData data, DateTime thisWeek) {
    final actions = ref.read(appProvider.notifier);
    final key = 'keep:${dateKey(thisWeek)}';
    final s = data.planner.suggestion(addDays(thisWeek, -7));
    if (s == null || actions.dismissed(key)) {
      return const AppCard(
        padding: EdgeInsets.all(Gap.m),
        child: SizedBox(
          width: double.infinity,
          child: Text(
            'Keep the same plan. You can change any goal from its page.',
          ),
        ),
      );
    }
    return AppCard(
      padding: const EdgeInsets.all(Gap.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.goal.title, style: context.texts.bodySmall),
          Text(
            'Last week you planned ${plural(s.planned, 'session')} of '
            '"${s.action.title}" and completed ${s.did}. Would you like to '
            'schedule ${s.perWeek} a week?',
          ),
          const SizedBox(height: Gap.s),
          Wrap(
            spacing: Gap.s,
            children: [
              FilledButton(
                style: compactButton,
                onPressed: () async {
                  await actions.adjust(s.action, perWeek: s.perWeek);
                  await actions.dismiss(key);
                },
                child: Text('Use ${plural(s.perWeek, 'session')}'),
              ),
              TextButton(
                onPressed: () => actions.dismiss(key),
                child: const Text('Keep my plan'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _aiReview(AppData data, DateTime start) {
    final advice = _advice;
    if (advice == null) {
      return Column(
        children: [
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _review(data, start),
            icon: const Icon(Icons.auto_awesome),
            label: Text(_busy ? 'Reviewing…' : 'Review my week'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
          ),
          Text(
            'AI help: ${plural(data.aiRequestsLeft, 'request')} left.',
            style: context.texts.bodySmall,
          ),
        ],
      );
    }
    final action = advice.index >= 0 && advice.index < _advised.length
        ? _advised[advice.index]
        : null;
    return AppCard(
      padding: const EdgeInsets.all(Gap.m),
      borderColor: context.colors.accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(advice.message),
          const SizedBox(height: Gap.s),
          Wrap(
            spacing: Gap.s,
            children: [
              if (advice.hasChange && action != null)
                FilledButton(
                  style: compactButton,
                  onPressed: () async {
                    await ref
                        .read(appProvider.notifier)
                        .adjust(
                          // The latest copy, in case it was edited meanwhile.
                          data.action(action.id) ?? action,
                          perWeek: advice.perWeek,
                          minutes: advice.minutes,
                          smallTitle: advice.smallTitle,
                        );
                    if (!mounted) return;
                    setState(() => _advice = null);
                    showMessage(context, 'Plan updated.');
                  },
                  child: const Text('Use this'),
                ),
              TextButton(
                onPressed: () => setState(() => _advice = null),
                child: const Text('Keep my plan'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({
    required this.data,
    required this.goal,
    required this.start,
  });

  final AppData data;
  final Goal goal;
  final DateTime start;

  @override
  Widget build(BuildContext context) {
    final planner = data.planner;
    final actions = planner.actionsOf(goal);
    final weeks = [for (final a in actions) planner.week(goal, a, start)];
    var done = 0, small = 0, planned = 0;
    var amount = 0.0, minutes = 0.0;
    for (var i = 0; i < actions.length; i++) {
      done += weeks[i].done;
      small += weeks[i].small;
      planned += weeks[i].planned;
      amount += weeks[i].amount;
      if (actions[i].type == TrackingType.duration) minutes += weeks[i].amount;
    }
    final smallText = small > 0 ? plural(small, 'small step') : null;
    final next = planner.nextTask(goal);

    final lines = switch (goal.kind) {
      GoalKind.routine => [
        [
          planned > 0
              ? '$done of ${plural(planned, 'session')}'
              : plural(done, 'session'),
          ?smallText,
        ].join(' · '),
        if (minutes > 0) '${plural(minutes.round(), 'minute')} recorded',
      ],
      GoalKind.target => [
        amount == 0
            ? 'Nothing added'
            : 'You added ${withUnit(amount, goal.unit)}',
        '${goalFact(planner, goal)} in total',
      ],
      GoalKind.project => [
        ['${plural(done, 'task')} completed', ?smallText].join(' · '),
        '${planner.finishedTasks(goal)} of ${plural(actions.length, 'task')} '
            'overall',
        if (next != null) 'Next: ${next.title}',
      ],
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.card),
      child: AppCard(
        padding: const EdgeInsets.all(Gap.m),
        onTap: () => context.push('/goal/${goal.id}'),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(goal.title, style: context.texts.titleSmall),
              for (final line in lines) Text(line),
              if (data.showStreaks && goal.kind == GoalKind.routine)
                Text(
                  '${plural(planner.activeWeeks(goal), 'week')} in a row',
                  style: context.texts.bodySmall,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Week-by-week counts, one goal at a time. Never one score across goals.
class _Details extends StatelessWidget {
  const _Details({required this.data});

  final AppData data;

  static const _freeWeeks = 4;
  static const _proWeeks = 12;

  String _line(Planner p, Goal g, DateTime start) {
    var done = 0, small = 0;
    var amount = 0.0;
    for (final a in p.actionsOf(g)) {
      final w = p.week(g, a, start);
      done += w.done;
      small += w.small;
      amount += w.amount;
    }
    if (g.kind == GoalKind.target) return withUnit(amount, g.unit);
    return [
      plural(done, g.kind == GoalKind.project ? 'task' : 'session'),
      if (small > 0) plural(small, 'small step'),
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final planner = data.planner;
    final thisWeek = weekStart(data.today);
    final count = data.isPro ? _proWeeks : _freeWeeks;
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: EdgeInsets.zero,
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      shape: const Border(),
      title: const Text('View details'),
      children: [
        for (final g in data.goals) ...[
          Padding(
            padding: const EdgeInsets.only(top: Gap.s),
            child: Text(g.title, style: context.texts.titleSmall),
          ),
          for (var i = 0; i < count; i++)
            if (!addDays(thisWeek, -7 * i).isBefore(weekStart(g.startDate)))
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Week of '
                      '${DateFormat('d MMM').format(addDays(thisWeek, -7 * i))}',
                      style: context.texts.bodySmall,
                    ),
                  ),
                  Flexible(
                    child: Text(
                      _line(planner, g, addDays(thisWeek, -7 * i)),
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
        ],
        if (!data.isPro)
          TextButton(
            onPressed: () => context.push('/paywall'),
            child: const Text('See 12 weeks with Pro'),
          ),
      ],
    );
  }
}
