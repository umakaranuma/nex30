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

class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({super.key});

  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen> {
  bool _saved = false;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Goals'),
        actions: const [
          ProfileButton(),
          SizedBox(width: Gap.s),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add-from-goals',
        onPressed: () => context.push('/add'),
        icon: const Icon(Icons.add),
        label: const Text('Add'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.m, 96),
        children: [
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: Text('Active')),
              ButtonSegment(value: true, label: Text('Saved')),
            ],
            selected: {_saved},
            onSelectionChanged: (s) => setState(() => _saved = s.single),
          ),
          const SizedBox(height: Gap.card),
          ...(_saved ? _later(data) : _active(data)),
        ],
      ),
    );
  }

  List<Widget> _active(AppData data) => [
    AppCard(
      borderColor: context.colors.primary,
      padding: const EdgeInsets.all(Gap.m),
      onTap: () => context.push('/add'),
      child: Row(
        children: [
          Icon(Icons.auto_awesome, color: context.colors.primary),
          const SizedBox(width: Gap.card),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI Magic Goal Breakdown',
                  style: context.texts.titleSmall,
                ),
                Text(
                  'Write what you want in plain words and get small daily steps.',
                  style: context.texts.bodySmall,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    ),
    SectionTitle('Active $sprintLength-Day Sprints'),
    if (data.activeGoals.isEmpty)
      const Text('Nothing is running yet. Add one whenever you are ready.'),
    if (!data.isPro && data.activeGoals.isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(bottom: Gap.s),
        child: Text(
          '${data.activeGoals.length} of ${AppConfig.freeActiveGoals} free '
          'resolutions active',
          style: context.texts.bodySmall,
        ),
      ),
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
    if (data.goals.every((g) => g.isActive)) {
      return const [
        Text('Nothing saved for later. Paused and finished ones show here.'),
      ];
    }
    return [
      for (final (title, status) in sections)
        if (data.goals.any((g) => g.status == status)) ...[
          SectionTitle(title),
          for (final g in data.goals)
            if (g.status == status)
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.s),
                child: AppCard(
                  onTap: () => context.push('/goal/${g.id}'),
                  child: Row(
                    children: [
                      ExcludeSemantics(
                        child: IconTile(
                          goalIcon(g),
                          color: areaColor(context.colors, g.area),
                        ),
                      ),
                      const SizedBox(width: Gap.card),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(g.title, style: context.texts.titleSmall),
                            Text(
                              status == GoalStatus.later
                                  ? 'Tap to plan it when you are ready.'
                                  : goalFact(data.planner, g),
                              style: context.texts.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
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
    return AppCard(
      padding: const EdgeInsets.all(Gap.m),
      onTap: () => context.push('/goal/${goal.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: Gap.s,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Pill(
                goal.area.label,
                color: areaColor(context.colors, goal.area),
                icon: goalIcon(goal),
              ),
              Text(
                'Day ${sprint.day} of $sprintLength',
                style: context.texts.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: Gap.s),
          Text(goal.title, style: context.texts.titleMedium),
          Text(goalNote(data.planner, goal), style: context.texts.bodySmall),
          if (goal.deadline != null)
            Text(
              'By ${DateFormat('d MMM y').format(goal.deadline!)}',
              style: context.texts.bodySmall,
            ),
          if (stats.trend.length > 1) ...[
            const SizedBox(height: Gap.s),
            TrendChart(
              stats.trend,
              height: 36,
              grid: false,
              label: 'Pace so far: $pace percent',
            ),
          ],
          const SizedBox(height: Gap.s),
          LinearProgressIndicator(
            value: stats.met / sprintLength,
            minHeight: 6,
            borderRadius: BorderRadius.circular(99),
            backgroundColor: context.colors.border,
            semanticsLabel: '${stats.met} of $sprintLength days',
          ),
          const SizedBox(height: Gap.xs),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: Gap.card,
            children: [
              Text(
                pace == null
                    ? '${stats.met} / $sprintLength days · Just started'
                    : '${stats.met} / $sprintLength days · $pace% '
                          '${Pace.of(pace).label}',
                style: context.texts.bodySmall,
              ),
              if (data.showStreaks)
                Text(
                  'Streak: ${plural(streak, 'day')}',
                  style: context.texts.bodySmall,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
