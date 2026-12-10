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
import '../goals/adjust_sheet.dart';
import '../today/today_sheets.dart';

/// The things that most often get in the way.
const blockerReasons = ['No time', 'Low energy', 'Forgot', 'Traveled'];

/// This week, how full each day is, and the short weekly check-in.
class WeekScreen extends ConsumerStatefulWidget {
  const WeekScreen({super.key});

  @override
  ConsumerState<WeekScreen> createState() => _WeekScreenState();
}

class _WeekScreenState extends ConsumerState<WeekScreen> {
  /// Null follows today.
  DateTime? _picked;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appProvider);
    final planner = data.planner;
    final c = context.colors;
    final monday = weekStart(data.today);
    final days = [for (var i = 0; i < 7; i++) addDays(monday, i)];
    final selected = _picked != null && days.contains(_picked)
        ? _picked!
        : data.today;
    List<DayItem> itemsOf(DateTime day) => [
      for (final i in planner.itemsOn(day))
        if (!i.skipped) i,
    ];
    final minutes = [
      for (final day in days) minutesFor(itemsOf(day).map((i) => i.action)),
    ];
    final total = minutes.fold(0, (a, b) => a + b);
    final budget = data.about.minutes;
    final heavy = budget == null ? 0 : minutes.where((m) => m > budget).length;
    final items = itemsOf(selected);
    final used = minutesFor(items.map((i) => i.action));
    final over = budget != null && used > budget;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Week'),
        actions: const [
          ProfileButton(),
          SizedBox(width: Gap.s),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(Gap.m),
        children: [
          Text('Week Planner', style: context.texts.titleLarge),
          Text(
            total == 0
                ? 'Nothing planned this week.'
                : 'About $total minutes this week.',
            style: context.texts.bodySmall,
          ),
          if (heavy > 0)
            Text(
              '${plural(heavy, 'day')} over your $budget minutes. Tap a step '
              'to lighten it.',
              style: context.texts.bodySmall?.copyWith(color: c.warning),
            ),
          const SizedBox(height: Gap.card),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: _DayCell(
                    day: days[i],
                    selected: days[i] == selected,
                    heavy: budget != null && minutes[i] > budget,
                    onTap: () => setState(() => _picked = days[i]),
                  ),
                ),
            ],
          ),
          const SizedBox(height: Gap.card),
          AppCard(
            padding: const EdgeInsets.all(Gap.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Daily Time Budget', style: context.texts.titleSmall),
                Text(
                  budget == null
                      ? '$used mins allocated'
                      : '$used / $budget mins allocated',
                  style: context.texts.bodySmall,
                ),
                if (budget != null && budget > 0) ...[
                  const SizedBox(height: Gap.s),
                  LinearProgressIndicator(
                    value: (used / budget).clamp(0, 1),
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(99),
                    backgroundColor: c.border,
                    color: over ? c.warning : c.primary,
                    semanticsLabel: '$used of $budget minutes',
                  ),
                  const SizedBox(height: Gap.xs),
                  Text(
                    over
                        ? '${used - budget} mins over'
                        : '${budget - used} mins remaining',
                    textAlign: TextAlign.end,
                    style: context.texts.bodySmall?.copyWith(
                      color: over ? c.warning : null,
                    ),
                  ),
                ],
              ],
            ),
          ),
          SectionTitle(dayLabel(selected, data.today)),
          if (items.isEmpty) const Text('A free day. Rest counts too.'),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.s),
              child: AppCard(child: _Row(item)),
            ),
          const SizedBox(height: Gap.m),
          _checkIn(data, monday),
        ],
      ),
    );
  }

  Widget _checkIn(AppData data, DateTime monday) {
    final chosen = {...?data.blockers[dateKey(monday)]};
    return AppCard(
      padding: const EdgeInsets.all(Gap.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Weekly check-in', style: context.texts.bodySmall),
          Text(
            'What blocked you this week?',
            style: context.texts.titleSmall,
          ),
          const SizedBox(height: Gap.s),
          Wrap(
            spacing: Gap.s,
            runSpacing: Gap.xs,
            children: [
              for (final reason in blockerReasons)
                FilterChip(
                  label: Text(reason),
                  selected: chosen.contains(reason),
                  onSelected: (on) {
                    on ? chosen.add(reason) : chosen.remove(reason);
                    ref.read(appProvider.notifier).saveBlockers(monday, [
                      ...chosen,
                    ]);
                  },
                ),
            ],
          ),
          const SizedBox(height: Gap.xs),
          TextButton.icon(
            onPressed: () => context.push('/review'),
            icon: const Icon(Icons.tune),
            label: const Text('Adjust my plan'),
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.selected,
    required this.heavy,
    required this.onTap,
  });

  final DateTime day;
  final bool selected;
  final bool heavy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      selected: selected,
      button: true,
      label: DateFormat('EEEE d MMMM').format(day),
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('day-${day.weekday}'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: Gap.s),
          decoration: BoxDecoration(
            color: selected ? c.primary.withValues(alpha: 0.14) : null,
            border: Border.all(
              color: selected ? c.primary : Colors.transparent,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                Text(
                  weekdayNames[day.weekday - 1],
                  style: context.texts.bodySmall,
                ),
                Text(
                  '${day.day}',
                  style: context.texts.titleMedium?.copyWith(
                    color: heavy ? c.warning : null,
                  ),
                ),
              ],
            ),
          ),
        ),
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
      ExcludeSemantics(
        child: Icon(
          goalIcon(item.goal),
          color: areaColor(context.colors, item.goal.area),
        ),
      ),
      const SizedBox(width: Gap.card),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.action.title,
              style: item.completed
                  ? const TextStyle(decoration: TextDecoration.lineThrough)
                  : null,
              semanticsLabel: item.completed
                  ? '${item.action.title}, done'
                  : item.action.title,
            ),
            if (item.action.minutes != null)
              Text(
                '${item.action.minutes} min',
                style: context.texts.bodySmall,
              ),
          ],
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
