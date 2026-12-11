import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';

/// What a record of this kind is called, or null when there is nothing to log.
String? measureAction(Goal g) => switch (g.measure) {
  Measure.screenTime => 'Log screen time',
  Measure.spending => 'Log spending',
  Measure.count => "Log today's number",
  Measure.selfCheck => 'Check my skill',
  Measure.confidence => 'Note my confidence',
  Measure.reflection => 'Note how it feels',
  Measure.savings || Measure.none => null,
};

String _ratingQuestion(Measure m) => switch (m) {
  Measure.selfCheck => 'How well can you do it now?',
  Measure.confidence => 'How confident do you feel?',
  _ => 'How is this part of life feeling?',
};

/// Records today's value for a resolution's result, separately from its steps.
Future<void> logMeasurement(
  BuildContext context,
  WidgetRef ref,
  Goal goal,
) async {
  final double? value;
  if (goal.measure.isRating) {
    value = await showAppSheet<double>(
      context,
      (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_ratingQuestion(goal.measure), style: sheet.texts.titleLarge),
          Text('1 is low, 5 is high.', style: sheet.texts.bodySmall),
          const SizedBox(height: Gap.m),
          Wrap(
            spacing: Gap.s,
            runSpacing: Gap.s,
            alignment: WrapAlignment.spaceBetween,
            children: [
              for (var n = 1; n <= 5; n++)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 42),
                  ),
                  onPressed: () => Navigator.pop(sheet, n.toDouble()),
                  child: Text('$n'),
                ),
            ],
          ),
        ],
      ),
    );
  } else {
    final screen = goal.measure == Measure.screenTime;
    value = await askAmount(
      context,
      title: switch (goal.measure) {
        Measure.screenTime => 'Screen time today',
        Measure.count => 'How many today?',
        _ => 'Spent today',
      },
      unit: screen ? 'hours' : goal.unit,
    );
  }
  if (value == null || !context.mounted) return;
  if (value < 0 || (goal.measure == Measure.screenTime && value > 24)) {
    showMessage(context, 'That number does not look right.');
    return;
  }
  await ref.read(appProvider.notifier).logMeasure(goal, value);
  if (context.mounted) showMessage(context, 'Saved.');
}
