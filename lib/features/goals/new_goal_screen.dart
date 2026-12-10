import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../models/models.dart';
import '../../models/templates.dart';
import '../../services/goal_builder.dart';
import '../../state/app_controller.dart';
import 'action_editor.dart';
import 'template_picker.dart';

enum _Step { what, fit, review }

/// Three short screens: what, how it fits, and the plan.
class NewGoalScreen extends ConsumerStatefulWidget {
  const NewGoalScreen({super.key});

  @override
  ConsumerState<NewGoalScreen> createState() => _NewGoalScreenState();
}

class _NewGoalScreenState extends ConsumerState<NewGoalScreen> {
  final _goal = TextEditingController();
  final _amount = TextEditingController();
  final _unit = TextEditingController();
  final _answer = TextEditingController();

  _Step _step = _Step.what;
  GoalKind _kind = GoalKind.routine;
  int _minutes = 10;
  List<int> _weekdays = const [];
  int _perWeek = 3;
  DateTime? _deadline;
  String? _question;
  List<String> _options = const [];
  GoalPlan? _plan;
  bool _fromTemplate = false;
  bool _busy = false;

  @override
  void dispose() {
    _goal.dispose();
    _amount.dispose();
    _unit.dispose();
    _answer.dispose();
    super.dispose();
  }

  void _toFit() {
    final text = _goal.text.trim();
    if (text.length < 3) {
      showMessage(context, 'Tell us what you want to achieve.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _kind = guessKind(text);
      _question = null;
      _answer.clear();
      _step = _Step.fit;
    });
  }

  Future<void> _template() async {
    final template = await pickTemplate(context);
    if (template == null || !mounted) return;
    setState(() {
      _plan = template;
      _kind = template.kind;
      _fromTemplate = true;
      _step = _Step.review;
    });
  }

  /// Null (with a message) when a target is missing its amount.
  GoalAnswers? _answers() {
    final amount = double.tryParse(_amount.text.replaceAll(',', '').trim());
    if (_kind == GoalKind.target && (amount == null || amount <= 0)) {
      showMessage(context, 'How much do you want to reach?');
      return null;
    }
    final reply = _answer.text.trim();
    return GoalAnswers(
      goal: _goal.text.trim(),
      kind: _kind,
      minutes: _minutes,
      weekdays: _weekdays,
      perWeek: _perWeek,
      deadline: _deadline,
      targetAmount: amount,
      unit: _unit.text.trim(),
      clarification: _question == null || reply.isEmpty ? null : reply,
    );
  }

  void _showPlan(GoalPlan plan) => setState(() {
    _plan = plan;
    _fromTemplate = false;
    _step = _Step.review;
  });

  void _planHere() {
    final answers = _answers();
    if (answers != null) _showPlan(buildPlan(answers));
  }

  Future<void> _planWithAi() async {
    final answers = _answers();
    if (answers == null) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final result = await runAi(
      context,
      () => ref.read(appProvider.notifier).aiPlan(answers),
      go: context.push,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (result == null) return;
    if (result.plan != null) {
      _showPlan(result.plan!);
    } else {
      setState(() {
        _question = result.question;
        _options = result.options;
      });
    }
  }

  Future<void> _pickDeadline() async {
    final today = ref.read(appProvider).today;
    final date = await showDatePicker(
      context: context,
      initialDate: _deadline ?? addDays(today, 30),
      firstDate: addDays(today, 1),
      lastDate: addDays(today, 365 * 5),
    );
    if (date != null) setState(() => _deadline = date);
  }

  Future<void> _start() async {
    final actions = ref.read(appProvider.notifier);
    if (!ref.read(appProvider).canAddGoal) {
      context.push('/paywall');
      return;
    }
    setState(() => _busy = true);
    if (_plan!.actions.any((a) => a.reminderTime != null)) {
      await ref.read(notificationProvider).requestPermission();
    }
    final goal = await actions.createGoal(_plan!);
    if (!mounted) return;
    setState(() => _busy = false);
    if (goal != null) context.go('/today');
  }

  Future<void> _editAction(int i) async {
    final plan = _plan!;
    final edited = await showActionEditor(
      context,
      kind: plan.kind,
      initial: plan.actions[i],
      unit: plan.unit,
    );
    if (edited == null || !mounted) return;
    setState(
      () => _plan = plan.copyWith(actions: [...plan.actions]..[i] = edited),
    );
  }

  Future<void> _addAction() async {
    final plan = _plan!;
    final added = await showActionEditor(
      context,
      kind: plan.kind,
      unit: plan.unit,
    );
    if (added == null || !mounted) return;
    setState(() => _plan = plan.copyWith(actions: [...plan.actions, added]));
  }

  Future<void> _editGoal() async {
    final plan = _plan!;
    final edited = await showAppSheet<GoalPlan>(
      context,
      (_) => _GoalFields(plan),
    );
    if (edited != null && mounted) setState(() => _plan = edited);
  }

  void _back() {
    if (_step == _Step.what) {
      _leave();
      return;
    }
    setState(() {
      _step = _step == _Step.review && !_fromTemplate ? _Step.fit : _Step.what;
    });
  }

  Future<void> _leave() async {
    await ref.read(appProvider.notifier).finishOnboarding();
    if (mounted) context.go('/today');
  }

  @override
  Widget build(BuildContext context) {
    final first = ref.watch(appProvider.select((d) => d.goals.isEmpty));
    return PopScope(
      canPop: _step == _Step.what && !first,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _step == _Step.what && first
              ? null
              : BackButton(onPressed: _back),
          actions: [
            if (first)
              TextButton(onPressed: _leave, child: const Text('Not now')),
            const SizedBox(width: Gap.s),
          ],
        ),
        body: SafeArea(
          child: ListView(
            key: ValueKey(_step),
            padding: const EdgeInsets.all(Gap.m),
            children: switch (_step) {
              _Step.what => _whatStep(context),
              _Step.fit => _fitStep(context),
              _Step.review => _reviewStep(context),
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _whatStep(BuildContext context) => [
    Text('What do you want to achieve?', style: context.texts.headlineSmall),
    const SizedBox(height: Gap.m),
    TextField(
      key: const Key('goal-field'),
      controller: _goal,
      minLines: 2,
      maxLines: 3,
      maxLength: 200,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _toFit(),
      decoration: const InputDecoration(
        hintText: 'I want to improve my English',
      ),
    ),
    Wrap(
      spacing: Gap.s,
      runSpacing: Gap.xs,
      children: [
        for (final example in goalExamples)
          ActionChip(
            label: Text(example),
            onPressed: () => setState(() => _goal.text = example),
          ),
      ],
    ),
    const SizedBox(height: Gap.l),
    PrimaryButton(label: 'Continue', onPressed: _toFit),
    const SizedBox(height: Gap.s),
    TextButton(onPressed: _template, child: const Text('Choose a template')),
  ];

  List<Widget> _fitStep(BuildContext context) {
    final data = ref.watch(appProvider);
    return [
      Text(
        'How would you like to work towards this?',
        style: context.texts.headlineSmall,
      ),
      const SizedBox(height: Gap.m),
      for (final kind in GoalKind.values)
        Padding(
          padding: const EdgeInsets.only(bottom: Gap.s),
          child: Semantics(
            selected: kind == _kind,
            button: true,
            child: AppCard(
              borderColor: kind == _kind ? context.colors.accent : null,
              onTap: () => setState(() => _kind = kind),
              child: Row(
                children: [
                  Icon(
                    kind == _kind
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: kind == _kind
                        ? context.colors.accent
                        : context.colors.textMuted,
                  ),
                  const SizedBox(width: Gap.card),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(kind.label, style: context.texts.titleSmall),
                        Text(kind.examples, style: context.texts.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      if (_kind == GoalKind.target) ...[
        const SectionTitle('How much do you want to reach?'),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('target-amount'),
                controller: _amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(hintText: '50000'),
              ),
            ),
            const SizedBox(width: Gap.card),
            Expanded(
              child: TextField(
                key: const Key('target-unit'),
                controller: _unit,
                maxLength: 20,
                decoration: const InputDecoration(
                  hintText: 'LKR, books…',
                  counterText: '',
                ),
              ),
            ),
          ],
        ),
      ] else ...[
        const SectionTitle('How much time can you usually spend?'),
        MinutesPicker(
          value: _minutes,
          onChanged: (m) => setState(() => _minutes = m),
        ),
      ],
      SectionTitle(
        _kind == GoalKind.target
            ? 'When will you add to it?'
            : 'Which days work for you?',
      ),
      SchedulePicker(
        weekdays: _weekdays,
        perWeek: _perWeek,
        onChanged: (days, n) => setState(() {
          _weekdays = days;
          _perWeek = n;
        }),
      ),
      const SizedBox(height: Gap.s),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.event_outlined),
        title: Text(
          _deadline == null
              ? 'Target date (optional)'
              : 'By ${DateFormat('d MMM y').format(_deadline!)}',
        ),
        onTap: _pickDeadline,
        trailing: _deadline == null
            ? null
            : IconButton(
                tooltip: 'Remove target date',
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _deadline = null),
              ),
      ),
      if (_question != null) ...[
        const SizedBox(height: Gap.s),
        AppCard(
          borderColor: context.colors.accent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_question!, style: context.texts.titleSmall),
              const SizedBox(height: Gap.s),
              Wrap(
                spacing: Gap.s,
                children: [
                  for (final option in _options)
                    ChoiceChip(
                      label: Text(option),
                      selected: _answer.text == option,
                      onSelected: (_) => setState(() => _answer.text = option),
                    ),
                ],
              ),
              const SizedBox(height: Gap.s),
              TextField(
                controller: _answer,
                maxLength: 120,
                decoration: const InputDecoration(
                  hintText: 'Or answer in your own words',
                  counterText: '',
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: Gap.m),
      PrimaryButton(label: 'Show my plan', onPressed: _busy ? null : _planHere),
      const SizedBox(height: Gap.s),
      OutlinedButton.icon(
        onPressed: _busy ? null : _planWithAi,
        icon: _busy
            ? const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.auto_awesome),
        label: const Text('Help me make a plan'),
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      ),
      const SizedBox(height: Gap.xs),
      Text(
        'AI help: ${plural(data.aiRequestsLeft, 'request')} left'
        '${data.isPro ? ' this month' : ' in your free trial'}.',
        textAlign: TextAlign.center,
        style: context.texts.bodySmall,
      ),
    ];
  }

  List<Widget> _reviewStep(BuildContext context) {
    final plan = _plan!;
    final project = plan.kind == GoalKind.project;
    final first = plan.actions.first;
    final firstStep = project ? first.title : first.smallTitle ?? first.title;
    return [
      Text('Your starting plan', style: context.texts.bodySmall),
      Text(plan.title, style: context.texts.headlineSmall),
      const SizedBox(height: Gap.s),
      if (plan.kind == GoalKind.target)
        Text(
          'Reach ${withUnit(plan.targetAmount ?? 0, plan.unit)}. '
          '${planSentence(first, plan.kind)}',
        )
      else if (project)
        Text(
          '${plural(plan.actions.length, 'task')}, '
          '${scheduleLabel(first.weekdays, first.perWeek)}.',
        )
      else
        Text(planSentence(first, plan.kind)),
      if (plan.deadline != null)
        Text('Target date: ${DateFormat('d MMM y').format(plan.deadline!)}'),
      if (plan.kind != GoalKind.target) ...[
        const SizedBox(height: Gap.s),
        Text('First step: $firstStep', style: context.texts.titleSmall),
      ],
      const SizedBox(height: Gap.m),
      for (var i = 0; i < plan.actions.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: Gap.s),
          child: AppCard(
            onTap: () => _editAction(i),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plan.actions[i].title,
                        style: context.texts.titleSmall,
                      ),
                      Text(
                        [
                          if (plan.actions[i].minutes != null)
                            '${plan.actions[i].minutes} min',
                          if (plan.actions[i].smallTitle != null)
                            'Busy day: ${plan.actions[i].smallTitle}',
                        ].join(' · '),
                        style: context.texts.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (plan.actions.length > 1)
                  IconButton(
                    tooltip: 'Remove',
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => setState(
                      () => _plan = plan.copyWith(
                        actions: [...plan.actions]..removeAt(i),
                      ),
                    ),
                  )
                else
                  const Icon(Icons.edit_outlined, size: 20),
              ],
            ),
          ),
        ),
      Wrap(
        spacing: Gap.s,
        children: [
          TextButton.icon(
            onPressed: _editGoal,
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit plan'),
          ),
          if (project)
            TextButton.icon(
              onPressed: _addAction,
              icon: const Icon(Icons.add),
              label: const Text('Add task'),
            ),
        ],
      ),
      const SizedBox(height: Gap.s),
      PrimaryButton(label: 'Start goal', busy: _busy, onPressed: _start),
    ];
  }
}

/// Goal name, total and target date. Actions are edited by tapping them.
class _GoalFields extends StatefulWidget {
  const _GoalFields(this.plan);

  final GoalPlan plan;

  @override
  State<_GoalFields> createState() => _GoalFieldsState();
}

class _GoalFieldsState extends State<_GoalFields> {
  late final _title = TextEditingController(text: widget.plan.title);
  late final _amount = TextEditingController(
    text: widget.plan.targetAmount?.round().toString(),
  );
  late final _unit = TextEditingController(text: widget.plan.unit);
  late DateTime? _deadline = widget.plan.deadline;

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _unit.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final today = dateOnly(DateTime.now());
    final date = await showDatePicker(
      context: context,
      initialDate: _deadline ?? addDays(today, 30),
      firstDate: today,
      lastDate: addDays(today, 365 * 5),
    );
    if (date != null) setState(() => _deadline = date);
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.plan.kind == GoalKind.target;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Edit plan', style: context.texts.titleLarge),
        const SizedBox(height: Gap.m),
        TextField(
          controller: _title,
          maxLength: 80,
          decoration: const InputDecoration(labelText: 'Goal', counterText: ''),
        ),
        if (target) ...[
          const SizedBox(height: Gap.card),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _amount,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Total'),
                ),
              ),
              const SizedBox(width: Gap.card),
              Expanded(
                child: TextField(
                  controller: _unit,
                  maxLength: 20,
                  decoration: const InputDecoration(
                    labelText: 'Unit',
                    counterText: '',
                  ),
                ),
              ),
            ],
          ),
        ],
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.event_outlined),
          title: Text(
            _deadline == null
                ? 'Target date (optional)'
                : 'By ${DateFormat('d MMM y').format(_deadline!)}',
          ),
          onTap: _pick,
          trailing: _deadline == null
              ? null
              : IconButton(
                  tooltip: 'Remove target date',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _deadline = null),
                ),
        ),
        PrimaryButton(
          label: 'Save',
          onPressed: () {
            final title = _title.text.trim();
            final amount = double.tryParse(_amount.text);
            final unit = _unit.text.trim();
            Navigator.pop(
              context,
              widget.plan.copyWith(
                title: title.isEmpty ? null : title,
                deadline: _deadline,
                clearDeadline: _deadline == null,
                targetAmount: amount != null && amount > 0 ? amount : null,
                unit: target ? unit : null,
                // Amounts are shown with the goal's unit.
                actions: !target
                    ? null
                    : [
                        for (final a in widget.plan.actions)
                          ActionDraft(
                            title: a.title,
                            type: a.type,
                            unit: unit,
                            weekdays: a.weekdays,
                            perWeek: a.perWeek,
                            reminderTime: a.reminderTime,
                          ),
                      ],
              ),
            );
          },
        ),
      ],
    );
  }
}
