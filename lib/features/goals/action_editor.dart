import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../models/models.dart';

/// Create or edit one action. The control used to check it off follows from
/// what is filled in, so nobody has to pick a "tracking type".
Future<ActionDraft?> showActionEditor(
  BuildContext context, {
  required GoalKind kind,
  ActionDraft? initial,
  String unit = '',
}) => showAppSheet<ActionDraft>(
  context,
  (_) => _ActionEditor(kind: kind, initial: initial, unit: unit),
);

class _ActionEditor extends StatefulWidget {
  const _ActionEditor({required this.kind, this.initial, required this.unit});

  final GoalKind kind;
  final ActionDraft? initial;
  final String unit;

  @override
  State<_ActionEditor> createState() => _ActionEditorState();
}

class _ActionEditorState extends State<_ActionEditor> {
  final _form = GlobalKey<FormState>();
  late final ActionDraft? _was = widget.initial;
  late final _title = TextEditingController(text: _was?.title);
  late final _minutes = TextEditingController(
    text: '${_was?.minutes ?? (_isTimed ? _was!.target.round() : '')}',
  );
  late final _count = TextEditingController(
    text: _was?.type == TrackingType.targetNumber
        ? _was!.target.round().toString()
        : '',
  );
  late final _countUnit = TextEditingController(text: _was?.unit);
  late final _steps = TextEditingController(text: _was?.subTasks.join('\n'));
  late final _small = TextEditingController(text: _was?.smallTitle);
  late final _smallMinutes = TextEditingController(
    text: '${_was?.smallMinutes ?? ''}',
  );
  late List<int> _weekdays = _was?.weekdays ?? const [];
  late int _perWeek = _was?.perWeek ?? 7;
  late String? _reminder = _was?.reminderTime;
  late bool _monthly = _was?.monthly ?? false;

  bool get _isTimed => _was?.type == TrackingType.duration;
  bool get _isCounted =>
      widget.kind != GoalKind.target && _was?.type == TrackingType.targetNumber;
  bool get _isChecklist => _was?.type == TrackingType.subTasks;

  @override
  void dispose() {
    for (final c in [
      _title,
      _minutes,
      _count,
      _countUnit,
      _steps,
      _small,
      _smallMinutes,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickTime() async {
    final parts = (_reminder ?? '09:00').split(':');
    final time = await pickTime(
      context,
      initialTime: TimeOfDay(
        hour: int.parse(parts[0]),
        minute: int.parse(parts[1]),
      ),
    );
    if (time == null) return;
    setState(
      () => _reminder =
          '${time.hour.toString().padLeft(2, '0')}:'
          '${time.minute.toString().padLeft(2, '0')}',
    );
  }

  static String? _optionalNumber(String? v) {
    if ((v ?? '').trim().isEmpty) return null;
    final n = int.tryParse(v!.trim());
    return n != null && n > 0 && n <= 1000000 ? null : 'Enter a whole number';
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final minutes = int.tryParse(_minutes.text.trim());
    final small = _small.text.trim();
    final steps = [
      for (final line in _steps.text.split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
    final type = widget.kind == GoalKind.target
        ? TrackingType.targetNumber
        : _isChecklist && steps.isNotEmpty
        ? TrackingType.subTasks
        : _isCounted
        ? TrackingType.targetNumber
        // A tick-off action keeps its tick, even with a time estimate.
        : widget.kind == GoalKind.routine &&
              minutes != null &&
              (_was == null || _was.type == TrackingType.duration)
        ? TrackingType.duration
        : TrackingType.yesNo;
    Navigator.pop(
      context,
      ActionDraft(
        title: _title.text.trim(),
        type: type,
        target: switch (type) {
          TrackingType.duration => minutes!.toDouble(),
          TrackingType.targetNumber when _isCounted =>
            double.tryParse(_count.text) ?? _was!.target,
          TrackingType.subTasks => steps.length.toDouble(),
          _ => 1,
        },
        unit: switch (type) {
          TrackingType.duration => 'min',
          TrackingType.targetNumber =>
            _isCounted ? _countUnit.text.trim() : widget.unit,
          _ => '',
        },
        subTasks: type == TrackingType.subTasks ? steps : const [],
        minutes: minutes,
        smallTitle: small.isEmpty ? null : small,
        smallMinutes: small.isEmpty
            ? null
            : int.tryParse(_smallMinutes.text.trim()),
        weekdays: _weekdays,
        perWeek: _weekdays.isEmpty ? _perWeek : _weekdays.length,
        reminderTime: _reminder,
        monthly: _monthly && _weekdays.isNotEmpty,
      ),
    );
  }

  Future<void> _discard() async {
    final discard = await confirm(
      context,
      title: 'Discard this action?',
      message: 'Any changes you made here will be lost.',
      action: 'Discard changes',
      cancelLabel: 'Keep editing',
    );
    if (discard && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.kind == GoalKind.target;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _was == null ? 'Add an action' : 'Edit action',
            style: context.texts.titleLarge,
          ),
          const SizedBox(height: Gap.m),
          TextFormField(
            controller: _title,
            maxLength: 80,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'What will you do?',
              counterText: '',
            ),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? 'Give it a name' : null,
          ),
          if (_isCounted) ...[
            const SizedBox(height: Gap.card),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _count,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'How many'),
                    validator: _optionalNumber,
                  ),
                ),
                const SizedBox(width: Gap.card),
                Expanded(
                  child: TextFormField(
                    controller: _countUnit,
                    maxLength: 20,
                    decoration: const InputDecoration(
                      labelText: 'Of what',
                      counterText: '',
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (_isChecklist) ...[
            const SizedBox(height: Gap.card),
            TextFormField(
              controller: _steps,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(labelText: 'One step per line'),
            ),
          ],
          if (!target) ...[
            const SizedBox(height: Gap.card),
            TextFormField(
              controller: _minutes,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Minutes (optional)',
              ),
              validator: _optionalNumber,
            ),
            const SizedBox(height: Gap.l),
            Text('Smaller version', style: context.texts.titleSmall),
            Text('For busy days. Optional.', style: context.texts.bodySmall),
            const SizedBox(height: Gap.s),
            TextFormField(
              controller: _small,
              maxLength: 80,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Read two pages',
                counterText: '',
              ),
            ),
            const SizedBox(height: Gap.s),
            TextFormField(
              controller: _smallMinutes,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Minutes for the smaller version',
              ),
              validator: _optionalNumber,
            ),
          ],
          const SizedBox(height: Gap.l),
          Text('Which days?', style: context.texts.titleSmall),
          const SizedBox(height: Gap.s),
          SchedulePicker(
            weekdays: _weekdays,
            perWeek: _perWeek,
            onChanged: (days, n) => setState(() {
              _weekdays = days;
              _perWeek = n;
            }),
          ),
          if (_weekdays.isNotEmpty)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Only once a month'),
              value: _monthly,
              onChanged: (on) => setState(() => _monthly = on),
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.notifications_outlined),
            title: Text(
              _reminder == null
                  ? 'Add a reminder for this action'
                  : 'Remind me at $_reminder',
            ),
            onTap: _pickTime,
            trailing: _reminder == null
                ? null
                : IconButton(
                    tooltip: 'Remove reminder',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _reminder = null),
                  ),
          ),
          const SizedBox(height: Gap.s),
          PrimaryButton(label: 'Save', onPressed: _save),
          TextButton(onPressed: _discard, child: const Text('Discard')),
        ],
      ),
    );
  }
}
