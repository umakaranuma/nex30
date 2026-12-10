import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/supabase_service.dart';
import '../theme/app_theme.dart';

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.borderColor,
    this.padding = const EdgeInsets.all(Gap.card),
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? borderColor;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Gap.radius),
        side: BorderSide(color: borderColor ?? c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

IconData areaIcon(LifeArea area) => switch (area) {
  LifeArea.digital => Icons.smartphone,
  LifeArea.learning => Icons.menu_book,
  LifeArea.confidence => Icons.checkroom,
  LifeArea.money => Icons.attach_money,
  LifeArea.wellbeing => Icons.favorite_outline,
  LifeArea.fitness => Icons.fitness_center,
  LifeArea.relationships => Icons.people_outline,
  LifeArea.career => Icons.work_outline,
  LifeArea.other => Icons.auto_awesome,
};

IconData goalIcon(Goal goal) =>
    goal.resolution == 'smoking' ? Icons.smoke_free : areaIcon(goal.area);

Color areaColor(AppColors c, LifeArea area) => switch (area) {
  LifeArea.digital => c.warning,
  LifeArea.wellbeing || LifeArea.confidence => c.danger,
  LifeArea.fitness || LifeArea.money || LifeArea.relationships => c.primary,
  LifeArea.learning || LifeArea.career || LifeArea.other => c.accent,
};

class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(icon, color: color, size: 22),
  );
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.color, this.icon});

  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      border: Border.all(color: color.withValues(alpha: 0.35)),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: color),
          const SizedBox(width: Gap.xs),
        ],
        Flexible(
          child: Text(
            text,
            style: context.texts.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Primary call to action with a spinner while [busy].
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onPressed,
    child: busy
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Text(label, textAlign: TextAlign.center),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(Gap.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 56, color: context.colors.primary),
          const SizedBox(height: Gap.m),
          Text(title, style: context.texts.titleLarge),
          const SizedBox(height: Gap.s),
          Text(
            message,
            textAlign: TextAlign.center,
            style: context.texts.bodyMedium?.copyWith(
              color: context.colors.textMuted,
            ),
          ),
          if (action != null) ...[const SizedBox(height: Gap.l), action!],
        ],
      ),
    ),
  );
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// The way into settings from each main tab.
class ProfileButton extends StatelessWidget {
  const ProfileButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Profile and settings',
    icon: const Icon(Icons.account_circle_outlined),
    onPressed: () => context.push('/profile'),
  );
}

/// A heading above a group of cards.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Gap.m, bottom: Gap.s),
    child: Semantics(
      header: true,
      child: Text(text, style: context.texts.titleMedium),
    ),
  );
}

/// A button sized to its label, for rows that wrap on small screens.
final compactButton = FilledButton.styleFrom(minimumSize: const Size(0, 48));

/// User-facing text for an error; internals are not shown.
String friendlyError(Object e) {
  if (e is BackendError) return e.message;
  if (e is AuthException) {
    final known = switch (e.code) {
      'invalid_credentials' => 'Wrong email or password.',
      'otp_expired' => 'That code is wrong or has expired.',
      'otp_verification_failed' || 'invalid_token' || 'token_expired' =>
        'That code is wrong or has expired. Request a new code if needed.',
      'email_provider_disabled' => 'Email sign-in is unavailable right now.',
      'captcha_failed' => 'Email verification could not start. Try again.',
      'weak_password' => 'Choose a stronger password.',
      'email_not_confirmed' => 'Confirm your email first: tap Forgot password.',
      'signup_disabled' => 'New accounts are turned off right now.',
      'email_address_invalid' => 'That email address was not accepted.',
      'email_address_not_authorized' =>
        'We could not send the email. Please try again later.',
      'over_email_send_rate_limit' || 'over_request_rate_limit' =>
        'Too many attempts. Wait a minute and try again.',
      _ => null,
    };
    if (known != null) return known;
    if (e.message.toLowerCase().contains('error sending')) {
      return 'We could not send the email. Please try again later.';
    }
  }
  final text = '$e'.toLowerCase();
  if (text.contains('rate limit')) {
    return 'Too many attempts. Wait a minute and try again.';
  }
  if (text.contains('expired') || text.contains('invalid')) {
    return 'That code is wrong or has expired.';
  }
  if (text.contains('socket') || text.contains('network')) {
    return 'No connection. Check your internet and try again.';
  }
  return 'Something went wrong. Please try again.';
}
