import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../domain/schedule.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../goals/adjust_sheet.dart';
import 'today_sheets.dart';

/// Whether this action is how a target goal's total grows.
bool _addsAmount(DayItem item) =>
    item.goal.kind == GoalKind.target &&
    item.action.type == TrackingType.targetNumber;

/// "2 of 3 this week", "LKR 8,000 of 50,000", "Task 2 of 5".
String _progressLine(AppData data, DayItem item) {
  final p = data.planner;
  final goal = item.goal;
  switch (goal.kind) {
    case GoalKind.target:
      return goalFact(p, goal);
    case GoalKind.project:
      return '${p.finishedTasks(goal)} of '
          '${plural(p.actionsOf(goal).length, 'task')} completed';
    case GoalKind.routine:
      final w = p.week(goal, item.action, weekStart(data.today));
      return [
        '${w.done} of ${w.planned} this week',
        if (w.small > 0) plural(w.small, 'small step'),
      ].join(' · ');
  }
}

/// One thing to do. The action gets the attention, not a score.
class ActionCard extends ConsumerWidget {
  const ActionCard({super.key, required this.item});

  final DayItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appProvider);
    final action = item.action;
    final log = item.log;
    final partial = log != null && log.hasEffort;
    final meta = [
      if (action.minutes != null) '${action.minutes} min',
      _progressLine(data, item),
      if (partial && !_addsAmount(item))
        logSummary(action, log, item.goal.kind),
    ].join(' · ');

    return AppCard(
      padding: const EdgeInsets.all(Gap.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ExcludeSemantics(child: Text(goalEmoji(item.goal))),
              const SizedBox(width: Gap.s),
              Expanded(
                child: Text(item.goal.title, style: context.texts.bodySmall),
              ),
              PopupMenuButton<String>(
                tooltip: 'More for ${action.title}',
                icon: const Icon(Icons.more_horiz),
                onSelected: (choice) async {
                  switch (choice) {
                    case 'smaller':
                      await showSmallerStep(context, item);
                    case 'move':
                      await showMoveSheet(context, ref, item);
                    case 'skip':
                      await showSkipSheet(context, ref, item);
                    case 'easier':
                      await showAdjustSheet(context, action);
                    case 'open':
                      openGoal(context, item.goal.id);
                    case 'pause':
                      await ref
                          .read(appProvider.notifier)
                          .setStatus(item.goal, GoalStatus.paused);
                      if (context.mounted) {
                        showMessage(
                          context,
                          'Paused. Resume it from My Resolutions.',
                        );
                      }
                  }
                },
                itemBuilder: (_) => [
                  if (!_addsAmount(item))
                    const PopupMenuItem(
                      value: 'smaller',
                      child: Text('Make it smaller'),
                    ),
                  if (!(item.log?.hasEffort ?? false))
                    const PopupMenuItem(value: 'move', child: Text('Move')),
                  const PopupMenuItem(value: 'skip', child: Text('Skip today')),
                  const PopupMenuItem(
                    value: 'easier',
                    child: Text('Make this easier'),
                  ),
                  const PopupMenuItem(
                    value: 'open',
                    child: Text('Open resolution'),
                  ),
                  const PopupMenuItem(
                    value: 'pause',
                    child: Text('Pause resolution'),
                  ),
                ],
              ),
            ],
          ),
          Text(action.title, style: context.texts.titleMedium),
          const SizedBox(height: 2),
          Text(meta, style: context.texts.bodySmall),
          if (action.type == TrackingType.subTasks) _Checklist(item: item),
          const SizedBox(height: Gap.card),
          _Controls(item: item),
        ],
      ),
    );
  }
}

class _Controls extends ConsumerStatefulWidget {
  const _Controls({required this.item});

  final DayItem item;

  @override
  ConsumerState<_Controls> createState() => _ControlsState();
}

class _ControlsState extends ConsumerState<_Controls> {
  Timer? _ticker;
  bool _stopping = false;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _done() async {
    HapticFeedback.mediumImpact();
    await ref
        .read(appProvider.notifier)
        .toggleDone(widget.item.action, date: widget.item.date);
  }

  Future<void> _timer() async {
    HapticFeedback.selectionClick();
    await ref.read(appProvider.notifier).toggleTimer(widget.item.action);
  }

  Future<void> _add() async {
    final a = widget.item.action;
    final unit = _addsAmount(widget.item) ? widget.item.goal.unit : a.unit;
    final amount = await askAmount(context, title: 'Add amount', unit: unit);
    if (amount == null) return;
    await ref
        .read(appProvider.notifier)
        .addAmount(a, amount, date: widget.item.date);
  }

  /// "4:12 left" while running; stops itself at the target.
  String? _running(DateTime? started) {
    if (started == null) {
      _ticker?.cancel();
      _ticker = null;
      _stopping = false;
      return null;
    }
    _ticker ??= Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() {}),
    );
    final a = widget.item.action;
    final elapsed = ref.read(clockProvider)().difference(started).inSeconds;
    final left =
        ((a.target - (widget.item.log?.value ?? 0)) * 60).round() - elapsed;
    if (left <= 0 && !_stopping) {
      _stopping = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _timer());
    }
    final s = left < 0 ? 0 : left;
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final a = item.action;
    final started = ref.watch(appProvider.select((d) => d.timers[a.id]));
    final clock = _running(started);
    final started0 = item.log?.hasEffort ?? false;

    final primary = <Widget>[
      if (_addsAmount(item))
        FilledButton.icon(
          style: compactButton,
          onPressed: _add,
          icon: const Icon(Icons.add),
          label: const Text('Add amount'),
        )
      else if (a.type == TrackingType.duration) ...[
        FilledButton.icon(
          style: compactButton,
          onPressed: _timer,
          icon: Icon(clock == null ? Icons.play_arrow : Icons.stop),
          label: Text(
            clock != null
                ? 'Stop · $clock left'
                : started0
                ? 'Continue'
                : 'Start',
          ),
        ),
        if (clock == null)
          OutlinedButton(onPressed: _done, child: const Text('Done')),
      ] else ...[
        FilledButton.icon(
          style: compactButton,
          onPressed: _done,
          icon: const Icon(Icons.check),
          label: Text(
            item.goal.kind == GoalKind.project ? 'Complete task' : 'Done',
          ),
        ),
        if (a.type == TrackingType.targetNumber)
          OutlinedButton(onPressed: _add, child: const Text('Add some')),
      ],
    ];

    return Wrap(
      spacing: Gap.s,
      runSpacing: Gap.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: primary,
    );
  }
}

class _Checklist extends ConsumerWidget {
  const _Checklist({required this.item});

  final DayItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = item.log?.doneSubTasks.toSet() ?? const <int>{};
    return Column(
      children: [
        for (var i = 0; i < item.action.subTasks.length; i++)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            dense: true,
            title: Text(item.action.subTasks[i]),
            value: done.contains(i),
            onChanged: (_) => ref
                .read(appProvider.notifier)
                .toggleSubTask(item.action, i, date: item.date),
          ),
      ],
    );
  }
}

/// A finished (or skipped) item: what was recorded, with a way back.
class DoneTile extends ConsumerWidget {
  const DoneTile({super.key, required this.item});

  final DayItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final actions = ref.read(appProvider.notifier);
    final small = item.log?.status == LogStatus.small;
    final timed = item.action.type == TrackingType.duration;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.s),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  item.skipped
                      ? Icons.remove_circle_outline
                      : small
                      ? Icons.check_circle_outline
                      : Icons.check_circle,
                  color: item.skipped ? c.textMuted : c.primary,
                  semanticLabel: item.skipped
                      ? 'Skipped'
                      : small
                      ? 'Small step done'
                      : 'Done',
                ),
                const SizedBox(width: Gap.card),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.action.title, style: context.texts.titleSmall),
                      Text(
                        logSummary(item.action, item.log, item.goal.kind),
                        style: context.texts.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (_addsAmount(item))
                  IconButton(
                    tooltip: 'Add more',
                    icon: const Icon(Icons.add),
                    onPressed: () async {
                      final amount = await askAmount(
                        context,
                        title: 'Add amount',
                        unit: item.goal.unit,
                      );
                      if (amount != null) {
                        await actions.addAmount(
                          item.action,
                          amount,
                          date: item.date,
                        );
                      }
                    },
                  ),
                IconButton(
                  tooltip: 'Undo ${item.action.title}',
                  icon: const Icon(Icons.undo),
                  onPressed: () => actions.clear(item.action, date: item.date),
                ),
              ],
            ),
            if (small)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => timed
                      ? actions.toggleTimer(item.action)
                      : actions.toggleDone(item.action, date: item.date),
                  child: Text(
                    !timed
                        ? 'Did the full action'
                        : ref.watch(
                            appProvider.select(
                              (d) => d.timers.containsKey(item.action.id),
                            ),
                          )
                        ? 'Stop timer'
                        : 'Continue',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
