import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Public client configuration, read from `env.json` in the project root, so a
/// plain `flutter run` picks it up. A `--dart-define` of the same name wins.
///
/// `env.json` is packaged inside the app: only *public* keys belong in it.
/// Gemini, service-role, Brevo and webhook secrets live in Supabase.
class Env {
  static Map<String, String> _file = const {};

  /// Call once, before anything reads a key.
  static Future<void> load([AssetBundle? bundle]) async {
    try {
      final text = await (bundle ?? rootBundle).loadString('env.json');
      _file = {
        for (final e in (jsonDecode(text) as Map).entries)
          '${e.key}': '${e.value}'.trim(),
      };
    } catch (e) {
      debugPrint('Could not read env.json: $e');
    }
  }

  static String _value(String name, String defined) =>
      defined.isNotEmpty ? defined : _file[name] ?? '';

  static String get supabaseUrl =>
      _value('SUPABASE_URL', const String.fromEnvironment('SUPABASE_URL'));
  static String get supabaseAnonKey => _value(
    'SUPABASE_ANON_KEY',
    const String.fromEnvironment('SUPABASE_ANON_KEY'),
  );
  static String get revenueCatGoogleKey => _value(
    'REVENUECAT_PUBLIC_GOOGLE_KEY',
    const String.fromEnvironment('REVENUECAT_PUBLIC_GOOGLE_KEY'),
  );
  static String get revenueCatAppleKey => _value(
    'REVENUECAT_PUBLIC_APPLE_KEY',
    const String.fromEnvironment('REVENUECAT_PUBLIC_APPLE_KEY'),
  );
  static String get privacyUrl =>
      _value('PRIVACY_URL', const String.fromEnvironment('PRIVACY_URL'));
  static String get termsUrl =>
      _value('TERMS_URL', const String.fromEnvironment('TERMS_URL'));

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

  /// Lifetime trial for free accounts.
  static const freeAiTrial = 2;

  /// Missed days a free account can make up each month.
  static const freeRecoveries = 1;

  /// Weeks of history on the Progress screen.
  static const freeHistoryWeeks = 4;
  static const proHistoryWeeks = 12;

  /// Per calendar month with Pro. Placeholder until AI cost is measured.
  static const proAiMonthly = 60;

  static const proEntitlement = 'pro';
}
