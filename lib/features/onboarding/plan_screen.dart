import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/option_icons.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../domain/catalog.dart';
import '../../domain/plan_draft.dart';
import '../../domain/sprint.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../vision/covers.dart';
import 'setup_screen.dart';

const _sessions = [10, 20, 30, 60];

/// What one resolution would start with, and what they changed about it.
class _Entry {
  _Entry(this.request, this.on) : answers = {...request.answers};

  final SetupRequest request;
  bool on;
  final Answers answers;
  int? session;

  /// Set after fine-tuning; changing a quick choice drops it.
  GoalPlan? tuned;

  Resolution get resolution => request.resolution;
}

/// Every chosen resolution with a ready-made plan on one screen, so starting
/// takes one tap and changing anything is optional.
class PlanScreen extends ConsumerStatefulWidget {
  const PlanScreen({super.key, required this.requests});

  final List<SetupRequest> requests;

  @override
  ConsumerState<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends ConsumerState<PlanScreen> {
  late final List<_Entry> _entries;
  final _fields = <_Entry, TextEditingController>{};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final data = ref.read(appProvider);
    // Someone already stretched starts with one.
    var places = _room(data);
    if (data.about.overloaded && widget.requests.length > 1 && places > 1) {
      places = 1;
    }
    _entries = [
      for (var i = 0; i < widget.requests.length; i++)
        _Entry(widget.requests[i], i < places),
    ];
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  int _room(AppData data) {
    if (data.isPro) return 999;
    final room = AppConfig.freeActiveGoals - data.activeGoals.length;
    return room < 0 ? 0 : room;
  }

  GoalPlan _plan(_Entry e) {
    final data = ref.read(appProvider);
    return e.tuned ??
        draftPlan(
          e.resolution,
          data.about,
          data.today,
          answers: e.answers,
          session: e.session,
        );
  }

  void _toggle(_Entry e, bool on) {
    final others = _entries.where((x) => x.on && x != e).length;
    if (on && others >= _room(ref.read(appProvider))) {
      showMessage(
        context,
        'The free plan runs ${numberWord(AppConfig.freeActiveGoals)} at a '
        'time. The rest are saved for later.',
      );
      return;
    }
    setState(() => e.on = on);
  }

  Future<void> _tune(_Entry e) async {
    final plan = await context.push<GoalPlan>(
      '/setup',
      extra: SetupRequest(
        e.resolution,
        goalId: e.request.goalId,
        answers: e.answers,
      ),
    );
    if (plan != null && mounted) setState(() => e.tuned = plan);
  }

  Future<void> _start() async {
    setState(() => _busy = true);
    final app = ref.read(appProvider.notifier);
    final plans = {for (final e in _entries) e: _plan(e)};
    if (_entries.any(
      (e) => e.on && plans[e]!.actions.any((a) => a.reminderTime != null),
    )) {
      await ref.read(notificationProvider).requestPermission();
    }
    for (final e in _entries) {
      if (e.on) {
        final goal = await app.createGoal(
          plans[e]!,
          replaceId: e.request.goalId,
        );
        if (goal != null && !widget.requests.first.fromOnboarding) {
          await app.setFocus(goal.id);
        }
        if (goal == null) {
          if (!mounted) return;
          setState(() => _busy = false);
          context.push('/paywall');
          return;
        }
      } else if (e.request.goalId == null) {
        await app.saveForLater([savedForLater(e.resolution)]);
      }
    }
    await app.finishOnboarding();
    // Straight to their day: an account is only asked for when needed.
    if (mounted) context.go('/today');
  }

  Future<void> _discard() async {
    final discard = await confirm(
      context,
      title: 'Discard this plan?',
      message: 'Your choices on this screen will not be saved.',
      action: 'Discard plan',
      cancelLabel: 'Keep editing',
    );
    if (discard && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final count = _entries.where((e) => e.on).length;
    final onboarding = widget.requests.first.fromOnboarding;
    return Scaffold(
      appBar: AppBar(
        actions: [
          if (onboarding)
            Padding(
              padding: const EdgeInsets.only(right: Gap.m),
              child: Text('Step 4 of 4', style: context.texts.bodySmall),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageWidth(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.m),
                  children: [
                    Text(
                      'Your $sprintLength-day plan',
                      style: context.texts.headlineSmall,
                    ),
                    const SizedBox(height: Gap.xs),
                    Text(
                      'It is ready as it is. Change anything you like.',
                      style: context.texts.bodySmall,
                    ),
                    const SizedBox(height: Gap.m),
                    for (final e in _entries)
                      Padding(
                        key: ObjectKey(e),
                        padding: const EdgeInsets.only(bottom: Gap.card),
                        child: _card(e),
                      ),
                  ],
                ),
              ),
            ),
            PageWidth(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.m, Gap.m),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PrimaryButton(
                      label: count == 0
                          ? 'Save for later'
                          : 'Start my $sprintLength days',
                      busy: _busy,
                      onPressed: _start,
                    ),
                    TextButton(
                      onPressed: _busy ? null : _discard,
                      child: const Text('Discard'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(_Entry e) {
    final c = context.colors;
    final r = e.resolution;
    final plan = _plan(e);
    final cover = resolutionCover(r.id, r.title, r.area);
    final question = quickQuestion(r);
    final notice = r
        .offer(
          e.answers,
          ref.read(appProvider).about,
          ref.read(appProvider).today,
        )
        .notice;
    final timed = plan.actions
        .where((a) => a.type == TrackingType.duration)
        .firstOrNull;

    return AppCard(
      padding: EdgeInsets.zero,
      borderColor: e.on ? c.primary : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(Gap.card),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox.square(dimension: 60, child: CoverArt(cover)),
                ),
                const SizedBox(width: Gap.card),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.on ? plan.title : r.title,
                        style: context.texts.titleMedium,
                      ),
                      Text(
                        e.on ? plan.outcome : 'Saved for later',
                        style: context.texts.bodySmall,
                      ),
                    ],
                  ),
                ),
                Switch(value: e.on, onChanged: (on) => _toggle(e, on)),
              ],
            ),
          ),
          if (e.on)
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.card, 0, Gap.card, Gap.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (notice != null) ...[
                    Text(
                      notice,
                      style: context.texts.bodySmall?.copyWith(
                        color: c.warning,
                      ),
                    ),
                    const SizedBox(height: Gap.s),
                  ],
                  if (question != null) ..._question(e, question),
                  const SizedBox(height: Gap.xs),
                  Text('Your daily steps', style: context.texts.labelLarge),
                  const SizedBox(height: Gap.xs),
                  if (plan.actions.isEmpty)
                    Text(
                      'Add a step with Fine-tune.',
                      style: context.texts.bodySmall,
                    ),
                  for (final a in plan.actions) _step(a, r),
                  if (timed != null) ...[
                    const SizedBox(height: Gap.s),
                    Text('Time each session', style: context.texts.labelLarge),
                    const SizedBox(height: Gap.s),
                    _chips(
                      [for (final m in _sessions) '$m min'],
                      (o) => o == '${timed.minutes} min',
                      (o) => setState(() {
                        e.tuned = null;
                        e.session = int.parse(o.split(' ').first);
                      }),
                    ),
                  ],
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => _tune(e),
                      icon: const Icon(Icons.tune),
                      label: const Text('Fine-tune'),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _question(_Entry e, Question q) {
    void answer(String value) => setState(() {
      e.tuned = null;
      value.isEmpty ? e.answers.remove(q.id) : e.answers[q.id] = value;
    });
    return [
      Text(q.text, style: context.texts.labelLarge),
      const SizedBox(height: Gap.s),
      if (q.kind == Ask.number)
        Padding(
          padding: const EdgeInsets.only(bottom: Gap.s),
          child: TextField(
            key: ValueKey('quick-${q.id}'),
            controller: _fields.putIfAbsent(
              e,
              () => TextEditingController(text: e.answers[q.id]),
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (v) => answer(v.trim()),
            decoration: InputDecoration(hintText: q.hint),
          ),
        )
      else
        _chips(
          q.options,
          (o) => e.answers[q.id] == o,
          (o) => answer(e.answers[q.id] == o ? '' : o),
        ),
    ];
  }

  Widget _chips(
    List<String> options,
    bool Function(String) selected,
    ValueChanged<String> onTap,
  ) => Wrap(
    spacing: Gap.s,
    children: [
      for (final o in options)
        ChoiceChip(
          avatar: Icon(
            optionArt(o).$1,
            size: 18,
            color: context.colors.primary,
          ),
          showCheckmark: false,
          label: Text(o),
          selected: selected(o),
          onSelected: (_) => onTap(o),
        ),
    ],
  );

  Widget _step(ActionDraft a, Resolution r) {
    final (icon, _) = actionArt(a.title, r.id, r.title, r.area);
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.s),
      child: Row(
        children: [
          ExcludeSemantics(
            child: IconTile(icon, color: context.colors.primary, size: 36),
          ),
          const SizedBox(width: Gap.card),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.title, style: context.texts.bodyMedium),
                Text(
                  [
                    if (a.minutes != null) '${a.minutes} min',
                    scheduleLabel(a.weekdays, a.perWeek, monthly: a.monthly),
                    if (a.reminderTime != null) 'reminder ${a.reminderTime}',
                  ].join(' · '),
                  style: context.texts.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
