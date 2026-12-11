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
import 'praise_screen.dart';
import 'step_details.dart';
import 'step_note.dart';
import 'today_controls.dart';
import 'today_sheets.dart';

/// Whether this action is how a target goal's total grows.
bool _addsAmount(DayItem item) =>
    item.goal.kind == GoalKind.target &&
    item.action.type == TrackingType.targetNumber;

/// "10 min · 2 of 7 this week", "LKR 8,000 of 50,000", "Task 2 of 5".
String _meta(AppData data, DayItem item) {
  final p = data.planner;
  final goal = item.goal;
  final log = item.log;
  return [
    if (item.action.minutes != null) '${item.action.minutes} min',
    switch (goal.kind) {
      GoalKind.target => goalFact(p, goal),
      GoalKind.project =>
        '${p.finishedTasks(goal)} of '
            '${plural(p.actionsOf(goal).length, 'task')} completed',
      GoalKind.routine => () {
        final w = p.week(goal, item.action, weekStart(data.today));
        return '${w.done} of ${w.planned} this week';
      }(),
    },
    if (log != null && log.hasEffort && !_addsAmount(item))
      logSummary(item.action, log, goal.kind),
  ].join(' · ');
}

IconData _icon(DayItem item) => actionArt(
  item.action.title,
  item.goal.resolution,
  item.goal.title,
  item.goal.area,
).$1;

/// Everything else that can be done with a step.
Future<void> showStepMenu(
  BuildContext context,
  WidgetRef ref,
  DayItem item,
) async {
  final action = item.action;
  final choice = await showActionSheet(
    context,
    title: action.title,
    actions: [
      const SheetAction('details', Icons.bar_chart_outlined, 'See details'),
      if (action.type == TrackingType.duration)
        const SheetAction('done', Icons.check_circle_outline, 'Mark done'),
      if (!_addsAmount(item))
        const SheetAction('smaller', Icons.compress, 'Make it smaller'),
      const SheetAction('note', Icons.sticky_note_2_outlined, 'Add a note'),
      if (!(item.log?.hasEffort ?? false))
        const SheetAction('move', Icons.event_repeat, 'Move'),
      const SheetAction('skip', Icons.skip_next_outlined, 'Skip today'),
      const SheetAction('easier', Icons.spa_outlined, 'Make this easier'),
    ],
  );
  if (choice == null || !context.mounted) return;
  final app = ref.read(appProvider.notifier);
  switch (choice) {
    case 'details':
      await showStepDetails(context, item);
    case 'done':
      await runStep(
        context,
        item,
        () => app.toggleDone(action, date: item.date),
      );
    case 'note':
      await editNote(
        context,
        app,
        action,
        item.date,
        initial: noteOf(item.log),
      );
    case 'smaller':
      await runStep(context, item, () => showSmallerStep(context, item));
    case 'move':
      await showMoveSheet(context, ref, item);
    case 'skip':
      await showSkipSheet(context, ref, item);
    case 'easier':
      await showAdjustSheet(context, action);
  }
}

class _MoreButton extends ConsumerWidget {
  const _MoreButton(this.item);

  final DayItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
    tooltip: 'More for ${item.action.title}',
    icon: Icon(Icons.more_horiz, color: context.colors.textMuted),
    onPressed: () => showStepMenu(context, ref, item),
  );
}

/// The one thing to do now, large, with a button that says what it does.
class NextStepCard extends ConsumerWidget {
  const NextStepCard({super.key, required this.item});

  final DayItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appProvider);
    final c = context.colors;
    final action = item.action;
    final time = action.reminderTime;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Gap.radius),
        border: Border.all(color: c.primary.withValues(alpha: 0.4)),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            // Opaque at both ends, or the middle turns grey.
            Color.alphaBlend(c.primary.withValues(alpha: 0.12), c.card),
            c.card,
          ],
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(Gap.radius),
          onTap: () => showStepDetails(context, item),
          child: Padding(
            padding: const EdgeInsets.all(Gap.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExcludeSemantics(
                      child: IconTile(_icon(item), color: c.primary, size: 48),
                    ),
                    const SizedBox(width: Gap.card),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            time == null ? 'Your next step' : 'Next, at $time',
                            style: context.texts.labelLarge?.copyWith(
                              color: c.primary,
                            ),
                          ),
                          Text(action.title, style: context.texts.titleLarge),
                          const SizedBox(height: 2),
                          Text(
                            _meta(data, item),
                            style: context.texts.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    _MoreButton(item),
                  ],
                ),
                if (action.type == TrackingType.subTasks)
                  _Checklist(item: item),
                const SizedBox(height: Gap.m),
                StepControls(item: item, big: true),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A later step: a small row with its own tick.
class StepRow extends ConsumerWidget {
  const StepRow({super.key, required this.item});

  final DayItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final action = item.action;
    // A small counter needs a line of its own.
    final counter =
        action.type == TrackingType.targetNumber &&
        !_addsAmount(item) &&
        action.target <= 20;
    final controls = StepControls(item: item);
    return AppCard(
      onTap: () => showStepDetails(context, item),
      borderColor: c.border.withValues(alpha: 0.45),
      padding: const EdgeInsets.fromLTRB(Gap.card, Gap.s, 2, Gap.s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ExcludeSemantics(
                child: IconTile(_icon(item), color: c.primary, size: 36),
              ),
              const SizedBox(width: Gap.card),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(action.title, style: context.texts.titleSmall),
                    if (action.reminderTime != null)
                      Text(
                        'at ${action.reminderTime}',
                        style: context.texts.bodySmall,
                      ),
                  ],
                ),
              ),
              if (!counter) ...[const SizedBox(width: Gap.s), controls],
              _MoreButton(item),
            ],
          ),
          if (counter)
            Padding(
              padding: const EdgeInsets.only(top: Gap.s, right: Gap.s),
              child: Align(alignment: Alignment.centerRight, child: controls),
            ),
        ],
      ),
    );
  }
}

class StepControls extends ConsumerStatefulWidget {
  const StepControls({super.key, required this.item, this.big = false});

  final DayItem item;

  /// A full-width button with words, for the next step on Today.
  final bool big;

  @override
  ConsumerState<StepControls> createState() => _StepControlsState();
}

class _StepControlsState extends ConsumerState<StepControls> {
  Timer? _ticker;
  bool _stopping = false;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _done() async {
    HapticFeedback.mediumImpact();
    final app = ref.read(appProvider.notifier);
    final item = widget.item;
    await runStep(
      context,
      item,
      () => app.toggleDone(item.action, date: item.date),
    );
  }

  Future<void> _timer() async {
    HapticFeedback.selectionClick();
    final app = ref.read(appProvider.notifier);
    await runStep(
      context,
      widget.item,
      () => app.toggleTimer(widget.item.action),
    );
  }

  Future<void> _step(double delta) async {
    HapticFeedback.selectionClick();
    final app = ref.read(appProvider.notifier);
    final item = widget.item;
    await runStep(
      context,
      item,
      () => app.addAmount(item.action, delta, date: item.date),
    );
  }

  Future<void> _add() async {
    final a = widget.item.action;
    final unit = _addsAmount(widget.item) ? widget.item.goal.unit : a.unit;
    final amount = await askAmount(context, title: 'Add amount', unit: unit);
    if (amount == null || !mounted) return;
    final app = ref.read(appProvider.notifier);
    final item = widget.item;
    await runStep(
      context,
      item,
      () => app.addAmount(a, amount, date: item.date),
    );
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
    final big = widget.big;
    final doneLabel = item.goal.kind == GoalKind.project
        ? 'Complete task: ${a.title}'
        : 'Done: ${a.title}';

    Widget button(
      String tooltip,
      IconData icon,
      String label,
      VoidCallback f,
    ) => Tooltip(
      message: tooltip,
      child: FilledButton.icon(
        onPressed: f,
        icon: Icon(icon),
        label: Text(label),
      ),
    );

    if (big &&
        (_addsAmount(item) ||
            (a.type == TrackingType.targetNumber && a.target > 20))) {
      return button('Add amount: ${a.title}', Icons.add, 'Add amount', _add);
    }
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
      if (big) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            button(
              started == null ? 'Start ${a.title}' : 'Stop ${a.title}',
              started == null ? Icons.play_arrow_rounded : Icons.stop_rounded,
              started == null ? 'Start timer · $clock' : 'Stop · $clock',
              _timer,
            ),
            Tooltip(
              message: doneLabel,
              child: TextButton(
                onPressed: _done,
                child: const Text('I did it, no timer'),
              ),
            ),
          ],
        );
      }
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
    final done = big
        ? button(doneLabel, Icons.check_rounded, 'I did it', _done)
        : TickButton(tooltip: doneLabel, onPressed: _done);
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
    if (big) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: CountStepper(
              label: '${formatAmount(value)} / ${formatAmount(a.target)}',
              name: a.title,
              onLess: value > 0 ? () => _step(-1) : null,
              onMore: () => _step(1),
            ),
          ),
          const SizedBox(height: Gap.s),
          done,
        ],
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
