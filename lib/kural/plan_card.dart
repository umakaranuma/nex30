import 'package:flutter/material.dart';

import 'kural_controller.dart';
import 'kural_theme.dart';
import 'pro_sheet.dart';
import 'sheets.dart';

/// What every reader keeps. Do not lock anything listed here.
const freeFeatures = [
  'A new thought every day on your home and lock screen',
  'The first chapters of every book, and search in them',
  'Save, copy and share what you love',
  'Tamil, English or both',
];

const proFeatures = [
  'Every chapter and line of all nine books',
  'Pick a mood on your widget and lock screen: sad, focus or calm',
  'A new thought whenever you want, or every 1 or 3 hours',
  'Thoughts for how you feel, including anxious and angry',
  'Your own collections and Tanglish search',
  '7 more widget designs, Tamil fonts and share styles',
];

/// Stands where the rest of a book, or of a search, would be.
class LockedMore extends StatelessWidget {
  const LockedMore({super.key, required this.controller, required this.text});
  final KuralController controller;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: context.colors.surface,
      border: Border.all(color: context.colors.line),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      children: [
        Icon(Icons.lock_outline_rounded, color: context.colors.accent),
        const SizedBox(height: 8),
        Text(text, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => showPro(context, controller),
          child: const Text('Explore Nex30 Pro'),
        ),
      ],
    ),
  );
}

/// For a free reader: what they have, and what Pro would add.
class PlanCard extends StatelessWidget {
  const PlanCard({super.key, required this.controller});
  final KuralController controller;

  Widget _line(IconData icon, Color color, String text) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 12))),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: context.colors.surface,
      border: Border.all(color: context.colors.line),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Yours free', style: TextStyle(fontWeight: FontWeight.w700)),
        for (final feature in freeFeatures)
          _line(Icons.check_rounded, context.colors.muted, feature),
        const SizedBox(height: 16),
        const Text(
          'Unlock with Pro',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        for (final feature in proFeatures)
          _line(Icons.lock_outline_rounded, context.colors.accent, feature),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: () => showPro(context, controller),
          icon: const Icon(Icons.auto_awesome_rounded),
          label: const Text('Explore Nex30 Pro'),
        ),
      ],
    ),
  );
}

/// Under today's thought: Pro readers can move on now, free readers see that
/// they could.
class NextThought extends StatelessWidget {
  const NextThought({super.key, required this.controller});
  final KuralController controller;

  Future<void> _next(BuildContext context) async {
    try {
      await controller.showAnother();
    } on ProAccessRequired {
      if (context.mounted) showPro(context, controller);
    } catch (error) {
      if (context.mounted) await showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (!controller.isPro)
        Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Your free thought for today. A new one arrives tomorrow.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.colors.muted, fontSize: 12),
          ),
        ),
      TextButton.icon(
        onPressed: () => _next(context),
        icon: Icon(
          controller.isPro ? Icons.refresh_rounded : Icons.lock_outline_rounded,
          size: 18,
        ),
        label: Text(
          controller.isPro ? 'Show another thought' : 'See another thought now',
        ),
      ),
    ],
  );
}
