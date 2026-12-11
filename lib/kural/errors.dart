import 'package:supabase_flutter/supabase_flutter.dart';

import 'kural_controller.dart';

/// A sentence a reader can act on, instead of an exception dump.
String friendlyError(Object error) {
  const offline = 'Check your internet connection and try again.';
  const generic = 'Something went wrong. Please try again.';
  if (error is ProAccessRequired) return 'This is part of Nex30 Pro.';
  if (error is StateError) return error.message;
  if (error is FunctionException) {
    final details = error.details;
    return switch (details is Map ? details['error'] : null) {
      'invalid_email' => 'Enter a valid email address.',
      'rate_limited' => 'Too many codes requested. Wait 15 minutes.',
      'delivery_failed' => 'The email could not be sent. Try again shortly.',
      'invalid_or_expired_otp' => 'That code is wrong or has expired.',
      'account_could_not_be_created' =>
        'An account may already use this email. Try signing in.',
      'invalid_input' => 'Check your name, code and password.',
      _ => generic,
    };
  }
  if (error is AuthRetryableFetchException) return offline;
  if (error is AuthException) {
    return switch (error.code) {
      'invalid_credentials' => 'That email and password do not match.',
      'otp_expired' => 'That code is wrong or has expired.',
      'same_password' => 'Choose a password you have not used before.',
      _ => error.message,
    };
  }
  final text = '$error';
  if (text.contains('SocketException') ||
      text.contains('ClientException') ||
      text.contains('Failed host lookup')) {
    return offline;
  }
  return generic;
}
