import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/trend_chart.dart';
import '../../core/widgets/ui.dart';
import '../../domain/sprint.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../vision/vision_board.dart';

class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({super.key});

  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen> {
  bool _vision = false;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appProvider);
    final active = data.activeGoals.length;
    // Late in the year, the year being planned is the next one.
    final year = data.today.month >= 11 ? data.today.year + 1 : data.today.year;
    final c = context.colors;
    return Scaffold(
      floatingActionButton: _vision
          ? null
          : FloatingActionButton.extended(
              heroTag: 'add-from-goals',
              onPressed: () => context.push('/add'),
              icon: const Icon(Icons.add),
              label: const Text('Add'),
            ),
      body: SafeArea(
        child: Column(
          children: [
            PageHeader(
              overline: _vision
                  ? 'Picture your $year milestones'
                  : data.isPro
                  ? '$active active'
                  : '$active of ${AppConfig.freeActiveGoals} free in use',
              title: _vision ? 'Vision Board' : 'Goals',
            ),
            Expanded(
              child: PageWidth(
                child: ListView(
                  // Each view keeps its own scroll position.
                  key: ValueKey(_vision),
                  padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.m, 96),
                  children: [
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      style: SegmentedButton.styleFrom(
                        selectedBackgroundColor: c.primary,
                        selectedForegroundColor: c.onPrimary,
                      ),
                      segments: const [
                        ButtonSegment(
                          value: false,
                          icon: Icon(Icons.flag_outlined),
                          label: Text('Active Sprints'),
                        ),
                        ButtonSegment(
                          value: true,
                          icon: Icon(Icons.image_outlined),
                          label: Text('Vision Board'),
                        ),
                      ],
                      selected: {_vision},
                      onSelectionChanged: (s) =>
                          setState(() => _vision = s.single),
                    ),
                    const SizedBox(height: Gap.m),
                    if (_vision)
                      VisionBoard(year: year)
                    else ...[
                      ..._active(data),
                      ..._later(data),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _active(AppData data) => [
    NoticeCard(
      icon: Icons.auto_awesome,
      color: context.colors.primary,
      title: 'Build a plan with AI',
      detail: 'Describe any goal. Get a starting plan you can edit.',
      onTap: () => context.push('/add'),
    ),
    SectionTitle(
      'In progress',
      count: data.activeGoals.isEmpty ? null : data.activeGoals.length,
    ),
    if (data.activeGoals.isEmpty)
      const Text('Nothing is running yet. Add one whenever you are ready.'),
    for (final g in data.activeGoals)
      Padding(
        padding: const EdgeInsets.only(bottom: Gap.card),
        child: _SprintCard(g, data),
      ),
  ];

  List<Widget> _later(AppData data) {
    final sections = [
      ('Saved for later', GoalStatus.later),
      ('Paused', GoalStatus.paused),
      ('Finished', GoalStatus.done),
    ];
    return [
      for (final (title, status) in sections)
        if (data.goals.any((g) => g.status == status)) ...[
          SectionTitle(
            title,
            count: data.goals.where((g) => g.status == status).length,
          ),
          GroupCard(
            children: [
              for (final g in data.goals)
                if (g.status == status)
                  ListTile(
                    onTap: () => context.push('/goal/${g.id}'),
                    leading: ExcludeSemantics(
                      child: IconTile(
                        goalIcon(g),
                        color: goalTint(context, g),
                        size: 40,
                      ),
                    ),
                    title: Text(g.title),
                    subtitle: Text(
                      status == GoalStatus.later
                          ? 'Tap to plan it when you are ready.'
                          : goalFact(data.planner, g),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                  ),
            ],
          ),
        ],
    ];
  }
}

/// One resolution's 30 days: where it is, how often it happened, the trend.
class _SprintCard extends StatelessWidget {
  const _SprintCard(this.goal, this.data);

  final Goal goal;
  final AppData data;

  @override
  Widget build(BuildContext context) {
    final consistency = data.consistencyOf(goal);
    final sprint = consistency.sprint;
    final stats = consistency.stats(sprint.start, sprintLength);
    final pace = stats.pace;
    final streak = consistency.streak;
    final c = context.colors;
    final tone = pace == null || Pace.of(pace) == Pace.onTrack
        ? c.primary
        : c.warning;
    // A flat line says nothing the bar does not.
    final varied = stats.trend.toSet().length > 1;
    return AppCard(
      padding: const EdgeInsets.all(Gap.m),
      onTap: () => context.push('/goal/${goal.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: IconTile(goalIcon(goal), color: goalTint(context, goal)),
              ),
              const SizedBox(width: Gap.card),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(goal.title, style: context.texts.titleMedium),
                    Text(
                      '${goal.area.label} · Day ${sprint.day} of $sprintLength',
                      style: context.texts.bodySmall,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: c.textMuted),
            ],
          ),
          const SizedBox(height: Gap.card),
          Row(
            children: [
              Pill(
                pace == null ? 'Just started' : Pace.of(pace).label,
                color: tone,
              ),
              const SizedBox(width: Gap.s),
              Expanded(
                child: Text(
                  goalNote(data.planner, goal),
                  textAlign: TextAlign.end,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.texts.bodySmall,
                ),
              ),
            ],
          ),
          if (goal.deadline != null)
            Text(
              'By ${DateFormat('d MMM y').format(goal.deadline!)}',
              style: context.texts.bodySmall,
            ),
          if (varied) ...[
            const SizedBox(height: Gap.card),
            TrendChart(
              stats.trend,
              height: 36,
              grid: false,
              label: 'Pace so far: $pace percent',
            ),
          ],
          const SizedBox(height: Gap.card),
          LinearProgressIndicator(
            value: stats.met / sprintLength,
            minHeight: 6,
            borderRadius: BorderRadius.circular(99),
            backgroundColor: c.border,
            semanticsLabel: '${stats.met} of $sprintLength days',
          ),
          const SizedBox(height: Gap.m),
          StatRow([
            Stat('${stats.met}/$sprintLength', 'days met'),
            Stat(pace == null ? '–' : '$pace%', 'pace', color: tone),
            if (data.showStreaks) Stat('$streak', 'day streak'),
          ]),
        ],
      ),
    );
  }
}
