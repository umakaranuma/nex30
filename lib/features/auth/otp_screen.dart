import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../state/app_controller.dart';

class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({
    super.key,
    required this.email,
    this.reset = false,
    this.nextPlan = false,
  });

  final String email;
  final bool reset;
  final bool nextPlan;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  static const _length = 6;
  static const _cooldown = 60;

  final _code = TextEditingController();
  final _focus = FocusNode();
  Timer? _ticker;
  int _wait = _cooldown;
  bool _busy = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    if (!Env.isDemo) _startCooldown();
  }

  void _startCooldown() {
    _ticker?.cancel();
    setState(() => _wait = _cooldown);
    _ticker = Timer.periodic(const Duration(seconds: 1), (t) {
      if (--_wait <= 0) t.cancel();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_busy || _sending) return;
    if (_code.text.length != _length) {
      showMessage(context, 'Enter the full 6-digit code.');
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(appProvider.notifier)
          .verifyCode(
            widget.email,
            _code.text,
            reset: widget.reset,
            nextPlan: widget.nextPlan,
          );
      // The code is used up, so this screen is replaced rather than stacked.
      if (mounted) {
        context.pushReplacement(
          widget.nextPlan ? '/password?next=paywall' : '/password',
          extra: widget.email,
        );
      }
    } catch (e) {
      if (!mounted) return;
      _code.clear();
      _focus.requestFocus();
      showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    if (_sending || _wait > 0) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(appProvider.notifier)
          .sendOtp(widget.email, reset: widget.reset);
      if (!mounted) return;
      _code.clear();
      _focus.requestFocus();
      _startCooldown();
      showMessage(context, 'New code sent. Use the latest code.');
    } catch (e) {
      if (mounted) {
        if (e is AuthException &&
            (e.code == 'over_email_send_rate_limit' ||
                e.code == 'over_request_rate_limit')) {
          _startCooldown();
        }
        showMessage(context, friendlyError(e));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Gap.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Check your email', style: context.texts.headlineMedium),
              const SizedBox(height: Gap.s),
              Text(
                Env.isDemo
                    ? 'Demo mode: no email was sent. Enter any 6 digits to continue.'
                    : widget.reset
                    ? 'If ${widget.email} has an account, we sent it a '
                          '6-digit code. Enter it here.'
                    : 'Enter the 6-digit code sent to ${widget.email}',
                style: context.texts.bodyMedium?.copyWith(color: c.textMuted),
              ),
              const SizedBox(height: Gap.xl),
              Stack(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (var i = 0; i < _length; i++)
                        Expanded(
                          child: Container(
                            height: 56,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: c.card,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: i == _code.text.length
                                    ? c.primary
                                    : c.border,
                              ),
                            ),
                            child: Text(
                              i < _code.text.length ? _code.text[i] : '',
                              style: context.texts.headlineSmall,
                            ),
                          ),
                        ),
                    ],
                  ),
                  // One invisible field drives the boxes, so paste and SMS /
                  // email autofill work.
                  Positioned.fill(
                    child: Opacity(
                      opacity: 0,
                      child: TextField(
                        key: const Key('otp-field'),
                        controller: _code,
                        focusNode: _focus,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(_length),
                        ],
                        onChanged: (v) {
                          setState(() {});
                          if (v.length == _length) _verify();
                        },
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Gap.l),
              PrimaryButton(label: 'Verify', busy: _busy, onPressed: _verify),
              const SizedBox(height: Gap.s),
              if (!Env.isDemo)
                TextButton(
                  onPressed: _wait > 0 || _sending || _busy ? null : _resend,
                  child: Text(
                    _sending
                        ? 'Sending…'
                        : _wait > 0
                        ? 'Resend code in ${_wait}s'
                        : 'Resend code',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
