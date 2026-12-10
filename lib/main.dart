import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/env.dart';
import 'core/database/local_store.dart';
import 'services/supabase_service.dart';
import 'state/app_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // A release build without keys must fail loudly, not run in demo mode.
  if (!Env.hasSupabase && !Env.isDemo) {
    runApp(const _MissingConfig());
    return;
  }
  if (Env.hasSupabase) await SupabaseService.init();
  final store = await HiveStore.open();

  runApp(
    ProviderScope(
      overrides: [localStoreProvider.overrideWithValue(store)],
      child: const Nex30App(),
    ),
  );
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
            'Build with --dart-define-from-file=env.json',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}
