import 'package:flutter/material.dart';
import 'core/config/env.dart';
import 'kural/kural_app.dart';
import 'kural/background_refresh.dart';
import 'kural/licenses.dart';
import 'services/supabase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Env.load();
  registerContentLicenses();

  // A release build without keys must fail loudly, not run in demo mode.
  if (!Env.hasSupabase && !Env.isDemo) {
    runApp(const _MissingConfig());
    return;
  }
  if (Env.hasSupabase) await SupabaseService.init();
  try {
    await scheduleQuoteRefresh();
  } catch (error) {
    debugPrint('Background refresh registration will retry: $error');
  }
  if (Env.isDemo) {
    debugPrint(
      'DEMO MODE: env.json has no Supabase keys, so no emails are sent. '
      'Fill it in and run again.',
    );
  }
  runApp(const KuralApp());
}

class _MissingConfig extends StatelessWidget {
  const _MissingConfig();

  @override
  Widget build(BuildContext context) => const MaterialApp(
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'This build is missing its server configuration.\n'
            'Fill in env.json and build again.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}
