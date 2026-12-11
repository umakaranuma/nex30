import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/trend_chart.dart';
import '../../core/widgets/ui.dart';
import '../../domain/coach.dart';
import '../../domain/schedule.dart';
import '../../domain/sprint.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import 'coach_card.dart';
import 'heatmap.dart';
import 'notes_view.dart';
import 'resolution_progress.dart';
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
  bool _notes = false;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const PageHeader(overline: 'Your journey', title: 'Progress'),
            PageWidth(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.m),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: false,
                        icon: Icon(Icons.insights_outlined),
                        label: Text('Overview'),
                      ),
                      ButtonSegment(
                        value: true,
                        icon: Icon(Icons.sticky_note_2_outlined),
                        label: Text('Notes'),
                      ),
                    ],
                    selected: {_notes},
                    onSelectionChanged: (v) =>
                        setState(() => _notes = v.single),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _notes
                  ? const PageWidth(child: NotesView())
                  : data.activeGoals.isEmpty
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
                          Gap.card,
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
    final c = context.colors;
    const space = SizedBox(height: Gap.card);
    var planned = 0, did = 0;
    for (final g in data.activeGoals) {
      final check = checkGoal(data.planner, g);
      planned += check.planned;
      did += math.min(check.did, check.planned);
    }

    return [
      AppCard(
        padding: const EdgeInsets.all(Gap.m),
        child: StatRow([
          Stat('${stats.met}', 'days shown up', icon: Icons.event_available),
          // The same count the coach judges by.
          Stat('$did/$planned', 'sessions, 2 weeks', icon: Icons.checklist),
          Stat('${stats.bounceBacks}', 'bounce-backs', icon: Icons.replay),
        ]),
      ),
      space,
      const CoachCard(),
      space,
      AppCard(
        padding: const EdgeInsets.all(Gap.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<_Range>(
              showSelectedIcon: false,
              segments: [
                const ButtonSegment(value: _Range.week, label: Text('Week')),
                const ButtonSegment(
                  value: _Range.sprint,
                  label: Text('30 Days'),
                ),
                ButtonSegment(
                  value: _Range.year,
                  label: Text('Year ${data.today.year}'),
                ),
              ],
              selected: {_range},
              onSelectionChanged: (s) => setState(() => _range = s.single),
            ),
            const SizedBox(height: Gap.m),
            ...switch (_range) {
              _Range.week => _week(data, consistency),
              _Range.sprint => _sprint(data, sprint, stats),
              _Range.year => _year(data, consistency),
            },
            if (_range == _Range.sprint && stats.trend.length > 1) ...[
              const SizedBox(height: Gap.m),
              TrendChart(
                stats.trend,
                height: 96,
                label: 'Pace over this sprint',
              ),
            ],
          ],
        ),
      ),
      SectionTitle('Your results', count: data.activeGoals.length),
      for (final g in data.activeGoals)
        Padding(
          padding: const EdgeInsets.only(bottom: Gap.s),
          child: AppCard(
            padding: EdgeInsets.zero,
            child: ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding: const EdgeInsets.symmetric(horizontal: Gap.card),
              childrenPadding: const EdgeInsets.fromLTRB(
                Gap.m,
                0,
                Gap.m,
                Gap.card,
              ),
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              leading: ExcludeSemantics(
                child: IconTile(
                  goalIcon(g),
                  color: goalTint(context, g),
                  size: 36,
                ),
              ),
              title: Text(g.title, style: context.texts.titleSmall),
              children: [
                ResolutionProgress(goal: g),
                TextButton.icon(
                  onPressed: () => context.push('/goal/${g.id}'),
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: const Text('Open resolution'),
                ),
              ],
            ),
          ),
        ),
      if (blocked.values.any((n) => n > 0)) ...[
        const SectionTitle('What got in the way'),
        Wrap(
          spacing: Gap.s,
          runSpacing: Gap.xs,
          children: [
            for (final e in blocked.entries)
              Pill(
                '${e.key} (${e.value})',
                color: e.value > 0 ? c.primary : c.textMuted,
              ),
          ],
        ),
      ],
      const SizedBox(height: Gap.m),
      OutlinedButton.icon(
        onPressed: () => showScorecard(
          context,
          sprint: sprint,
          stats: stats,
          streak: consistency.streak,
        ),
        icon: const Icon(Icons.ios_share),
        label: const Text('Share 30-Day Scorecard'),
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
