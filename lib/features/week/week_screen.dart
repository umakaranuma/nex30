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
import '../../state/app_controller.dart';
import '../goals/adjust_sheet.dart';
import '../today/today_sheets.dart';
import '../../core/widgets/options.dart';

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

    final sunday = addDays(monday, 6);
    final range = monday.month == sunday.month
        ? '${monday.day} – ${DateFormat('d MMMM').format(sunday)}'
        : '${DateFormat('d MMM').format(monday)} – '
              '${DateFormat('d MMM').format(sunday)}';

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            PageHeader(overline: range, title: 'Week'),
            Expanded(
              child: PageWidth(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    Gap.m,
                    Gap.s,
                    Gap.m,
                    Gap.xl,
                  ),
                  children: [
                    AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Gap.xs,
                        vertical: Gap.s,
                      ),
                      child: Row(
                        children: [
                          for (var i = 0; i < 7; i++)
                            Expanded(
                              child: _DayCell(
                                day: days[i],
                                selected: days[i] == selected,
                                today: days[i] == data.today,
                                busy: minutes[i] > 0,
                                heavy: budget != null && minutes[i] > budget,
                                onTap: () => setState(() => _picked = days[i]),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: Gap.card),
                    AppCard(
                      padding: const EdgeInsets.all(Gap.m),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              IconTile(
                                Icons.schedule,
                                color: over ? c.warning : c.accent,
                                size: 36,
                              ),
                              const SizedBox(width: Gap.card),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Time planned for this day',
                                      style: context.texts.titleSmall,
                                    ),
                                    Text(
                                      budget == null
                                          ? '$used mins allocated'
                                          : '$used / $budget mins allocated',
                                      style: context.texts.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (budget != null && budget > 0) ...[
                            const SizedBox(height: Gap.card),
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
                          const Divider(height: Gap.l),
                          Text(
                            total == 0
                                ? 'Nothing planned this week.'
                                : 'About $total minutes this week.',
                            style: context.texts.bodySmall,
                          ),
                          if (heavy > 0)
                            Text(
                              '${plural(heavy, 'day')} over your $budget '
                              'minutes. Tap a step to lighten it.',
                              style: context.texts.bodySmall?.copyWith(
                                color: c.warning,
                              ),
                            ),
                        ],
                      ),
                    ),
                    SectionTitle(
                      dayLabel(selected, data.today),
                      count: items.isEmpty ? null : items.length,
                    ),
                    if (items.isEmpty)
                      const AppCard(
                        padding: EdgeInsets.all(Gap.m),
                        child: Text('A free day. Rest counts too.'),
                      )
                    else
                      GroupCard(
                        children: [for (final item in items) _Row(item)],
                      ),
                    const SectionTitle('Weekly check-in'),
                    _checkIn(data, monday),
                  ],
                ),
              ),
            ),
          ],
        ),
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
          Text('What blocked you this week?', style: context.texts.titleSmall),
          const SizedBox(height: Gap.s),
          Wrap(
            spacing: Gap.s,
            runSpacing: 0,
            children: [
              for (final reason in blockerReasons)
                FilterChip(
                  avatar: optionAvatar(reason),
                  showCheckmark: false,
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
    required this.today,
    required this.busy,
    required this.heavy,
    required this.onTap,
  });

  final DateTime day;
  final bool selected;
  final bool today;

  /// Something is planned that takes time.
  final bool busy;
  final bool heavy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = selected ? c.onPrimary : null;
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
          constraints: const BoxConstraints(minHeight: 66),
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: Gap.s),
          decoration: BoxDecoration(
            color: selected ? c.primary : null,
            border: Border.all(
              color: today && !selected ? c.primary : Colors.transparent,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                Text(
                  weekdayNames[day.weekday - 1],
                  style: context.texts.bodySmall?.copyWith(color: ink),
                ),
                Text(
                  '${day.day}',
                  style: context.texts.titleMedium?.copyWith(
                    color: ink ?? (heavy ? c.warning : null),
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: !busy
                        ? Colors.transparent
                        : ink ?? (heavy ? c.warning : c.primary),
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
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.fromLTRB(Gap.card, Gap.s, Gap.xs, Gap.s),
    child: Row(
      children: [
        ExcludeSemantics(
          child: item.completed
              ? IconTile(Icons.check, color: context.colors.primary, size: 36)
              : IconTile(
                  goalIcon(item.goal),
                  color: goalTint(context, item.goal),
                  size: 36,
                ),
        ),
        const SizedBox(width: Gap.card),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.action.title,
                style: context.texts.titleSmall?.copyWith(
                  color: item.completed ? context.colors.textMuted : null,
                ),
                semanticsLabel: item.completed
                    ? '${item.action.title}, done'
                    : item.action.title,
              ),
              Text(
                [
                  if (item.completed) 'Done',
                  if (item.action.minutes != null) '${item.action.minutes} min',
                  item.goal.title,
                ].join(' · '),
                style: context.texts.bodySmall,
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Change ${item.action.title}',
          icon: Icon(Icons.more_vert, color: context.colors.textMuted),
          onPressed: () async {
            final choice = await showActionSheet(
              context,
              title: item.action.title,
              actions: [
                if (!(item.log?.hasEffort ?? false)) ...[
                  const SheetAction('move', Icons.event_repeat, 'Move'),
                  const SheetAction(
                    'skip',
                    Icons.skip_next_outlined,
                    'Skip this one',
                  ),
                ],
                if (item.goal.kind != GoalKind.project)
                  const SheetAction(
                    'easier',
                    Icons.spa_outlined,
                    'Make this easier',
                  ),
                const SheetAction('open', Icons.open_in_new, 'Open resolution'),
              ],
            );
            if (choice == null || !context.mounted) return;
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
        ),
      ],
    ),
  );
}
