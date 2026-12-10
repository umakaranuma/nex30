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
import '../../state/app_controller.dart';
import 'resolution_progress.dart';

/// Results, kept apart from effort, and the way into the weekly review.
class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Progress'),
        actions: const [
          ProfileButton(),
          SizedBox(width: Gap.s),
        ],
      ),
      body: data.activeGoals.isEmpty
          ? const EmptyState(
              icon: Icons.insights_outlined,
              title: 'Nothing to review yet',
              message: 'Start a resolution and your progress shows up here.',
            )
          : ListView(
              padding: const EdgeInsets.all(Gap.m),
              children: [
                SizedBox(
                  width: double.infinity,
                  child: PrimaryButton(
                    label: 'Review my week',
                    onPressed: () => context.push('/review'),
                  ),
                ),
                const SizedBox(height: Gap.m),
                for (final g in data.activeGoals)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gap.card),
                    child: AppCard(
                      padding: const EdgeInsets.all(Gap.m),
                      onTap: () => context.push('/goal/${g.id}'),
                      child: SizedBox(
                        width: double.infinity,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${goalEmoji(g)}  ${g.title}',
                              style: context.texts.titleMedium,
                            ),
                            ResolutionProgress(goal: g),
                          ],
                        ),
                      ),
                    ),
                  ),
                _Details(data: data),
              ],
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
