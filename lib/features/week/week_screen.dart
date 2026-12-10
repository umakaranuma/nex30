import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/ui.dart';
import '../../domain/schedule.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../goals/adjust_sheet.dart';
import '../today/today_sheets.dart';

/// The next seven days, how heavy each one is, and ways to lighten it.
class WeekScreen extends ConsumerWidget {
  const WeekScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appProvider);
    final planner = data.planner;
    final days = [for (var i = 0; i < 7; i++) addDays(data.today, i)];
    final items = [
      for (final day in days)
        [
          for (final i in planner.itemsOn(day))
            if (!i.skipped) i,
        ],
    ];
    final minutes = [
      for (final list in items) minutesFor(list.map((i) => i.action)),
    ];
    final total = minutes.fold(0, (a, b) => a + b);
    final budget = data.about.minutes;
    final heavy = budget == null ? 0 : minutes.where((m) => m > budget).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Week'),
        actions: const [
          ProfileButton(),
          SizedBox(width: Gap.s),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(Gap.m),
        children: [
          Text(
            total == 0
                ? 'Nothing planned for the next seven days.'
                : 'About $total minutes over the next seven days.',
            style: context.texts.titleMedium,
          ),
          if (heavy > 0)
            Text(
              '${plural(heavy, 'day')} over your $budget minutes. Tap a step '
              'to lighten it.',
              style: context.texts.bodySmall?.copyWith(
                color: context.colors.warning,
              ),
            ),
          const SizedBox(height: Gap.m),
          for (var i = 0; i < days.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.s),
              child: AppCard(
                borderColor: i == 0 ? context.colors.accent : null,
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              dayLabel(days[i], data.today),
                              style: context.texts.titleSmall,
                            ),
                          ),
                          if (minutes[i] > 0)
                            Text(
                              '${minutes[i]} min',
                              style: context.texts.bodySmall?.copyWith(
                                color: budget != null && minutes[i] > budget
                                    ? context.colors.warning
                                    : null,
                              ),
                            ),
                        ],
                      ),
                      if (items[i].isEmpty)
                        Text('Free', style: context.texts.bodySmall),
                      for (final item in items[i]) _Row(item),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Row extends ConsumerWidget {
  const _Row(this.item);

  final DayItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(
    children: [
      ExcludeSemantics(child: Text(goalEmoji(item.goal))),
      const SizedBox(width: Gap.s),
      Expanded(
        child: Text(
          item.action.title,
          style: item.completed
              ? const TextStyle(decoration: TextDecoration.lineThrough)
              : null,
          semanticsLabel: item.completed
              ? '${item.action.title}, done'
              : item.action.title,
        ),
      ),
      PopupMenuButton<String>(
        tooltip: 'Change ${item.action.title}',
        icon: const Icon(Icons.more_horiz),
        onSelected: (choice) async {
          switch (choice) {
            case 'move':
              await showMoveSheet(context, ref, item);
            case 'skip':
              await showSkipSheet(context, ref, item);
            case 'easier':
              await showAdjustSheet(context, item.action);
            case 'open':
              openGoal(context, item.goal.id);
          }
        },
        itemBuilder: (_) => [
          if (!(item.log?.hasEffort ?? false)) ...[
            const PopupMenuItem(value: 'move', child: Text('Move')),
            const PopupMenuItem(value: 'skip', child: Text('Skip this one')),
          ],
          if (item.goal.kind != GoalKind.project)
            const PopupMenuItem(
              value: 'easier',
              child: Text('Make this easier'),
            ),
          const PopupMenuItem(value: 'open', child: Text('Open resolution')),
        ],
      ),
    ],
  );
}
