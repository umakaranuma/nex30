import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../domain/catalog.dart';
import '../../domain/review.dart';
import '../../domain/schedule.dart';
import '../../models/models.dart';
import '../../services/ai.dart';
import '../../state/app_controller.dart';
import '../goals/adjust_sheet.dart';
import '../goals/measure_sheet.dart';
import '../../core/widgets/options.dart';

/// Marks a week as reviewed, so it is not offered again.
String reviewKey(DateTime today) => 'review:${dateKey(reviewWeek(today))}';

/// The short weekly conversation: what happened, how it felt, and whether to
/// keep or adjust. Nothing changes until it is accepted.
class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key});

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  static const _feelings = {
    Felt.easy: 'Easy',
    Felt.fine: 'About right',
    Felt.difficult: 'Difficult',
  };

  int _step = 0;
  bool _busy = false;
  final _felt = <String, Felt>{};
  Advice? _advice;
  List<GoalAction> _advised = const [];

  List<Change> _changes(AppData data) {
    final start = reviewWeek(data.today);
    return [
      for (final g in data.activeGoals)
        ?reviewChange(data.planner, g, start, _felt[g.id]),
    ];
  }

  Future<void> _close() async {
    await ref
        .read(appProvider.notifier)
        .dismiss(reviewKey(ref.read(appProvider).today));
    if (mounted) context.pop();
  }

  Future<void> _accept(List<Change> changes) async {
    setState(() => _busy = true);
    final app = ref.read(appProvider.notifier);
    for (final c in changes.where((c) => c.hasChange)) {
      await app.adjust(c.action, perWeek: c.perWeek, minutes: c.minutes);
    }
    if (!mounted) return;
    showMessage(context, 'Next week is updated.');
    await _close();
  }

  /// AI help leaves out anything a general model should not plan.
  Future<void> _askAi(AppData data) async {
    final planner = data.planner;
    final start = reviewWeek(data.today);
    final facts = <ActionFacts>[];
    final actions = <GoalAction>[];
    for (final g in data.activeGoals) {
      if (g.resolution == 'drinking' || mentionsAlcohol(g.title)) continue;
      for (final a in planner.actionsOf(g)) {
        if (facts.length >= 12 || mentionsAlcohol(a.title)) continue;
        if (g.kind == GoalKind.project && planner.isFinished(a)) continue;
        final w = planner.week(g, a, start, until: data.today);
        facts.add(
          ActionFacts(
            goal: g.title,
            action: a.title,
            perWeek: a.timesPerWeek,
            minutes: a.minutes,
            done: w.done,
            small: w.small,
          ),
        );
        actions.add(a);
      }
    }
    if (facts.isEmpty) return;
    final hard = [
      for (final g in data.activeGoals)
        if (_felt[g.id] == Felt.difficult && !mentionsAlcohol(g.title)) g.title,
    ];
    setState(() => _busy = true);
    final advice = await runAi(
      context,
      () => ref
          .read(appProvider.notifier)
          .aiAdvice(
            AdviceMode.review,
            facts,
            note: hard.isEmpty ? null : 'Felt difficult: ${hard.join(', ')}',
          ),
      go: context.push,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _advice = advice;
      _advised = actions;
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appProvider);
    final changes = _changes(data);
    final title = switch (_step) {
      0 => "Here's what you managed this week",
      1 => 'What felt easy or difficult?',
      _ => "Keep or adjust next week's plan?",
    };

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _step--);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _step == 0
              ? const CloseButton()
              : IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => setState(() => _step--),
                ),
          title: const Text('Weekly review'),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: PageWidth(
                  child: ListView(
                    key: ValueKey(_step),
                    padding: const EdgeInsets.all(Gap.m),
                    children: [
                      Text(title, style: context.texts.titleLarge),
                      const SizedBox(height: Gap.m),
                      ...switch (_step) {
                        0 => _managed(data),
                        1 => _feel(data),
                        _ => _next(data, changes),
                      },
                    ],
                  ),
                ),
              ),
              PageWidth(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.m),
                  child: _buttons(changes),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buttons(List<Change> changes) {
    if (_step < 2) {
      return SizedBox(
        width: double.infinity,
        child: PrimaryButton(
          label: 'Continue',
          onPressed: () => setState(() => _step++),
        ),
      );
    }
    if (!changes.any((c) => c.hasChange)) {
      return SizedBox(
        width: double.infinity,
        child: PrimaryButton(label: 'Keep current plan', onPressed: _close),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrimaryButton(
          label: 'Accept changes',
          busy: _busy,
          onPressed: () => _accept(changes),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: Gap.s,
          children: [
            TextButton(
              onPressed: () async {
                await showAdjustSheet(
                  context,
                  changes.firstWhere((c) => c.hasChange).action,
                );
                if (mounted) await _close();
              },
              child: const Text('Edit'),
            ),
            TextButton(
              onPressed: _close,
              child: const Text('Keep current plan'),
            ),
          ],
        ),
      ],
    );
  }

  List<Widget> _managed(AppData data) {
    final planner = data.planner;
    final start = reviewWeek(data.today);
    return [
      for (final g in data.activeGoals)
        Padding(
          padding: const EdgeInsets.only(bottom: Gap.card),
          child: AppCard(
            padding: const EdgeInsets.all(Gap.m),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _goalName(g),
                  const SizedBox(height: Gap.s),
                  Text(followingPlan(planner, g, start)),
                  Text(
                    closerToResult(planner, g, data.measurementsOf(g.id)),
                    style: context.texts.bodySmall,
                  ),
                  if (measureAction(g) != null)
                    TextButton(
                      onPressed: () => logMeasurement(context, ref, g),
                      child: Text(measureAction(g)!),
                    ),
                ],
              ),
            ),
          ),
        ),
    ];
  }

  Widget _goalName(Goal g) => Row(
    children: [
      ExcludeSemantics(
        child: IconTile(goalIcon(g), color: goalTint(context, g), size: 32),
      ),
      const SizedBox(width: Gap.card),
      Expanded(child: Text(g.title, style: context.texts.titleSmall)),
    ],
  );

  List<Widget> _feel(AppData data) => [
    Text('Skip any you like.', style: context.texts.bodySmall),
    for (final g in data.activeGoals) ...[
      Padding(
        padding: const EdgeInsets.only(top: Gap.l, bottom: Gap.card),
        child: _goalName(g),
      ),
      Wrap(
        spacing: Gap.s,
        children: [
          for (final e in _feelings.entries)
            ChoiceChip(
              avatar: optionAvatar(e.value),
              showCheckmark: false,
              label: Text(e.value),
              selected: _felt[g.id] == e.key,
              onSelected: (on) =>
                  setState(() => on ? _felt[g.id] = e.key : _felt.remove(g.id)),
            ),
        ],
      ),
    ],
  ];

  List<Widget> _next(AppData data, List<Change> changes) {
    final advice = _advice;
    final advised =
        advice != null && advice.index >= 0 && advice.index < _advised.length
        ? _advised[advice.index]
        : null;
    return [
      if (changes.isEmpty)
        const Text('Your plan stays as it is.')
      else
        for (final c in changes) _row(c),
      const SizedBox(height: Gap.s),
      if (advice == null)
        TextButton.icon(
          onPressed: _busy ? null : () => _askAi(data),
          icon: const Icon(Icons.auto_awesome),
          label: Text(
            _busy
                ? 'Reviewing…'
                : 'Review my progress (${data.aiRequestsLeft} AI left)',
          ),
        )
      else
        AppCard(
          borderColor: context.colors.accent,
          padding: const EdgeInsets.all(Gap.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(advice.message),
              if (advice.hasChange && advised != null)
                TextButton(
                  onPressed: () async {
                    await ref
                        .read(appProvider.notifier)
                        .adjust(
                          data.action(advised.id) ?? advised,
                          perWeek: advice.perWeek,
                          minutes: advice.minutes,
                          smallTitle: advice.smallTitle,
                        );
                    if (!mounted) return;
                    setState(() => _advice = null);
                    showMessage(context, 'Plan updated.');
                  },
                  child: const Text('Use this'),
                ),
            ],
          ),
        ),
    ];
  }

  /// Current plan beside the suggested change.
  Widget _row(Change c) {
    final a = c.action;
    String plan(int? perWeek, int? minutes) {
      final days = perWeek == null
          ? a.weekdays
          : a.hasFixedDays
          ? thinDays(a.weekdays, perWeek)
          : const <int>[];
      final length = minutes ?? a.minutes;
      return [
        if (length != null) '$length min',
        scheduleLabel(days, perWeek ?? a.perWeek, monthly: a.monthly),
      ].join(' · ');
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.card),
      child: AppCard(
        borderColor: c.hasChange ? context.colors.accent : null,
        padding: const EdgeInsets.all(Gap.m),
        onTap: () => showAdjustSheet(context, a),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(a.title, style: context.texts.titleSmall),
              const SizedBox(height: Gap.xs),
              Text('Current plan', style: context.texts.bodySmall),
              Text(plan(null, null)),
              const SizedBox(height: Gap.xs),
              Text('Suggested', style: context.texts.bodySmall),
              Text(
                c.hasChange
                    ? plan(c.perWeek, c.minutes)
                    : 'Keep the current schedule',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
