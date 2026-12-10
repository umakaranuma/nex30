import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// A square, thumb-sized button for the one thing a card does.
class SquareButton extends StatelessWidget {
  const SquareButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.filled = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon),
      onPressed: onPressed,
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: filled ? c.onPrimary : c.primary,
        backgroundColor: filled ? c.primary : c.primary.withValues(alpha: 0.14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

/// A recorded or remaining amount, in its own box.
class ValueBox extends StatelessWidget {
  const ValueBox(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 44, minWidth: 64),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      border: Border.all(color: context.colors.border),
      borderRadius: BorderRadius.circular(12),
    ),
    child: FittedBox(child: Text(text, style: context.texts.titleSmall)),
  );
}

/// "−  1 / 2  +".
class CountStepper extends StatelessWidget {
  const CountStepper({
    super.key,
    required this.label,
    required this.name,
    required this.onLess,
    required this.onMore,
  });

  final String label;

  /// What is being counted, for screen readers.
  final String name;
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      border: Border.all(color: context.colors.border),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'One less: $name',
          icon: const Icon(Icons.remove, size: 18),
          onPressed: onLess,
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 28, maxWidth: 72),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, style: context.texts.titleSmall),
          ),
        ),
        IconButton(
          tooltip: 'One more: $name',
          icon: const Icon(Icons.add, size: 18),
          onPressed: onMore,
        ),
      ],
    ),
  );
}
