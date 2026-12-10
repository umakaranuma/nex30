import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../state/app_controller.dart';
import 'auth_widgets.dart';

/// Last step: the email is verified, now it gets a password. The account is not
/// connected to this phone until the password is saved.
class PasswordScreen extends ConsumerStatefulWidget {
  const PasswordScreen({super.key, required this.email, this.nextPlan = false});

  final String email;
  final bool nextPlan;

  @override
  ConsumerState<PasswordScreen> createState() => _PasswordScreenState();
}

class _PasswordScreenState extends ConsumerState<PasswordScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final paused = await ref
          .read(appProvider.notifier)
          .setPassword(widget.email, _password.text);
      TextInput.finishAutofillContext();
      finishSignIn(router, messenger, paused, openPaywall: widget.nextPlan);
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.read(appProvider.notifier);
    return PopScope(
      canPop: !_busy,
      // Backing out leaves no half-finished session behind.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) controller.abandonSignIn();
      },
      child: AuthScaffold(
        title: 'Set your password',
        message:
            '${widget.email} is verified. Use at least 8 characters with a '
            'letter and a number.',
        children: [
          Form(
            key: _form,
            child: Column(
              children: [
                PasswordField(
                  key: const Key('new-password'),
                  controller: _password,
                  hint: 'New password',
                  isNew: true,
                  validator: validateNewPassword,
                ),
                const SizedBox(height: Gap.card),
                PasswordField(
                  key: const Key('confirm-password'),
                  controller: _confirm,
                  hint: 'Repeat password',
                  isNew: true,
                  validator: (v) =>
                      v == _password.text ? null : 'The passwords do not match',
                  onSubmitted: _save,
                ),
              ],
            ),
          ),
          const SizedBox(height: Gap.m),
          PrimaryButton(
            label: 'Save and continue',
            busy: _busy,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
