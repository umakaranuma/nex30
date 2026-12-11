import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/labels.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../domain/schedule.dart';
import '../../state/app_controller.dart';
import '../goals/adjust_sheet.dart';
import '../../core/widgets/options.dart';

/// The busy-day version of an action.
Future<void> showSmallerStep(BuildContext context, DayItem item) async {
  final choice = await showAppSheet<String>(context, (_) => _SmallerStep(item));
  if (choice == 'easier' && context.mounted) {
    await showAdjustSheet(context, item.action);
  }
}

class _SmallerStep extends ConsumerStatefulWidget {
  const _SmallerStep(this.item);

  final DayItem item;

  @override
  ConsumerState<_SmallerStep> createState() => _SmallerStepState();
}

class _SmallerStepState extends ConsumerState<_SmallerStep> {
  final _own = TextEditingController();

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  Future<void> _did() async {
    final actions = ref.read(appProvider.notifier);
    final item = widget.item;
    var action = item.action;
    final own = _own.text.trim();
    if (action.smallTitle == null && own.isNotEmpty) {
      await actions.adjust(action, smallTitle: own);
      action = ref.read(appProvider).action(action.id) ?? action;
    }
    await actions.markSmall(action, date: item.date);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.item.action;
    final small = a.smallTitle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('A smaller step', style: context.texts.titleLarge),
        Text(
          'It is recorded as a small step, not as the full action.',
          style: context.texts.bodySmall,
        ),
        const SizedBox(height: Gap.m),
        if (small != null) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(small, style: context.texts.titleMedium),
                if (a.smallMinutes != null)
                  Text(
                    plural(a.smallMinutes!, 'minute'),
                    style: context.texts.bodySmall,
                  ),
              ],
            ),
          ),
        ] else
          TextField(
            key: const Key('small-step-field'),
            controller: _own,
            maxLength: 80,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'What is the small version? (optional)',
              counterText: '',
            ),
          ),
        const SizedBox(height: Gap.m),
        PrimaryButton(label: 'I did the small step', onPressed: _did),
        const SizedBox(height: Gap.s),
        TextButton.icon(
          onPressed: () => Navigator.pop(context, 'easier'),
          icon: const Icon(Icons.tune),
          label: const Text('Make this easier'),
        ),
      ],
    );
  }
}

/// Pick another day, or skip. [from] is the day being moved.
Future<void> showMoveSheet(
  BuildContext context,
  WidgetRef ref,
  DayItem item,
) async {
  final data = ref.read(appProvider);
  final days = data.planner.movableTo(item.goal, item.action, data.today);
  final choice = await showAppSheet<Object>(
    context,
    (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Move "${item.action.title}"', style: sheet.texts.titleLarge),
        const SizedBox(height: Gap.s),
        if (days.isEmpty)
          const Text('It is already planned every day this week.')
        else
          for (final day in days)
            ListTile(
              leading: const Icon(Icons.calendar_today_outlined),
              title: Text(dayLabel(day, data.today)),
              onTap: () => Navigator.pop(sheet, day),
            ),
        TextButton(
          onPressed: () => Navigator.pop(sheet, 'skip'),
          child: Text(
            item.date == data.today ? 'Skip today instead' : 'Skip it instead',
          ),
        ),
      ],
    ),
  );
  if (!context.mounted) return;
  final actions = ref.read(appProvider.notifier);
  if (choice is DateTime) {
    await actions.move(item.action, from: item.date, to: choice);
  } else if (choice == 'skip') {
    await showSkipSheet(context, ref, item);
  }
}

const _reasons = ['No time', 'Too tired', 'Forgot', 'Not today'];

/// A reason is welcome and never required.
Future<void> showSkipSheet(
  BuildContext context,
  WidgetRef ref,
  DayItem item,
) async {
  final note = await showAppSheet<String>(context, (_) => const _SkipSheet());
  if (note == null) return;
  await ref
      .read(appProvider.notifier)
      .skip(item.action, date: item.date, note: note);
}

class _SkipSheet extends StatefulWidget {
  const _SkipSheet();

  @override
  State<_SkipSheet> createState() => _SkipSheetState();
}

class _SkipSheetState extends State<_SkipSheet> {
  final _own = TextEditingController();
  String? _picked;

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Skip this one', style: context.texts.titleLarge),
      Text('Add a reason if it helps you.', style: context.texts.bodySmall),
      const SizedBox(height: Gap.s),
      Wrap(
        spacing: Gap.s,
        children: [
          for (final r in _reasons)
            ChoiceChip(
              avatar: optionAvatar(r),
              showCheckmark: false,
              label: Text(r),
              selected: _picked == r,
              onSelected: (on) => setState(() => _picked = on ? r : null),
            ),
        ],
      ),
      const SizedBox(height: Gap.s),
      TextField(
        controller: _own,
        maxLength: 200,
        decoration: const InputDecoration(
          hintText: 'Something else (optional)',
          counterText: '',
        ),
      ),
      const SizedBox(height: Gap.m),
      PrimaryButton(
        label: 'Skip',
        onPressed: () => Navigator.pop(
          context,
          _own.text.trim().isEmpty ? _picked ?? '' : _own.text.trim(),
        ),
      ),
    ],
  );
}

/// Opens the goal's own page.
void openGoal(BuildContext context, String goalId) =>
    context.push('/goal/$goalId');
