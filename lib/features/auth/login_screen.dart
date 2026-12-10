import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../state/app_controller.dart';
import 'auth_widgets.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.nextPlan = false});

  final bool nextPlan;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _logIn() async {
    if (_busy || !_form.currentState!.validate()) return;
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final paused = await ref
          .read(appProvider.notifier)
          .logIn(_email.text.trim().toLowerCase(), _password.text);
      TextInput.finishAutofillContext();
      finishSignIn(router, messenger, paused, openPaywall: widget.nextPlan);
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _emailCode({required bool reset}) => context.push(
    reset
        ? widget.nextPlan
              ? '/register?reset=true&next=paywall'
              : '/register?reset=true'
        : widget.nextPlan
        ? '/register?next=paywall'
        : '/register',
    extra: _email.text.trim(),
  );

  @override
  Widget build(BuildContext context) => AuthScaffold(
    showLogo: true,
    title: 'Back up your resolutions',
    message: 'Log in to keep your resolutions safe and in sync.',
    children: [
      Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EmailField(controller: _email),
            const SizedBox(height: Gap.card),
            PasswordField(
              controller: _password,
              hint: 'Password',
              validator: (v) =>
                  (v ?? '').isEmpty ? 'Enter your password' : null,
              onSubmitted: _logIn,
            ),
          ],
        ),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: () => _emailCode(reset: true),
          child: const Text('Forgot password?'),
        ),
      ),
      PrimaryButton(label: 'Log in', busy: _busy, onPressed: _logIn),
      const SizedBox(height: Gap.s),
      TextButton(
        onPressed: () => _emailCode(reset: false),
        child: const Text('New here? Create an account'),
      ),
      if (Env.isDemo) ...[
        const SizedBox(height: Gap.s),
        Text(
          'Demo mode: no backend configured. Any email and password will '
          'sign you in.',
          textAlign: TextAlign.center,
          style: context.texts.bodySmall,
        ),
      ],
    ],
  );
}
