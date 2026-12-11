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
import 'step_details.dart';
import 'step_note.dart';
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
    final c = context.colors;
    // This week's sessions as a strip, one piece for each.
    final week = item.goal.kind == GoalKind.routine
        ? data.planner.week(item.goal, action, weekStart(data.today))
        : null;
    final header = Row(
      children: [
        ExcludeSemantics(child: _Badge(icon)),
        const SizedBox(width: Gap.card),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(action.title, style: context.texts.titleSmall),
                  ),
                  // Says the card opens.
                  Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: c.textMuted,
                    semanticLabel: 'See details',
                  ),
                ],
              ),
              const SizedBox(height: 2),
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
                  style: context.texts.bodySmall?.copyWith(color: c.primary),
                ),
            ],
          ),
        ),
        if (!counter) ...[const SizedBox(width: Gap.s), controls],
        _menu(context),
      ],
    );

    return AppCard(
      onTap: () => showStepDetails(context, item),
      borderColor: c.border.withValues(alpha: 0.45),
      padding: const EdgeInsets.fromLTRB(Gap.card, Gap.card, 2, Gap.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          if (week != null && week.planned > 1 && week.planned <= 14) ...[
            const SizedBox(height: Gap.card),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: _WeekStrip(
                planned: week.planned,
                done: week.done,
                small: week.small,
              ),
            ),
          ],
          if (counter) ...[
            const SizedBox(height: Gap.card),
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
                        backgroundColor: c.border,
                      ),
                    ),
                    const SizedBox(width: Gap.s),
                    Icon(
                      open ? Icons.expand_less : Icons.expand_more,
                      color: c.textMuted,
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
      icon: Icon(Icons.more_vert, size: 20, color: context.colors.textMuted),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 48),
      onPressed: () async {
        final choice = await showActionSheet(
          context,
          title: action.title,
          actions: [
            const SheetAction(
              'details',
              Icons.bar_chart_outlined,
              'See details',
            ),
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
          case 'details':
            await showStepDetails(context, item);
          case 'done':
            final messenger = ScaffoldMessenger.of(context);
            final navigator = Navigator.of(context);
            await app.toggleDone(action, date: item.date);
            offerNote(messenger, navigator, app, action, item.date);
          case 'note':
            await editNote(
              context,
              app,
              action,
              item.date,
              initial: noteOf(item.log),
            );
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
    // Taken first: this card leaves the list once the step is done.
    final app = ref.read(appProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final item = widget.item;
    await app.toggleDone(item.action, date: item.date);
    offerNote(messenger, navigator, app, item.action, item.date);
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

    if (_addsAmount(item)) {
      final target = item.goal.targetAmount ?? 0;
      final total = ref.watch(
        appProvider.select((d) => d.planner.total(item.goal)),
      );
      return RingButton(
        tooltip: 'Add amount: ${a.title}',
        icon: Icons.add,
        onPressed: _add,
        progress: target > 0 ? total / target : 0,
      );
    }
    final value = item.log?.value ?? 0;
    if (a.type == TrackingType.duration) {
      final clock = _clock(started);
      final seconds =
          value * 60 +
          (started == null
              ? 0
              : ref.read(clockProvider)().difference(started).inSeconds);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RingButton(
            tooltip: started == null ? 'Start ${a.title}' : 'Stop ${a.title}',
            icon: started == null
                ? Icons.play_arrow_rounded
                : Icons.stop_rounded,
            onPressed: _timer,
            progress: a.target > 0 ? seconds / (a.target * 60) : 0,
          ),
          Text(clock, style: context.texts.labelSmall),
        ],
      );
    }
    final done = TickButton(
      tooltip: item.goal.kind == GoalKind.project
          ? 'Complete task: ${a.title}'
          : 'Done: ${a.title}',
      onPressed: _done,
    );
    if (a.type != TrackingType.targetNumber) return done;
    // Counting up by ones only makes sense for small numbers.
    if (a.target > 20) {
      return RingButton(
        tooltip: 'Add amount: ${a.title}',
        icon: Icons.add,
        onPressed: _add,
        progress: value / a.target,
      );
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

/// The step's picture, on a soft tinted tile.
class _Badge extends StatelessWidget {
  const _Badge(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            c.primary.withValues(alpha: 0.20),
            c.primary.withValues(alpha: 0.07),
          ],
        ),
      ),
      child: Icon(icon, size: 22, color: c.primary),
    );
  }
}

/// One piece for each session this week: full, small step, or still open.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.planned,
    required this.done,
    required this.small,
  });

  final int planned;
  final int done;
  final int small;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // The line above already says it in words.
    return ExcludeSemantics(
      child: Row(
        children: [
          for (var i = 0; i < planned; i++) ...[
            if (i > 0) const SizedBox(width: 3),
            Expanded(
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  color: c.primary.withValues(
                    alpha: i < done
                        ? 1
                        : i < done + small
                        ? 0.55
                        : 0.14,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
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
    // A skip already shows its reason in the line under the title.
    final note = item.skipped ? '' : noteOf(item.log);
    void write() => editNote(
      context,
      actions,
      item.action,
      item.date,
      initial: noteOf(item.log),
    );

    return InkWell(
      onTap: () => showStepDetails(context, item),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, Gap.s, Gap.xs, Gap.s),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: item.skipped || small
                        ? c.primary.withValues(alpha: 0.12)
                        : c.primary,
                  ),
                  child: Icon(
                    item.skipped ? Icons.remove_rounded : Icons.check_rounded,
                    size: 18,
                    color: item.skipped
                        ? c.textMuted
                        : small
                        ? c.primary
                        : c.onPrimary,
                    semanticLabel: item.skipped
                        ? 'Skipped'
                        : small
                        ? 'Small step done'
                        : 'Done',
                  ),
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
                if (!item.skipped)
                  IconButton(
                    tooltip: 'Note for ${item.action.title}',
                    icon: Icon(
                      note.isEmpty ? Icons.note_add_outlined : Icons.edit_note,
                      color: c.primary,
                    ),
                    onPressed: write,
                  ),
                IconButton(
                  tooltip: 'Undo ${item.action.title}',
                  icon: const Icon(Icons.undo),
                  onPressed: () => actions.clear(item.action, date: item.date),
                ),
              ],
            ),
            if (note.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(left: 40, top: Gap.xs, right: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: Gap.card,
                  vertical: Gap.s,
                ),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: c.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(Gap.control),
                ),
                child: Text(note, style: context.texts.bodyMedium),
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
