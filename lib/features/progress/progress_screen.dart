import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/ui.dart';
import '../../domain/schedule.dart';
import '../../domain/sprint.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import 'heatmap.dart';
import 'resolution_progress.dart';
import 'route_coach.dart';
import 'scorecard.dart';

enum _Range { week, sprint, year }

/// Consistency first, then each resolution's own result, kept apart from it.
class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key});

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  _Range _range = _Range.sprint;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const PageHeader(overline: 'Your journey', title: 'Progress'),
            Expanded(
              child: data.activeGoals.isEmpty
                  ? const EmptyState(
                      icon: Icons.insights_outlined,
                      title: 'Nothing to review yet',
                      message:
                          'Start a resolution and your progress shows up here.',
                    )
                  : PageWidth(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(
                          Gap.m,
                          Gap.s,
                          Gap.m,
                          Gap.xl,
                        ),
                        children: _content(data),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(AppData data) {
    final consistency = data.consistency;
    final sprint = consistency.sprint;
    final stats = consistency.stats(sprint.start, sprintLength);
    final blocked = hurdles(data.logs.values, data.blockers, data.today);
    final coach = RouteCoach(data: data, stats: stats);
    // Asked for AI progress reviews: the coach leads.
    final coachFirst = data.about.wantsReviews;
    const space = SizedBox(height: Gap.m);

    return [
      SegmentedButton<_Range>(
        showSelectedIcon: false,
        segments: [
          const ButtonSegment(value: _Range.week, label: Text('Week')),
          const ButtonSegment(value: _Range.sprint, label: Text('30 Days')),
          ButtonSegment(
            value: _Range.year,
            label: Text('Year ${data.today.year}'),
          ),
        ],
        selected: {_range},
        onSelectionChanged: (s) => setState(() => _range = s.single),
      ),
      space,
      if (coachFirst) ...[coach, space],
      AppCard(
        padding: const EdgeInsets.all(Gap.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: switch (_range) {
            _Range.week => _week(data, consistency),
            _Range.sprint => _sprint(data, sprint, stats),
            _Range.year => _year(data, consistency),
          },
        ),
      ),
      space,
      if (!coachFirst) ...[coach, space],
      AppCard(
        padding: const EdgeInsets.all(Gap.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('What got in the way', style: context.texts.titleSmall),
            const SizedBox(height: Gap.s),
            Wrap(
              spacing: Gap.s,
              runSpacing: Gap.xs,
              children: [
                for (final e in blocked.entries)
                  Pill(
                    '${e.key} (${e.value})',
                    color: e.value > 0
                        ? context.colors.warning
                        : context.colors.textMuted,
                  ),
              ],
            ),
          ],
        ),
      ),
      space,
      FilledButton.icon(
        onPressed: () => showScorecard(
          context,
          sprint: sprint,
          stats: stats,
          streak: consistency.streak,
        ),
        icon: const Icon(Icons.ios_share),
        label: const Text('Share 30-Day Scorecard'),
      ),
      SectionTitle('Your results', count: data.activeGoals.length),
      for (final g in data.activeGoals)
        Padding(
          padding: const EdgeInsets.only(bottom: Gap.card),
          child: AppCard(
            padding: const EdgeInsets.all(Gap.m),
            onTap: () => context.push('/goal/${g.id}'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    ExcludeSemantics(
                      child: IconTile(
                        goalIcon(g),
                        color: goalTint(context, g),
                        size: 36,
                      ),
                    ),
                    const SizedBox(width: Gap.card),
                    Expanded(
                      child: Text(g.title, style: context.texts.titleMedium),
                    ),
                    Icon(Icons.chevron_right, color: context.colors.textMuted),
                  ],
                ),
                const Divider(height: Gap.l),
                ResolutionProgress(goal: g),
              ],
            ),
          ),
        ),
      _Details(data: data),
    ];
  }

  List<Widget> _heatmap(
    String title,
    String detail,
    DateTime start,
    List<DayMark> marks,
  ) => [
    Text(title, style: context.texts.titleMedium),
    Text(detail, style: context.texts.bodySmall),
    const SizedBox(height: Gap.s),
    Heatmap(start: start, marks: marks, colors: context.colors),
    const SizedBox(height: Gap.card),
    const HeatmapLegend(),
  ];

  List<Widget> _week(AppData data, Consistency consistency) {
    final monday = weekStart(data.today);
    return _heatmap(
      'This Week',
      'A day counts when you did at least one step',
      monday,
      consistency.marks(monday, 7),
    );
  }

  List<Widget> _sprint(
    AppData data,
    Sprint sprint,
    SprintStats stats,
  ) => _heatmap(
    '$sprintLength-Day Consistency',
    'Day ${sprint.day} of $sprintLength • '
        '${DateFormat('d MMM').format(sprint.start)} to '
        '${DateFormat('d MMM').format(addDays(sprint.start, sprintLength - 1))}',
    sprint.start,
    stats.marks,
  );

  List<Widget> _year(AppData data, Consistency consistency) {
    final year = data.today.year;
    final first = consistency.anchor;
    return [
      Text('Year $year', style: context.texts.titleMedium),
      Text(
        'Days met out of days due, month by month',
        style: context.texts.bodySmall,
      ),
      const SizedBox(height: Gap.s),
      for (var month = 1; month <= data.today.month; month++)
        if (!DateTime(year, month + 1, 0).isBefore(first))
          _monthRow(
            DateTime(year, month),
            consistency.stats(
              DateTime(year, month),
              DateTime(year, month + 1, 0).day,
            ),
          ),
    ];
  }

  Widget _monthRow(DateTime month, SprintStats stats) => Padding(
    padding: const EdgeInsets.only(bottom: Gap.s),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${DateFormat('MMMM').format(month)} · '
          '${stats.met} of ${stats.due}',
        ),
        const SizedBox(height: Gap.xs),
        LinearProgressIndicator(
          value: stats.due == 0 ? 0 : stats.met / stats.due,
          minHeight: 8,
          borderRadius: BorderRadius.circular(99),
          backgroundColor: context.colors.border,
          semanticsLabel:
              '${DateFormat('MMMM').format(month)}: ${stats.met} of '
              '${stats.due} days met',
        ),
      ],
    ),
  );
}

/// Week-by-week counts, one goal at a time.
class _Details extends StatelessWidget {
  const _Details({required this.data});

  final AppData data;

  static const _freeWeeks = AppConfig.freeHistoryWeeks;
  static const _proWeeks = AppConfig.proHistoryWeeks;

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
        for (final g in data.activeGoals) ...[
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
