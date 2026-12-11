import 'package:flutter/cupertino.dart';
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
}) => showAppSheet<double>(
  context,
  (_) => _AmountSheet(title: title, unit: unit),
);

class _AmountSheet extends StatefulWidget {
  const _AmountSheet({required this.title, required this.unit});

  final String title;
  final String unit;

  @override
  State<_AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends State<_AmountSheet> {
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
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(widget.title, style: context.texts.titleLarge),
      const SizedBox(height: Gap.m),
      TextField(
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
      const SizedBox(height: Gap.m),
      PrimaryButton(label: 'Add', onPressed: _save),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
    ],
  );
}

class SheetAction {
  const SheetAction(
    this.value,
    this.icon,
    this.label, {
    this.destructive = false,
  });

  final String value;
  final IconData icon;
  final String label;
  final bool destructive;
}

Future<String?> showActionSheet(
  BuildContext context, {
  required String title,
  required List<SheetAction> actions,
}) => showAppSheet<String>(
  context,
  (sheet) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: sheet.texts.titleLarge),
      const SizedBox(height: Gap.s),
      for (final action in actions)
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: Gap.s),
          leading: Icon(
            action.icon,
            color: action.destructive
                ? sheet.colors.danger
                : sheet.colors.primary,
          ),
          title: Text(
            action.label,
            style: action.destructive
                ? sheet.texts.titleSmall?.copyWith(color: sheet.colors.danger)
                : null,
          ),
          onTap: () => Navigator.pop(sheet, action.value),
        ),
    ],
  ),
);

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  String cancelLabel = 'Cancel',
}) async =>
    await showAppSheet<bool>(
      context,
      (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: sheet.texts.titleLarge),
          const SizedBox(height: Gap.s),
          Text(message, style: sheet.texts.bodyMedium),
          const SizedBox(height: Gap.l),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: sheet.colors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(sheet, true),
            child: Text(action),
          ),
          TextButton(
            onPressed: () => Navigator.pop(sheet, false),
            child: Text(cancelLabel),
          ),
        ],
      ),
    ) ??
    false;

/// Time selection stays in the same sheet pattern as every other editor.
Future<TimeOfDay?> pickTime(
  BuildContext context, {
  required TimeOfDay initialTime,
}) {
  var picked = initialTime;
  return showAppSheet<TimeOfDay>(
    context,
    (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Choose a time', style: sheet.texts.titleLarge),
        const SizedBox(height: Gap.s),
        SizedBox(
          height: 190,
          child: CupertinoTheme(
            data: CupertinoThemeData(
              brightness: Theme.of(sheet).brightness,
              primaryColor: sheet.colors.primary,
            ),
            child: CupertinoDatePicker(
              mode: CupertinoDatePickerMode.time,
              initialDateTime: DateTime(
                2000,
                1,
                1,
                initialTime.hour,
                initialTime.minute,
              ),
              use24hFormat: true,
              onDateTimeChanged: (date) =>
                  picked = TimeOfDay.fromDateTime(date),
            ),
          ),
        ),
        const SizedBox(height: Gap.m),
        PrimaryButton(
          label: 'Use this time',
          onPressed: () => Navigator.pop(sheet, picked),
        ),
        TextButton(
          onPressed: () => Navigator.pop(sheet),
          child: const Text('Cancel'),
        ),
      ],
    ),
  );
}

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

/// Asks for a short piece of text. Returns null when dismissed or left empty.
Future<String?> askText(
  BuildContext context, {
  required String title,
  String initial = '',
  int maxLength = 80,
}) async {
  final text = await showAppSheet<String>(
    context,
    (_) => _TextSheet(title: title, initial: initial, maxLength: maxLength),
  );
  final trimmed = text?.trim() ?? '';
  return trimmed.isEmpty ? null : trimmed;
}

class _TextSheet extends StatefulWidget {
  const _TextSheet({
    required this.title,
    required this.initial,
    required this.maxLength,
  });

  final String title;
  final String initial;
  final int maxLength;

  @override
  State<_TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<_TextSheet> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(widget.title, style: context.texts.titleLarge),
      const SizedBox(height: Gap.s),
      TextField(
        controller: _text,
        maxLength: widget.maxLength,
        minLines: 1,
        maxLines: 3,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(counterText: ''),
      ),
      const SizedBox(height: Gap.m),
      PrimaryButton(
        label: 'Save',
        onPressed: () => Navigator.pop(context, _text.text),
      ),
    ],
  );
}

/// A sheet that scrolls and stays above the keyboard.
Future<T?> showAppSheet<T>(BuildContext context, WidgetBuilder builder) {
  // A message left on screen would sit over the sheet's buttons.
  ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  return showModalBottomSheet<T>(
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
}
