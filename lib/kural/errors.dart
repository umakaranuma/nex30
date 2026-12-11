import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'kural_controller.dart';

/// A sentence a reader can act on, instead of an exception dump.
String friendlyError(Object error) {
  const offline = 'Check your internet connection and try again.';
  const generic = 'Something went wrong. Please try again.';
  if (error is ProAccessRequired) return 'This is part of Nex30 Pro.';
  if (error is StateError) return error.message;
  if (error is FunctionException) {
    // The function is not deployed, so retrying will not help.
    if (error.status == 404) {
      return 'This service is not available yet. Please try again later.';
    }
    return generic;
  }
  if (error is PlatformException) {
    return switch (PurchasesErrorHelper.getErrorCode(error)) {
      PurchasesErrorCode.paymentPendingError =>
        'Your payment is pending. Pro switches on once the store confirms it.',
      PurchasesErrorCode.productAlreadyPurchasedError =>
        'Your store account already has this plan. Use Restore purchases.',
      PurchasesErrorCode.receiptAlreadyInUseError =>
        'This subscription belongs to another Nex30 account. Sign in to that '
            'account.',
      PurchasesErrorCode.purchaseNotAllowedError =>
        'Purchases are turned off on this device.',
      PurchasesErrorCode.storeProblemError =>
        'The store could not complete this. Please try again shortly.',
      PurchasesErrorCode.networkError ||
      PurchasesErrorCode.offlineConnectionError => offline,
      _ => generic,
    };
  }
  if (error is AuthRetryableFetchException) return offline;
  if (error is AuthException) {
    if (error.message.startsWith('Error sending')) {
      return 'The email could not be sent. Try again shortly.';
    }
    return switch (error.code) {
      'invalid_credentials' => 'That email and password do not match.',
      'otp_expired' => 'That code is wrong or has expired.',
      'over_email_send_rate_limit' || 'over_request_rate_limit' =>
        'Too many tries. Wait a minute and try again.',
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
