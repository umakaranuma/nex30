import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../domain/catalog.dart';
import '../../models/models.dart';
import '../../services/ai.dart';
import '../../services/goal_builder.dart';
import '../../state/app_controller.dart';
import '../goals/action_editor.dart';

/// One resolution waiting for its plan. [goalId] is set when it was saved for
/// later earlier.
class SetupRequest {
  const SetupRequest(
    this.resolution, {
    this.goalId,
    this.fromOnboarding = false,
    this.minutes,
  });

  final Resolution resolution;
  final String? goalId;
  final bool fromOnboarding;

  /// Daily time chosen for this one, if they said.
  final int? minutes;
}

/// A resolution kept for another time, without a plan.
GoalPlan savedForLater(Resolution r) => GoalPlan(
  title: r.title,
  kind: r.id.isEmpty ? guessKind(r.title) : GoalKind.routine,
  area: r.area,
  actions: const [],
  resolution: r.id,
);

/// An action in the plan being put together.
class _Choice {
  _Choice(
    this.draft, {
    this.on = true,
    this.choose = Choose.nothing,
    this.replacements = const [],
  });

  ActionDraft draft;
  bool on;
  final Choose choose;
  final List<String> replacements;
}

/// For each resolution: its own few questions, then a plan the person puts
/// together from suggestions. Nothing is saved until "Start this plan".
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key, required this.requests});

  final List<SetupRequest> requests;

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  int _index = 0;
  bool _planning = false;
  bool _busy = false;

  final _answers = <String, Set<String>>{};
  final _fields = <String, TextEditingController>{};

  PlanOffer? _offer;
  String _outcome = '';
  FirstStep? _step;
  var _stepActions = <_Choice>[];
  var _choices = <_Choice>[];

  SetupRequest get _request => widget.requests[_index];
  Resolution get _resolution => _request.resolution;

  @override
  void initState() {
    super.initState();
    _seedCustomAnswers();
    // Nothing to ask: go straight to the plan.
    if (_resolution.questions.isEmpty) _buildPlan();
  }

  void _seedCustomAnswers() {
    if (_resolution.id.isNotEmpty) return;
    _answers['mode'] = {guessKind(_resolution.title).label};
    if (_resolution.area != LifeArea.other) {
      _answers['area'] = {_resolution.area.label};
    }
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _field(String id) =>
      _fields.putIfAbsent(id, TextEditingController.new);

  GoalKind get _customKind =>
      GoalKind.values
          .where((kind) => kind.label == _answers['mode']?.firstOrNull)
          .firstOrNull ??
      guessKind(_resolution.title);

  bool _showQuestion(Question q) {
    if (_resolution.id.isNotEmpty) return true;
    if (q.id == 'amount' || q.id == 'unit') {
      return _customKind == GoalKind.target;
    }
    if (q.id == 'first_action') return _customKind != GoalKind.target;
    if (q.id == 'days') return _customKind != GoalKind.project;
    return true;
  }

  Answers get _replies => {
    for (final q in _resolution.questions.where(_showQuestion))
      if (q.kind == Ask.text || q.kind == Ask.number) ...{
        if (_field(q.id).text.trim().isNotEmpty) q.id: _field(q.id).text.trim(),
      } else if (_answers[q.id]?.isNotEmpty ?? false)
        q.id: _answers[q.id]!.join(', '),
  };

  void _buildPlan() {
    final data = ref.read(appProvider);
    final offer = _resolution.offer(_replies, data.about, data.today);
    _offer = offer;
    _outcome = offer.outcome;
    _choices = [
      for (final s in offer.suggested)
        _Choice(
          _fit(s.action, data.about),
          on: s.on,
          choose: s.choose,
          replacements: s.replacements,
        ),
    ];
    _selectStep(offer.firstSteps.firstOrNull);
    _planning = true;
  }

  void _selectStep(FirstStep? step) {
    _step = step;
    final about = ref.read(appProvider).about;
    _stepActions = [
      for (final a in step?.actions ?? const <ActionDraft>[])
        _Choice(_fit(a, about)),
    ];
  }

  /// A suggestion shaped by what they told us about their time and what gets
  /// in the way. Everything stays editable.
  ActionDraft _fit(ActionDraft draft, AboutMe about) {
    var limit = _request.minutes ?? about.minutes;
    if (about.busy) limit = math.min(limit ?? 15, 15);
    var next = draft;
    final minutes = next.minutes;
    if (limit != null && minutes != null && minutes > limit) {
      next = next.copyWith(minutes: limit);
    }
    if (about.lowEnergy) {
      // The smallest version, for a day with nothing left.
      next = next.copyWith(
        smallTitle: next.smallTitle ?? 'Do two minutes of it',
        smallMinutes: math.min(next.smallMinutes ?? 2, 2),
      );
    }
    if (about.forgets && next.reminderTime == null) {
      next = next.copyWith(reminderTime: '08:00');
    }
    return next;
  }

  // -------------------------------------------------------- quick setup ----

  void _forChosen(ActionDraft Function(ActionDraft) change) => setState(() {
    for (final c in _chosen) {
      c.draft = change(c.draft);
    }
  });

  void _setDays(List<int> days, int perWeek) =>
      _forChosen((d) => d.copyWith(weekdays: days, perWeek: perWeek));

  Future<void> _pickDays() async {
    final days = {..._chosen.first.draft.weekdays};
    await showAppSheet<void>(
      context,
      (sheet) => StatefulBuilder(
        builder: (sheet, redraw) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Which days?', style: sheet.texts.titleLarge),
            const SizedBox(height: Gap.s),
            Wrap(
              spacing: Gap.s,
              runSpacing: 0,
              children: [
                for (var d = 1; d <= 7; d++)
                  FilterChip(
                    label: Text(weekdayNames[d - 1]),
                    selected: days.contains(d),
                    onSelected: (on) =>
                        redraw(() => on ? days.add(d) : days.remove(d)),
                  ),
              ],
            ),
            const SizedBox(height: Gap.m),
            PrimaryButton(label: 'Done', onPressed: () => Navigator.pop(sheet)),
          ],
        ),
      ),
    );
    if (days.isNotEmpty && mounted) {
      _setDays(days.toList()..sort(), days.length);
    }
  }

  Future<void> _pickTimesAWeek() async {
    final n = await showAppSheet<int>(
      context,
      (sheet) => Wrap(
        spacing: Gap.s,
        runSpacing: 0,
        children: [
          for (var i = 1; i <= 6; i++)
            ActionChip(
              label: Text('$i a week'),
              onPressed: () => Navigator.pop(sheet, i),
            ),
        ],
      ),
    );
    if (n != null && mounted) _setDays(const [], n);
  }

  void _remind(String? time) => _forChosen(
    (d) => time == null
        ? d.copyWith(clearReminder: true)
        : d.copyWith(reminderTime: time),
  );

  Future<void> _remindCustom() async {
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
    );
    if (time != null && mounted) _remind(clockText(time));
  }

  /// Changes how the main action is checked off.
  Future<void> _measure(TrackingType type) async {
    final choice = _chosen.first;
    final d = choice.draft;
    var target = 1.0;
    var steps = const <String>[];
    var minutes = d.minutes;
    switch (type) {
      case TrackingType.yesNo:
        break;
      case TrackingType.duration:
        minutes ??= _request.minutes ?? 10;
        target = minutes.toDouble();
      case TrackingType.targetNumber:
        final n = await askAmount(context, title: 'Daily number', unit: '');
        if (n == null || n <= 0) return;
        target = n;
      case TrackingType.subTasks:
        final text = await askText(
          context,
          title: 'Steps, separated by commas',
          initial: d.subTasks.join(', '),
          maxLength: 200,
        );
        steps = [
          for (final s in (text ?? '').split(','))
            if (s.trim().isNotEmpty) s.trim(),
        ];
        if (steps.isEmpty) return;
    }
    if (!mounted) return;
    setState(
      () => choice.draft = ActionDraft(
        title: d.title,
        type: type,
        target: target,
        unit: type == TrackingType.duration ? 'min' : '',
        subTasks: steps,
        minutes: minutes,
        smallTitle: d.smallTitle,
        smallMinutes: d.smallMinutes,
        weekdays: d.weekdays,
        perWeek: d.perWeek,
        reminderTime: d.reminderTime,
        monthly: d.monthly,
      ),
    );
  }

  List<Widget> _quickSetup() {
    final first = _chosen.first.draft;
    Widget group(String title, List<Widget> chips) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(title),
        Wrap(spacing: Gap.s, runSpacing: 0, children: chips),
      ],
    );
    Widget choice(String label, bool selected, VoidCallback onTap) =>
        ChoiceChip(
          label: Text(label),
          selected: selected,
          onSelected: (_) => onTap(),
        );
    final days = first.weekdays.join(',');
    return [
      group('How will you measure it?', [
        for (final (type, label) in const [
          (TrackingType.yesNo, 'Done or not'),
          (TrackingType.targetNumber, 'A number'),
          (TrackingType.duration, 'A timer'),
          (TrackingType.subTasks, 'Steps'),
        ])
          choice(label, first.type == type, () => _measure(type)),
      ]),
      group('Which days?', [
        choice(
          'Every day',
          days.isEmpty && first.perWeek >= 7,
          () => _setDays(const [], 7),
        ),
        choice(
          'Weekdays',
          days == '1,2,3,4,5',
          () => _setDays(const [1, 2, 3, 4, 5], 5),
        ),
        ActionChip(label: const Text('Pick days'), onPressed: _pickDays),
        ActionChip(
          label: const Text('Times a week'),
          onPressed: _pickTimesAWeek,
        ),
      ]),
      group('When should we remind you?', [
        for (final (label, time) in const [
          ('Morning 8:00', '08:00'),
          ('Afternoon 1:00', '13:00'),
          ('Evening 8:30', '20:30'),
        ])
          choice(label, first.reminderTime == time, () => _remind(time)),
        ActionChip(label: const Text('Custom'), onPressed: _remindCustom),
        choice('No reminder', first.reminderTime == null, () => _remind(null)),
      ]),
    ];
  }

  /// Everything that would be saved, without the same title twice.
  List<_Choice> get _chosen {
    final seen = <String>{};
    return [
      for (final c in [..._stepActions, ..._choices])
        if (c.on && seen.add(c.draft.title.toLowerCase())) c,
    ];
  }

  Future<void> _advance() async {
    if (_index + 1 >= widget.requests.length) {
      // Straight to their day: an account is only asked for when needed.
      await ref.read(appProvider.notifier).finishOnboarding();
      if (mounted) context.go('/today');
      return;
    }
    for (final c in _fields.values) {
      c.dispose();
    }
    _fields.clear();
    _answers.clear();
    setState(() {
      _index++;
      _planning = false;
      _seedCustomAnswers();
      if (_resolution.questions.isEmpty) _buildPlan();
    });
  }

  Future<void> _notNow() async {
    if (_request.goalId == null) {
      await ref.read(appProvider.notifier).saveForLater([
        savedForLater(_resolution),
      ]);
    }
    if (mounted) await _advance();
  }

  Future<void> _start() async {
    setState(() => _busy = true);
    final actions = [for (final c in _chosen) c.draft];
    if (actions.any((a) => a.reminderTime != null)) {
      await ref.read(notificationProvider).requestPermission();
    }
    final plan = resolutionPlan(
      _resolution,
      _offer!,
      _replies,
      actions,
    ).copyWith(outcome: _outcome);
    final goal = await ref
        .read(appProvider.notifier)
        .createGoal(plan, replaceId: _request.goalId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (goal == null) {
      context.push('/paywall');
    } else {
      await _advance();
    }
  }

  // ------------------------------------------------------------- changes ----

  Future<void> _edit(_Choice c) async {
    final draft = await showActionEditor(
      context,
      kind: _offer!.kind,
      initial: c.draft,
      unit: _offer!.unit,
    );
    if (draft != null && mounted) setState(() => c.draft = draft);
  }

  Future<void> _addOwn() async {
    final draft = await showActionEditor(
      context,
      kind: _offer!.kind,
      unit: _offer!.unit,
    );
    if (draft != null && mounted) {
      setState(() => _choices.add(_Choice(draft)));
    }
  }

  Future<void> _editOutcome() async {
    final text = await askText(
      context,
      title: 'My outcome',
      initial: _outcome,
      maxLength: 200,
    );
    if (text != null && mounted) setState(() => _outcome = text);
  }

  Future<void> _pickTime(_Choice c) async {
    final parts = (c.draft.reminderTime ?? '21:00').split(':');
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.parse(parts[0]),
        minute: int.parse(parts[1]),
      ),
    );
    if (time == null || !mounted) return;
    final text =
        '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
    setState(() => c.draft = c.draft.copyWith(reminderTime: text));
  }

  Future<void> _pickDay(_Choice c) async {
    final day = await showAppSheet<int>(
      context,
      (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Which day?', style: sheet.texts.titleLarge),
          const SizedBox(height: Gap.s),
          Wrap(
            spacing: Gap.s,
            runSpacing: 0,
            children: [
              for (var d = 1; d <= 7; d++)
                ChoiceChip(
                  label: Text(weekdayNames[d - 1]),
                  selected: c.draft.weekdays.contains(d),
                  onSelected: (_) => Navigator.pop(sheet, d),
                ),
            ],
          ),
        ],
      ),
    );
    if (day == null || !mounted) return;
    setState(() => c.draft = c.draft.copyWith(weekdays: [day], perWeek: 1));
  }

  // ------------------------------------------------------------------ AI ----

  Future<void> _suggestSteps({String? clarification}) async {
    final data = ref.read(appProvider);
    final offer = _offer!;
    final about = data.about;
    final answers = GoalAnswers(
      goal: '${offer.title ?? _resolution.title}. $_outcome',
      kind: offer.kind,
      minutes: about.minutes ?? 10,
      targetAmount: offer.targetAmount,
      unit: offer.unit,
      clarification: clarification,
      about: [
        if (about.minutes != null) '${about.minutes} minutes a day',
        if (about.difficulties.isNotEmpty)
          'Gets in the way: ${about.difficulties.join(', ')}',
      ].join('. '),
    );
    setState(() => _busy = true);
    final result = await runAi(
      context,
      () => ref.read(appProvider.notifier).aiPlan(answers),
      go: context.push,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (result == null) return;
    if (result.question != null) {
      final reply = await _ask(result);
      if (reply != null && mounted) await _suggestSteps(clarification: reply);
      return;
    }
    final known = {
      for (final c in [..._stepActions, ..._choices])
        c.draft.title.toLowerCase(),
    };
    final fresh = [
      for (final a in result.plan!.actions)
        if (known.add(a.title.toLowerCase())) _Choice(a, on: false),
    ];
    setState(() => _choices.addAll(fresh));
    showMessage(
      context,
      fresh.isEmpty
          ? 'Nothing new to add. Your plan covers it.'
          : '${plural(fresh.length, 'suggestion')} added. Tick what fits.',
    );
  }

  Future<String?> _ask(AiPlan result) => showAppSheet<String>(
    context,
    (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(result.question!, style: sheet.texts.titleMedium),
        const SizedBox(height: Gap.s),
        for (final o in result.options)
          ListTile(title: Text(o), onTap: () => Navigator.pop(sheet, o)),
      ],
    ),
  );

  // --------------------------------------------------------------- views ----

  @override
  Widget build(BuildContext context) {
    final canGoBack = _planning && _resolution.questions.isNotEmpty;
    return PopScope(
      canPop: !canGoBack,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _planning = false);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: canGoBack
              ? IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => setState(() => _planning = false),
                )
              : context.canPop()
              ? const BackButton()
              : null,
          title: Text(
            widget.requests.length > 1
                ? '${_index + 1} of ${widget.requests.length}'
                : _planning
                ? 'Your plan'
                : 'A few questions',
          ),
          actions: [
            TextButton(onPressed: _notNow, child: const Text('Not now')),
            const SizedBox(width: Gap.s),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: PageWidth(
                  child: ListView(
                    key: ValueKey('$_index-$_planning'),
                    padding: const EdgeInsets.all(Gap.m),
                    children: _planning ? _plan() : _questions(),
                  ),
                ),
              ),
              PageWidth(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Gap.m,
                    Gap.s,
                    Gap.m,
                    Gap.m,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: PrimaryButton(
                      label: _planning ? 'Start this plan' : 'See my options',
                      busy: _busy,
                      onPressed: !_planning
                          ? () {
                              FocusScope.of(context).unfocus();
                              setState(_buildPlan);
                            }
                          : _chosen.isEmpty
                          ? null
                          : _start,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _heading() => [
    Padding(
      padding: const EdgeInsets.only(bottom: Gap.card),
      child: Row(
        children: [
          ExcludeSemantics(
            child: IconTile(
              areaIcon(_resolution.area),
              color: areaColor(context.colors, _resolution.area),
              size: 52,
            ),
          ),
          const SizedBox(width: Gap.card),
          Expanded(
            child: Text(
              _offer?.title ?? _resolution.title,
              style: context.texts.headlineSmall,
            ),
          ),
        ],
      ),
    ),
  ];

  List<Widget> _questions() => [
    ..._heading(),
    Text(
      'Answer what you like. All of it is optional.',
      style: context.texts.bodySmall,
    ),
    for (final q in _resolution.questions)
      if (_showQuestion(q)) ...[
        SectionTitle(q.text),
        switch (q.kind) {
          Ask.text || Ask.number => TextField(
            key: ValueKey('q-${q.id}'),
            controller: _field(q.id),
            keyboardType: q.kind == Ask.number
                ? const TextInputType.numberWithOptions(decimal: true)
                : TextInputType.text,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 100,
            decoration: InputDecoration(hintText: q.hint, counterText: ''),
          ),
          Ask.one || Ask.many => Wrap(
            spacing: Gap.s,
            runSpacing: 0,
            children: [
              for (final o in q.options)
                FilterChip(
                  label: Text(o),
                  selected: _answers[q.id]?.contains(o) ?? false,
                  onSelected: (on) => setState(() {
                    final set = _answers.putIfAbsent(q.id, () => {});
                    if (q.kind == Ask.one) set.clear();
                    on ? set.add(o) : set.remove(o);
                  }),
                ),
            ],
          ),
        },
      ],
  ];

  List<Widget> _plan() {
    final offer = _offer!;
    final chosen = _chosen;
    final left = ref.watch(appProvider.select((d) => d.aiRequestsLeft));
    final aiAllowed =
        !_resolution.sensitive &&
        !mentionsAlcohol('${_resolution.title} $_outcome');

    return [
      ..._heading(),
      if (offer.insight != null) Text(offer.insight!),
      if (offer.notice != null) ...[
        const SizedBox(height: Gap.s),
        AppCard(
          borderColor: context.colors.warning,
          padding: const EdgeInsets.all(Gap.m),
          child: Text(offer.notice!),
        ),
      ],
      const SizedBox(height: Gap.s),
      AppCard(
        onTap: _editOutcome,
        padding: const EdgeInsets.all(Gap.m),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('My outcome', style: context.texts.bodySmall),
                  Text(_outcome, style: context.texts.titleSmall),
                ],
              ),
            ),
            const Icon(Icons.edit_outlined, semanticLabel: 'Edit my outcome'),
          ],
        ),
      ),
      if (offer.firstSteps.isNotEmpty) ...[
        const SectionTitle('Which first step feels manageable?'),
        for (final step in offer.firstSteps)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.s),
            child: Semantics(
              selected: _step == step,
              child: AppCard(
                borderColor: _step == step ? context.colors.accent : null,
                onTap: () => setState(() => _selectStep(step)),
                child: Row(
                  children: [
                    Icon(
                      _step == step
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      color: _step == step
                          ? context.colors.accent
                          : context.colors.textMuted,
                    ),
                    const SizedBox(width: Gap.card),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(step.title, style: context.texts.titleSmall),
                          Text(step.detail, style: context.texts.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
      if (_choices.isNotEmpty) ...[
        SectionTitle(
          offer.firstSteps.isEmpty ? 'Suggested actions' : 'Add if you like',
        ),
        for (final c in _choices) _suggestion(c),
      ],
      if (aiAllowed && ref.read(appProvider).about.unsureOfSteps)
        Text(
          'Not sure of the steps? Let AI suggest some below.',
          style: context.texts.bodySmall,
        ),
      Wrap(
        spacing: Gap.s,
        children: [
          TextButton.icon(
            onPressed: _addOwn,
            icon: const Icon(Icons.add),
            label: const Text('Add my own'),
          ),
          if (aiAllowed)
            TextButton.icon(
              onPressed: _busy ? null : () => _suggestSteps(),
              icon: const Icon(Icons.auto_awesome),
              label: Text('Suggest steps ($left left)'),
            ),
        ],
      ),
      const SectionTitle('Your starting plan'),
      if (chosen.isEmpty)
        const Text('Pick a first step, or add an action of your own.')
      else ...[
        Text(
          planSize([for (final c in chosen) c.draft]),
          style: context.texts.bodySmall,
        ),
        const SizedBox(height: Gap.s),
        GroupCard(
          children: [
            for (final c in chosen)
              ListTile(
                contentPadding: const EdgeInsets.only(
                  left: Gap.m,
                  right: Gap.xs,
                ),
                title: Text(c.draft.title),
                subtitle: Text(_schedule(c.draft)),
                trailing: IconButton(
                  tooltip: 'Edit ${c.draft.title}',
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 20,
                    color: context.colors.textMuted,
                  ),
                  onPressed: () => _edit(c),
                ),
              ),
          ],
        ),
        ..._quickSetup(),
        if (offer.milestones.isNotEmpty)
          Text(
            'Milestones: ${offer.milestones.join(', ')}.',
            style: context.texts.bodySmall,
          ),
      ],
    ];
  }

  static String _schedule(ActionDraft a) => [
    if (a.minutes != null) '${a.minutes} min',
    scheduleLabel(a.weekdays, a.perWeek, monthly: a.monthly),
    if (a.reminderTime != null) 'reminder ${a.reminderTime}',
  ].join(' · ');

  Widget _suggestion(_Choice c) => Padding(
    padding: const EdgeInsets.only(bottom: Gap.s),
    child: AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CheckboxListTile(
            controlAffinity: ListTileControlAffinity.leading,
            value: c.on,
            title: Text(c.draft.title),
            subtitle: Text(_schedule(c.draft)),
            onChanged: (on) => setState(() => c.on = on ?? false),
          ),
          if (c.on && c.choose != Choose.nothing)
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.s),
              child: switch (c.choose) {
                Choose.time => TextButton.icon(
                  onPressed: () => _pickTime(c),
                  icon: const Icon(Icons.schedule),
                  label: const Text('Choose time'),
                ),
                Choose.day => TextButton.icon(
                  onPressed: () => _pickDay(c),
                  icon: const Icon(Icons.calendar_today),
                  label: const Text('Choose day'),
                ),
                Choose.replacement => Wrap(
                  spacing: Gap.s,
                  children: [
                    for (final r in c.replacements)
                      ChoiceChip(
                        label: Text(r),
                        selected: c.draft.title.endsWith(r),
                        onSelected: (_) => setState(
                          () => c.draft = c.draft.copyWith(
                            title: 'Replace scrolling with $r',
                          ),
                        ),
                      ),
                  ],
                ),
                Choose.nothing => const SizedBox.shrink(),
              },
            ),
        ],
      ),
    ),
  );
}
