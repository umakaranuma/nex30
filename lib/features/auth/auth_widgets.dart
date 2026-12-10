import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? validateEmail(String? value) =>
    _emailPattern.hasMatch((value ?? '').trim())
    ? null
    : 'Enter a valid email address';

/// Rules for choosing a password. Logging in only needs a non-empty one.
String? validateNewPassword(String? value) {
  final v = value ?? '';
  if (v.length < 8) return 'Use at least 8 characters';
  if (v.length > 72) return 'Use 72 characters or fewer';
  if (!v.contains(RegExp('[A-Za-z]')) || !v.contains(RegExp('[0-9]'))) {
    return 'Add at least one letter and one number';
  }
  return null;
}

/// Leaves the sign-in screens once the account is connected.
void finishSignIn(
  GoRouter router,
  ScaffoldMessengerState messenger,
  int paused, {
  bool openPaywall = false,
}) {
  router.go('/today');
  if (openPaywall) router.push('/paywall');
  if (paused > 0) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Your account already had goals, so $paused from this phone '
          '${paused == 1 ? 'is' : 'are'} paused.',
        ),
      ),
    );
  }
}

class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.message,
    required this.children,
    this.showLogo = false,
  });

  final String title;
  final String message;
  final List<Widget> children;
  final bool showLogo;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Gap.l),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (showLogo) ...[
                    Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Image.asset(
                          'assets/app_icon.jpeg',
                          width: 96,
                          height: 96,
                        ),
                      ),
                    ),
                    const SizedBox(height: Gap.l),
                  ],
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: context.texts.headlineMedium,
                  ),
                  const SizedBox(height: Gap.s),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: context.texts.bodyMedium?.copyWith(
                      color: context.colors.textMuted,
                    ),
                  ),
                  const SizedBox(height: Gap.l),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class EmailField extends StatelessWidget {
  const EmailField({super.key, required this.controller, this.onSubmitted});

  final TextEditingController controller;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => TextFormField(
    key: const Key('email-field'),
    controller: controller,
    keyboardType: TextInputType.emailAddress,
    autofillHints: const [AutofillHints.email],
    textInputAction: onSubmitted == null
        ? TextInputAction.next
        : TextInputAction.done,
    autocorrect: false,
    decoration: const InputDecoration(
      hintText: 'you@example.com',
      prefixIcon: Icon(Icons.mail_outline),
    ),
    validator: validateEmail,
    onFieldSubmitted: (_) => onSubmitted?.call(),
  );
}

class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.hint,
    required this.validator,
    this.isNew = false,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final FormFieldValidator<String> validator;

  /// Tells password managers to offer a new password rather than fill one.
  final bool isNew;
  final VoidCallback? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    obscureText: _hidden,
    autocorrect: false,
    enableSuggestions: false,
    autofillHints: [
      widget.isNew ? AutofillHints.newPassword : AutofillHints.password,
    ],
    textInputAction: widget.onSubmitted == null
        ? TextInputAction.next
        : TextInputAction.done,
    decoration: InputDecoration(
      hintText: widget.hint,
      prefixIcon: const Icon(Icons.lock_outline),
      suffixIcon: IconButton(
        tooltip: _hidden ? 'Show password' : 'Hide password',
        icon: Icon(
          _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        ),
        onPressed: () => setState(() => _hidden = !_hidden),
      ),
    ),
    validator: widget.validator,
    onFieldSubmitted: (_) => widget.onSubmitted?.call(),
  );
}
