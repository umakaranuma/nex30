import 'package:flutter/foundation.dart';

/// Public client configuration, injected at build time:
///
///     flutter run --dart-define-from-file=env.json
///
/// Only *public* keys belong here. Gemini, service-role, Brevo and webhook
/// secrets live in Supabase and must never be compiled into the app.
class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const revenueCatGoogleKey = String.fromEnvironment(
    'REVENUECAT_PUBLIC_GOOGLE_KEY',
  );
  static const revenueCatAppleKey = String.fromEnvironment(
    'REVENUECAT_PUBLIC_APPLE_KEY',
  );
  static const privacyUrl = String.fromEnvironment('PRIVACY_URL');
  static const termsUrl = String.fromEnvironment('TERMS_URL');

  static bool get hasSupabase =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Local-only mode for development without a backend. Never in release.
  static bool get isDemo => !hasSupabase && !kReleaseMode;

  /// Help with drinking habits stays out of release builds until someone
  /// clinically qualified has reviewed its questions and wording. Turn it on
  /// with `--dart-define=DRINKING_SUPPORT=true`.
  static const drinkingSupport = bool.fromEnvironment(
    'DRINKING_SUPPORT',
    defaultValue: !kReleaseMode,
  );

  static String get revenueCatKey {
    if (kIsWeb) return '';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => revenueCatGoogleKey,
      TargetPlatform.iOS => revenueCatAppleKey,
      _ => '',
    };
  }
}

/// Product-wide constants. Free-tier limits are mirrored in the database
/// (see supabase/migrations) which is the real enforcement point.
class AppConfig {
  static const appName = 'Nex30';
  static const freeActiveGoals = 3;

  /// Lifetime trial for free accounts. Placeholder until AI cost is measured.
  static const freeAiTrial = 3;

  /// Per calendar month with Pro. Placeholder until AI cost is measured.
  static const proAiMonthly = 60;

  static const proEntitlement = 'pro';
}
