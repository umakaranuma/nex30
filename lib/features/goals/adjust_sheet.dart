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
import '../../state/app_controller.dart';
import '../../core/widgets/options.dart';

/// "Make this easier" or, after a break, "Adjust my plan". Open to everyone at
/// any time; changing the plan by hand is free.
Future<void> showAdjustSheet(
  BuildContext context,
  GoalAction action, {
  AdviceMode mode = AdviceMode.easier,
}) => showAppSheet<void>(context, (_) => _AdjustSheet(action, mode));

class _AdjustSheet extends ConsumerStatefulWidget {
  const _AdjustSheet(this.action, this.mode);

  final GoalAction action;
  final AdviceMode mode;

  @override
  ConsumerState<_AdjustSheet> createState() => _AdjustSheetState();
}

class _AdjustSheetState extends ConsumerState<_AdjustSheet> {
  late int _perWeek = widget.action.timesPerWeek;
  late int? _minutes = widget.action.minutes;
  late final _small = TextEditingController(text: widget.action.smallTitle);
  final _note = TextEditingController();
  String? _reason;
  Advice? _advice;
  bool _busy = false;

  static const _reasons = ['No time', 'Too tired', 'Forgot', 'Something else'];

  @override
  void dispose() {
    _small.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    final data = ref.read(appProvider);
    final goal = data.goal(widget.action.goalId);
    if (goal == null) return;
    final note = [?_reason, _note.text.trim()].where((s) => s.isNotEmpty);
    setState(() => _busy = true);
    final week = data.planner.week(
      goal,
      widget.action,
      data.today.subtract(Duration(days: data.today.weekday - 1)),
    );
    final advice = await runAi(
      context,
      () => ref.read(appProvider.notifier).aiAdvice(widget.mode, [
        ActionFacts(
          goal: goal.title,
          action: widget.action.title,
          perWeek: widget.action.timesPerWeek,
          minutes: widget.action.minutes,
          done: week.done,
          small: week.small,
        ),
      ], note: note.isEmpty ? null : note.join(': ')),
      go: (route) {
        // The sheet would cover the page being opened.
        final router = GoRouter.of(context);
        Navigator.pop(context);
        router.push(route);
      },
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _advice = advice;
    });
  }

  Future<void> _apply({int? perWeek, int? minutes, String? smallTitle}) async {
    await ref
        .read(appProvider.notifier)
        .adjust(
          widget.action,
          perWeek: perWeek,
          minutes: minutes,
          smallTitle: smallTitle,
        );
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(const SnackBar(content: Text('Plan updated.')));
  }

  @override
  Widget build(BuildContext context) {
    final action = widget.action;
    final advice = _advice;
    final left = ref.watch(appProvider.select((d) => d.aiRequestsLeft));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.mode == AdviceMode.easier
              ? 'Make this easier'
              : 'Adjust my plan',
          style: context.texts.titleLarge,
        ),
        Text(action.title, style: context.texts.bodySmall),
        if (!action.monthly) ...[
          const SectionTitle('Times a week'),
          Wrap(
            spacing: Gap.s,
            runSpacing: Gap.xs,
            children: [
              for (var n = 1; n <= action.timesPerWeek; n++)
                ChoiceChip(
                  label: Text('$n×'),
                  selected: _perWeek == n,
                  onSelected: (_) => setState(() => _perWeek = n),
                ),
            ],
          ),
        ],
        if (action.minutes != null) ...[
          const SectionTitle('Time each session'),
          MinutesPicker(
            value: _minutes!,
            onChanged: (m) => setState(() => _minutes = m),
          ),
        ],
        const SectionTitle('Smaller version for busy days'),
        TextField(
          controller: _small,
          maxLength: 80,
          decoration: const InputDecoration(
            hintText: 'Complete one small task',
            counterText: '',
          ),
        ),
        const SizedBox(height: Gap.m),
        PrimaryButton(
          label: 'Save changes',
          onPressed: () => _apply(
            perWeek: _perWeek == action.timesPerWeek ? null : _perWeek,
            minutes: _minutes == action.minutes ? null : _minutes,
            smallTitle: _small.text.trim().isEmpty ? null : _small.text.trim(),
          ),
        ),
        if (_aiAllowed) ..._aiSection(context, advice, left),
      ],
    );
  }

  /// Never offered where a general model should not be planning.
  bool get _aiAllowed {
    final goal = ref.read(appProvider).goal(widget.action.goalId);
    return goal?.resolution != 'drinking' &&
        !mentionsAlcohol('${goal?.title} ${widget.action.title}');
  }

  List<Widget> _aiSection(BuildContext context, Advice? advice, int left) {
    return [
      const Divider(height: Gap.xl),
      Text('Or ask for a suggestion', style: context.texts.titleSmall),
      const SizedBox(height: Gap.s),
      Wrap(
        spacing: Gap.s,
        children: [
          for (final r in _reasons)
            ChoiceChip(
              avatar: optionAvatar(r),
              showCheckmark: false,
              label: Text(r),
              selected: _reason == r,
              onSelected: (on) => setState(() => _reason = on ? r : null),
            ),
        ],
      ),
      const SizedBox(height: Gap.s),
      TextField(
        controller: _note,
        maxLength: 200,
        decoration: const InputDecoration(
          hintText: 'Tell us more (optional)',
          counterText: '',
        ),
      ),
      const SizedBox(height: Gap.s),
      if (advice == null) ...[
        OutlinedButton.icon(
          onPressed: _busy ? null : _ask,
          icon: const Icon(Icons.auto_awesome),
          label: Text(_busy ? 'Thinking…' : 'Suggest for me'),
        ),
        Text(
          'AI help: ${plural(left, 'request')} left.',
          textAlign: TextAlign.center,
          style: context.texts.bodySmall,
        ),
      ] else
        AppCard(
          borderColor: context.colors.accent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(advice.message),
              const SizedBox(height: Gap.s),
              Wrap(
                spacing: Gap.s,
                children: [
                  if (advice.hasChange)
                    FilledButton(
                      style: compactButton,
                      onPressed: () => _apply(
                        perWeek: advice.perWeek,
                        minutes: advice.minutes,
                        smallTitle: advice.smallTitle,
                      ),
                      child: const Text('Use this'),
                    ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Keep my plan'),
                  ),
                ],
              ),
            ],
          ),
        ),
    ];
  }
}
