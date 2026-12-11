import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/option_icons.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../domain/schedule.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../goals/adjust_sheet.dart';
import 'today_controls.dart';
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

/// One thing to do: what it is, and the one control it needs.
class ActionCard extends ConsumerStatefulWidget {
  const ActionCard({super.key, required this.item});

  final DayItem item;

  @override
  ConsumerState<ActionCard> createState() => _ActionCardState();
}

class _ActionCardState extends ConsumerState<ActionCard> {
  bool? _stepsOpen;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appProvider);
    final item = widget.item;
    final action = item.action;
    final log = item.log;
    final partial = log != null && log.hasEffort;
    final steps = action.type == TrackingType.subTasks;
    // Open to begin with for those who asked for bite-size steps.
    final open = _stepsOpen ?? data.about.wantsSteps;
    final done = log?.doneSubTasks.length ?? 0;
    final extra = [
      if (partial && !_addsAmount(item))
        logSummary(action, log, item.goal.kind),
      ?log?.note,
    ].join(' · ');

    // A small counter needs a line of its own; one button sits beside.
    final counter =
        action.type == TrackingType.targetNumber &&
        !_addsAmount(item) &&
        action.target <= 20;
    final controls = _Controls(item: item);
    final (icon, _) = actionArt(
      action.title,
      item.goal.resolution,
      item.goal.title,
      item.goal.area,
    );
    final header = Row(
      children: [
        ExcludeSemantics(child: IconTile(icon, color: context.colors.primary)),
        const SizedBox(width: Gap.card),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(action.title, style: context.texts.titleSmall),
              Text(
                [
                  if (action.minutes != null) '${action.minutes} min',
                  _progressLine(data, item),
                ].join(' · '),
                style: context.texts.bodySmall,
              ),
              if (extra.isNotEmpty)
                Text(
                  extra,
                  style: context.texts.bodySmall?.copyWith(
                    color: context.colors.primary,
                  ),
                ),
            ],
          ),
        ),
        if (!counter) ...[const SizedBox(width: Gap.s), controls],
        _menu(context),
      ],
    );

    return AppCard(
      padding: const EdgeInsets.fromLTRB(Gap.card, Gap.card, Gap.xs, Gap.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          if (counter) ...[
            const SizedBox(height: Gap.s),
            Padding(
              padding: const EdgeInsets.only(right: Gap.s),
              child: Align(alignment: Alignment.centerRight, child: controls),
            ),
          ],
          if (steps) ...[
            const Divider(height: Gap.l),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() => _stepsOpen = !open),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, Gap.s, 6, Gap.s),
                child: Row(
                  children: [
                    Text(
                      '$done of ${action.subTasks.length} done',
                      style: context.texts.labelLarge,
                    ),
                    const SizedBox(width: Gap.card),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: action.subTasks.isEmpty
                            ? 0
                            : done / action.subTasks.length,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(99),
                        backgroundColor: context.colors.border,
                      ),
                    ),
                    const SizedBox(width: Gap.s),
                    Icon(
                      open ? Icons.expand_less : Icons.expand_more,
                      color: context.colors.textMuted,
                    ),
                  ],
                ),
              ),
            ),
            if (open) _Checklist(item: item),
          ],
        ],
      ),
    );
  }

  Widget _menu(BuildContext context) {
    final item = widget.item;
    final action = item.action;
    return IconButton(
      tooltip: 'More for ${action.title}',
      icon: Icon(Icons.more_vert, color: context.colors.textMuted),
      padding: EdgeInsets.zero,
      onPressed: () async {
        final choice = await showActionSheet(
          context,
          title: action.title,
          actions: [
            if (action.type == TrackingType.duration)
              const SheetAction(
                'done',
                Icons.check_circle_outline,
                'Mark done',
              ),
            if (!_addsAmount(item))
              const SheetAction('smaller', Icons.compress, 'Make it smaller'),
            const SheetAction(
              'note',
              Icons.sticky_note_2_outlined,
              'Add a note',
            ),
            if (!(item.log?.hasEffort ?? false))
              const SheetAction('move', Icons.event_repeat, 'Move'),
            const SheetAction('skip', Icons.skip_next_outlined, 'Skip today'),
            const SheetAction('easier', Icons.spa_outlined, 'Make this easier'),
            const SheetAction('open', Icons.open_in_new, 'Open resolution'),
            const SheetAction(
              'pause',
              Icons.pause_circle_outline,
              'Pause resolution',
            ),
          ],
        );
        if (choice == null || !context.mounted) return;
        final app = ref.read(appProvider.notifier);
        switch (choice) {
          case 'done':
            await app.toggleDone(action, date: item.date);
          case 'note':
            final note = await askText(
              context,
              title: 'A note for today',
              initial: item.log?.note ?? '',
              maxLength: 200,
            );
            if (note != null) {
              await app.addNote(action, note, date: item.date);
            }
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
            await app.setStatus(item.goal, GoalStatus.paused);
            if (context.mounted) {
              showMessage(context, 'Paused. Resume it from Goals.');
            }
        }
      },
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

  Future<void> _step(double delta) async {
    HapticFeedback.selectionClick();
    await ref
        .read(appProvider.notifier)
        .addAmount(widget.item.action, delta, date: widget.item.date);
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

  /// Time left, counting down while running; stops itself at the target.
  String _clock(DateTime? started) {
    final a = widget.item.action;
    var left = ((a.target - (widget.item.log?.value ?? 0)) * 60).round();
    if (started == null) {
      _ticker?.cancel();
      _ticker = null;
      _stopping = false;
    } else {
      _ticker ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
      left -= ref.read(clockProvider)().difference(started).inSeconds;
      if (left <= 0 && !_stopping) {
        _stopping = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => _timer());
      }
    }
    final s = left < 0 ? 0 : left;
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final a = item.action;
    final started = ref.watch(appProvider.select((d) => d.timers[a.id]));

    Widget round(String tooltip, IconData icon, VoidCallback onPressed) =>
        IconButton.filledTonal(
          tooltip: tooltip,
          iconSize: 26,
          style: IconButton.styleFrom(
            minimumSize: const Size.square(48),
            foregroundColor: context.colors.primary,
            backgroundColor: context.colors.primary.withValues(alpha: 0.14),
          ),
          onPressed: onPressed,
          icon: Icon(icon),
        );

    if (_addsAmount(item)) {
      return round('Add amount: ${a.title}', Icons.add, _add);
    }
    if (a.type == TrackingType.duration) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          round(
            started == null ? 'Start ${a.title}' : 'Stop ${a.title}',
            started == null ? Icons.play_arrow : Icons.stop,
            _timer,
          ),
          Text(_clock(started), style: context.texts.labelMedium),
        ],
      );
    }
    final done = round(
      item.goal.kind == GoalKind.project
          ? 'Complete task: ${a.title}'
          : 'Done: ${a.title}',
      Icons.check,
      _done,
    );
    if (a.type != TrackingType.targetNumber) return done;
    final value = item.log?.value ?? 0;
    // Counting up by ones only makes sense for small numbers.
    if (a.target > 20) {
      return round('Add amount: ${a.title}', Icons.add, _add);
    }
    return Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Gap.s,
      runSpacing: Gap.s,
      children: [
        CountStepper(
          label: '${formatAmount(value)} / ${formatAmount(a.target)}',
          name: a.title,
          onLess: value > 0 ? () => _step(-1) : null,
          onMore: () => _step(1),
        ),
        done,
      ],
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
            onChanged: (_) {
              HapticFeedback.selectionClick();
              ref
                  .read(appProvider.notifier)
                  .toggleSubTask(item.action, i, date: item.date);
            },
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
      padding: const EdgeInsets.fromLTRB(14, Gap.s, Gap.xs, Gap.s),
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
    );
  }
}
