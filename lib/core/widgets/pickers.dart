import 'package:flutter/material.dart';

import '../../services/supabase_service.dart';
import '../theme/app_theme.dart';
import 'labels.dart';
import 'ui.dart';

/// Chosen weekdays, or "any day, N times a week" when none are chosen.
class SchedulePicker extends StatelessWidget {
  const SchedulePicker({
    super.key,
    required this.weekdays,
    required this.perWeek,
    required this.onChanged,
  });

  final List<int> weekdays;
  final int perWeek;
  final void Function(List<int> weekdays, int perWeek) onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: Gap.s,
        runSpacing: Gap.xs,
        children: [
          for (var day = 1; day <= 7; day++)
            FilterChip(
              label: Text(weekdayNames[day - 1]),
              selected: weekdays.contains(day),
              onSelected: (on) {
                final next = on
                    ? ([...weekdays, day]..sort())
                    : weekdays.where((d) => d != day).toList();
                onChanged(next, next.isEmpty ? perWeek : next.length);
              },
            ),
        ],
      ),
      if (weekdays.isEmpty) ...[
        const SizedBox(height: Gap.s),
        Text('Or any day, this often:', style: context.texts.bodySmall),
        const SizedBox(height: Gap.xs),
        Wrap(
          spacing: Gap.s,
          runSpacing: Gap.xs,
          children: [
            for (var n = 1; n <= 7; n++)
              ChoiceChip(
                label: Text(n == 7 ? 'Every day' : '$n× a week'),
                selected: perWeek == n,
                onSelected: (_) => onChanged(const [], n),
              ),
          ],
        ),
      ],
    ],
  );
}

class MinutesPicker extends StatelessWidget {
  const MinutesPicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Gap.s,
    runSpacing: Gap.xs,
    children: [
      for (final m in {5, 10, 20, 30, 60, value}.toList()..sort())
        ChoiceChip(
          label: Text('$m min'),
          selected: value == m,
          onSelected: (_) => onChanged(m),
        ),
    ],
  );
}

/// Asks for a number. Returns null when dismissed.
Future<double?> askAmount(
  BuildContext context, {
  required String title,
  String unit = '',
}) => showDialog<double>(
  context: context,
  builder: (_) => _AmountDialog(title: title, unit: unit),
);

class _AmountDialog extends StatefulWidget {
  const _AmountDialog({required this.title, required this.unit});

  final String title;
  final String unit;

  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  final _field = TextEditingController();

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _save() {
    final amount = double.tryParse(_field.text.replaceAll(',', '').trim());
    Navigator.pop(context, amount != null && amount.isFinite ? amount : null);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      key: const Key('amount-field'),
      controller: _field,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(
        signed: true,
        decimal: true,
      ),
      decoration: InputDecoration(
        labelText: widget.unit.isEmpty ? 'Amount' : 'Amount (${widget.unit})',
        helperText: 'Use a minus sign to correct a mistake',
        helperMaxLines: 2,
      ),
      onSubmitted: (_) => _save(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _save, child: const Text('Add')),
    ],
  );
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(action, style: TextStyle(color: dialog.colors.danger)),
          ),
        ],
      ),
    ) ??
    false;

/// Runs an AI request and turns every way it can fail into something the user
/// can act on. Returns null when there is nothing to show.
Future<T?> runAi<T>(
  BuildContext context,
  Future<T> Function() request, {
  required void Function(String route) go,
}) async {
  try {
    return await request();
  } on ProRequired {
    go('/paywall');
  } on SignInRequired {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Sign in to get AI help.'),
            action: SnackBarAction(
              label: 'Sign in',
              onPressed: () => go('/login'),
            ),
          ),
        );
    }
  } catch (e) {
    if (context.mounted) showMessage(context, friendlyError(e));
  }
  return null;
}

/// A sheet that scrolls and stays above the keyboard.
Future<T?> showAppSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => Padding(
        padding: EdgeInsets.fromLTRB(
          Gap.m,
          0,
          Gap.m,
          MediaQuery.viewInsetsOf(sheet).bottom + Gap.m,
        ),
        child: SingleChildScrollView(child: builder(sheet)),
      ),
    );
