import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/pickers.dart';
import '../../models/models.dart';
import '../../models/templates.dart';

/// Categories first, so nobody faces thirty choices at once.
Future<GoalPlan?> pickTemplate(BuildContext context) =>
    showAppSheet<GoalPlan>(context, (_) => const _TemplatePicker());

class _TemplatePicker extends StatefulWidget {
  const _TemplatePicker();

  @override
  State<_TemplatePicker> createState() => _TemplatePickerState();
}

class _TemplatePickerState extends State<_TemplatePicker> {
  String? _category;

  @override
  Widget build(BuildContext context) {
    final category = _category;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (category != null)
              IconButton(
                tooltip: 'Back to categories',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() => _category = null),
              ),
            Expanded(
              child: Text(
                category ?? 'Choose a template',
                style: context.texts.titleLarge,
              ),
            ),
          ],
        ),
        const SizedBox(height: Gap.s),
        if (category == null)
          for (final c in templateCategories)
            ListTile(
              title: Text(c),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => setState(() => _category = c),
            )
        else
          for (final t in goalTemplates.where((t) => t.category == category))
            ListTile(
              title: Text(t.title),
              subtitle: Text(t.kind.label),
              onTap: () => Navigator.pop(context, t),
            ),
      ],
    );
  }
}
