import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../state/app_controller.dart';
import 'auth_widgets.dart';

/// Step one of creating an account or resetting a password: prove the email.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({
    super.key,
    this.email = '',
    this.reset = false,
    this.nextPlan = false,
  });

  final String email;
  final bool reset;
  final bool nextPlan;

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  late final _email = TextEditingController(text: widget.email);
  final _form = GlobalKey<FormState>();
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy || !_form.currentState!.validate()) return;
    final email = _email.text.trim().toLowerCase();
    setState(() => _busy = true);
    try {
      await ref.read(appProvider.notifier).sendOtp(email, reset: widget.reset);
      if (mounted) {
        context.push(
          widget.reset
              ? '/otp?reset=true'
              : widget.nextPlan
              ? '/otp?next=paywall'
              : '/otp',
          extra: email,
        );
      }
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthScaffold(
    title: widget.reset ? 'Reset your password' : 'Create your account',
    message:
        'We email you a 6-digit code to confirm the address is yours. '
        'Then you choose a ${widget.reset ? 'new password' : 'password'}.',
    children: [
      Form(
        key: _form,
        child: EmailField(controller: _email, onSubmitted: _send),
      ),
      const SizedBox(height: Gap.m),
      PrimaryButton(label: 'Send my code', busy: _busy, onPressed: _send),
    ],
  );
}
