import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// The round tick that finishes a step. It starts as an empty ring, then fills
/// with a small bounce before the step is recorded.
class TickButton extends StatefulWidget {
  const TickButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
    this.done = false,
  });

  final String tooltip;
  final VoidCallback onPressed;
  final bool done;

  @override
  State<TickButton> createState() => _TickButtonState();
}

class _TickButtonState extends State<TickButton>
    with SingleTickerProviderStateMixin {
  late final _fill = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: widget.done ? 1 : 0,
  );

  @override
  void didUpdateWidget(TickButton old) {
    super.didUpdateWidget(old);
    if (old.done != widget.done) _fill.value = widget.done ? 1 : 0;
  }

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  Future<void> _press() async {
    if (_fill.isAnimating) return;
    if (!widget.done) await _fill.forward(from: 0);
    if (!mounted) return;
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return IconButton(
      tooltip: widget.tooltip,
      onPressed: _press,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      icon: AnimatedBuilder(
        animation: _fill,
        builder: (context, _) {
          final t = _fill.value;
          return Transform.scale(
            scale: 1 + math.sin(t * math.pi) * 0.14,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Color.lerp(c.primary.withValues(alpha: 0), c.primary, t),
                border: Border.all(
                  color: c.primary.withValues(alpha: 0.55 + 0.45 * t),
                  width: 2,
                ),
              ),
              child: Icon(
                Icons.check_rounded,
                size: 22,
                color: Color.lerp(
                  c.primary.withValues(alpha: 0.35),
                  c.onPrimary,
                  t,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A filled round button inside a ring showing how far along the step is.
class RingButton extends StatelessWidget {
  const RingButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.progress = 0,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      icon: SizedBox.square(
        dimension: 42,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.square(
              dimension: 42,
              child: CircularProgressIndicator(
                value: progress.clamp(0, 1),
                strokeWidth: 3,
                backgroundColor: c.primary.withValues(alpha: 0.18),
              ),
            ),
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c.primary,
              ),
              child: Icon(icon, size: 20, color: c.onPrimary),
            ),
          ],
        ),
      ),
    );
  }
}

/// "−  1 / 2  +", as one pill.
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
  Widget build(BuildContext context) {
    final c = context.colors;

    Widget button(
      String tooltip,
      IconData icon,
      VoidCallback? onPressed, {
      bool filled = false,
    }) => IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      style: IconButton.styleFrom(
        minimumSize: const Size.square(36),
        padding: EdgeInsets.zero,
        backgroundColor: filled ? c.primary : c.card,
        foregroundColor: filled ? c.onPrimary : c.primary,
      ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: c.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button('One less: $name', Icons.remove, onLess),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, maxWidth: 84),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, style: context.texts.titleSmall),
            ),
          ),
          button('One more: $name', Icons.add, onMore, filled: true),
        ],
      ),
    );
  }
}
