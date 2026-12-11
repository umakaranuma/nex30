import 'package:flutter/material.dart';

import 'errors.dart';
import 'kural_controller.dart';
import 'kural_theme.dart';
import 'sheets.dart';

void showAccountSheet(
  BuildContext context,
  KuralController controller, {
  bool registering = false,
}) => showSheet<void>(
  context,
  _AccountContent(controller: controller, registering: registering),
);

enum _Mode { signIn, register, reset }

class _AccountContent extends StatefulWidget {
  const _AccountContent({required this.controller, required this.registering});
  final KuralController controller;
  final bool registering;
  @override
  State<_AccountContent> createState() => _AccountContentState();
}

class _AccountContentState extends State<_AccountContent> {
  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final _codePattern = RegExp(r'^\d{6}$');

  final email = TextEditingController();
  final password = TextEditingController();
  final code = TextEditingController();
  final name = TextEditingController();
  late _Mode mode = widget.registering ? _Mode.register : _Mode.signIn;
  bool codeSent = false;
  bool busy = false;
  bool hidden = true;
  String? error;
  String? notice;

  KuralController get c => widget.controller;

  /// A code is needed to register or to reset, never to sign in.
  bool get needsCode => mode != _Mode.signIn;
  bool get showPassword => !needsCode || codeSent;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    code.dispose();
    name.dispose();
    super.dispose();
  }

  void _switchTo(_Mode next) => setState(() {
    mode = next;
    codeSent = false;
    code.clear();
    password.clear();
    error = null;
    notice = null;
  });

  String? _problem() {
    if (!_emailPattern.hasMatch(email.text.trim())) {
      return 'Enter a valid email address.';
    }
    if (mode == _Mode.register && name.text.trim().isEmpty) {
      return 'Enter your name.';
    }
    if (needsCode && codeSent && !_codePattern.hasMatch(code.text.trim())) {
      return 'Enter the 6 digit code from your email.';
    }
    if (showPassword) {
      if (password.text.isEmpty) return 'Enter your password.';
      if (needsCode && password.text.length < 8) {
        return 'Use at least 8 characters.';
      }
      if (needsCode && password.text.length > 72) {
        return 'Use 72 characters or fewer.';
      }
    }
    return null;
  }

  Future<void> _run(Future<void> Function() task) async {
    setState(() {
      busy = true;
      error = null;
      notice = null;
    });
    try {
      await task();
    } catch (e) {
      debugPrint('$e');
      if (mounted) setState(() => error = friendlyError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _sendCode({bool again = false}) => _run(() async {
    if (mode == _Mode.register) {
      await c.sendRegistrationCode(email.text);
    } else {
      await c.sendPasswordReset(email.text);
    }
    if (!mounted) return;
    setState(() {
      codeSent = true;
      notice = again
          ? 'A new code is on its way.'
          : 'Check your email for the code.';
    });
  });

  Future<void> _submit() async {
    if (busy) return;
    final problem = _problem();
    if (problem != null) {
      setState(() => error = problem);
      return;
    }
    if (needsCode && !codeSent) return _sendCode();
    await _run(() async {
      final done = switch (mode) {
        _Mode.signIn => 'Signed in',
        _Mode.register => 'Your account is ready',
        _Mode.reset => 'Password updated',
      };
      switch (mode) {
        case _Mode.signIn:
          await c.signIn(email.text, password.text);
        case _Mode.register:
          await c.register(
            email: email.text,
            code: code.text,
            password: password.text,
            fullName: name.text,
          );
        case _Mode.reset:
          await c.finishPasswordReset(email.text, code.text, password.text);
      }
      if (!mounted || !c.signedIn) return;
      final root = Navigator.of(context).context;
      Navigator.pop(context);
      if (root.mounted) toast(root, done);
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      SectionTitle(switch (mode) {
        _Mode.signIn => 'Welcome back',
        _Mode.register => 'Create your account',
        _Mode.reset => 'Reset password',
      }),
      const SizedBox(height: 7),
      Text(switch (mode) {
        _Mode.signIn => 'Sign in to pick up where you left off.',
        _Mode.register => 'Verify your email to save and sync your words.',
        _Mode.reset => 'We’ll email a recovery code for your Nex30 account.',
      }, style: TextStyle(color: context.colors.muted)),
      const SizedBox(height: 20),
      if (mode == _Mode.register) ...[
        TextField(
          controller: name,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.name],
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        const SizedBox(height: 10),
      ],
      TextField(
        controller: email,
        // The code was sent to this address.
        readOnly: needsCode && codeSent,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.email],
        decoration: const InputDecoration(labelText: 'Email address'),
      ),
      if (needsCode && codeSent) ...[
        const SizedBox(height: 10),
        TextField(
          controller: code,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.oneTimeCode],
          maxLength: 6,
          decoration: const InputDecoration(labelText: '6 digit email code'),
        ),
      ],
      if (showPassword) ...[
        const SizedBox(height: 10),
        TextField(
          controller: password,
          obscureText: hidden,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            labelText: switch (mode) {
              _Mode.signIn => 'Password',
              _Mode.register => 'Password (at least 8 characters)',
              _Mode.reset => 'New password (at least 8 characters)',
            },
            suffixIcon: IconButton(
              tooltip: hidden ? 'Show password' : 'Hide password',
              onPressed: () => setState(() => hidden = !hidden),
              icon: Icon(
                hidden
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
        ),
      ],
      if (error != null || notice != null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            error ?? notice!,
            style: TextStyle(
              color: error != null
                  ? Theme.of(context).colorScheme.error
                  : context.colors.accent,
            ),
          ),
        ),
      const SizedBox(height: 16),
      FilledButton(
        style: primaryButtonStyle(),
        onPressed: busy ? null : _submit,
        child: Text(
          busy
              ? 'Please wait…'
              : switch (mode) {
                  _Mode.signIn => 'Sign in',
                  _Mode.register =>
                    codeSent ? 'Verify and create account' : 'Send email code',
                  _Mode.reset =>
                    codeSent ? 'Set new password' : 'Send recovery code',
                },
        ),
      ),
      if (needsCode && codeSent)
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton(
              onPressed: busy ? null : () => _sendCode(again: true),
              child: const Text('Send a new code'),
            ),
            TextButton(
              onPressed: busy ? null : () => _switchTo(mode),
              child: const Text('Use a different email'),
            ),
          ],
        ),
      TextButton(
        onPressed: busy
            ? null
            : () => _switchTo(
                mode == _Mode.signIn ? _Mode.register : _Mode.signIn,
              ),
        child: Text(switch (mode) {
          _Mode.signIn => 'New here? Create an account',
          _Mode.register => 'Already have an account? Sign in',
          _Mode.reset => 'Back to sign in',
        }),
      ),
      if (mode == _Mode.signIn)
        TextButton(
          onPressed: busy ? null : () => _switchTo(_Mode.reset),
          child: const Text('Forgot password?'),
        ),
    ],
  );
}
