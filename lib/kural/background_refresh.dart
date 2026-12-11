import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workmanager/workmanager.dart';

import '../core/config/env.dart';
import '../services/supabase_service.dart';
import 'kural_controller.dart';

const quoteRefreshTask = 'nex30_quote_refresh';

@pragma('vm:entry-point')
void quoteRefreshDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    if (task != quoteRefreshTask) return true;
    try {
      WidgetsFlutterBinding.ensureInitialized();
      DartPluginRegistrant.ensureInitialized();
      await Env.load();
      if (Env.hasSupabase) await SupabaseService.init();
      final controller = KuralController(
        client: Env.hasSupabase ? Supabase.instance.client : null,
      );
      await controller.initialize(background: true);
      controller.dispose();
      return true;
    } catch (error) {
      debugPrint('Background quote refresh failed: $error');
      return false;
    }
  });
}

Future<void> scheduleQuoteRefresh() async {
  if (kIsWeb || !Platform.isAndroid) return;
  await Workmanager().initialize(quoteRefreshDispatcher);
  await Workmanager().registerPeriodicTask(
    'nex30_quote_refresh_daily',
    quoteRefreshTask,
    frequency: const Duration(hours: 24),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
  );
}
